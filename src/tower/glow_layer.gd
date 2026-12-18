class_name GlowLayer
extends Node2D
## Additive lit-window / lamp glow, drawn at each room rect after the tower structure.
## Sibling of TowerView (not a child) so people and lifts are not tinted twice.
##
## Implements design/quick-specs/day-night-lighting.md sections 2 and 4. Mask per room:
## `<day sprite basename>_glow.png` beside the day sprite (AR-011), loaded only if it exists,
## else a procedural placeholder (built once per size). Real masks swap in with no code change.
## Redraws only when a level steps (1/32) or a target flips; fades over FADE_MINUTES of game time.

## Short on purpose: a game day is 5 real minutes, so 6 game minutes is about 1.3 real seconds at x1 (smooth, not
## instant) and 0.3 s at x4. The old 15 made windows trail the clock by 3 s at x1.
const FADE_MINUTES := 6.0
const LEVEL_STEPS := 32.0
const ALPHA_SCALE := 0.45
const MIN_LEVEL := 0.02
## The per-placement pass runs at most once per this many game minutes (fade step accumulates meanwhile).
const PASS_MINUTES := 1.0

var _model: TowerModel
var _variants: RoomVariants
var _day_night: DayNight
var _camera: CameraRig
## Callable(placement) -> Vector2i(present count, 1 if leased else 0). Defaults to (1, 1).
var _occupancy: Callable
## Optional Callable(placement) -> PackedInt32Array of resident person uids (rules with sleep_from_residents).
var _residents: Callable
var _levels: Dictionary = {}  ## uid -> float current level
var _drawn: Dictionary = {}  ## uid -> int quantised step last drawn
var _flags: Dictionary = {}  ## uid -> bool someone was inside at the last evaluation
var _off_since: Dictionary = {}  ## uid -> game minute the target fell below the level
var _last_time: float = -1.0
var _textures: Dictionary = {}  ## path or "ph:WxH" -> Texture2D (or null)
var _time_source: Callable
var _last_present: Dictionary = {}  ## uid -> game minute someone was last inside (closing-up lamp window).
var _runs: Array[Dictionary] = []  ## structure runs {kind, xa, xb, f, key} with a glow rule (lobby, sky lobby)
var _runs_dirty: bool = true
var _run_levels: Dictionary = {}  ## run key Vector3i(xa, f, kind index) -> float current level
var _run_drawn: Dictionary = {}  ## run key -> int quantised step last drawn
var _dark_t: float = -1.0  ## time of the cached darkness sample (same for every placement at one time)
var _dark: float = 0.0  ## cached `_day_night.sample(_dark_t).darkness`
var _bloom_cfg: Dictionary = GlowBloom.DEFAULT_CONFIG.duplicate()
var _bloom_tex: Dictionary = {}  ## mask path / "ph:WxH" + pad -> ImageTexture (small bloom image)
var _bloom_bytes: int = 0  ## total bytes of the cached bloom textures
var _bloom_node: Node2D  ## child drawn with linear filtering (additive, so order vs the crisp masks is irrelevant)
var _bloom_items: Array = []  ## [texture, dst Rect2, src Rect2 (size 0 = whole), Color]
var _drawn_dark: int = -1  ## quantised darkness at the last draw
var _last_inside: bool = false  ## Set by _target: someone is inside the placement just evaluated.
var _bloom_norm: Dictionary = {}  ## bloom cache key -> float strength factor (reference luminance / mask mean luminance, <= 1)


## `time_source`: Callable() -> float game minutes (continuous, wraps at day length by itself).
func setup(model: TowerModel, day_night: DayNight, camera: CameraRig, time_source: Callable, occupancy: Callable, residents: Callable = Callable()) -> void:
	_residents = residents
	_model = model
	_variants = model.variants
	_day_night = day_night
	_camera = camera
	_time_source = time_source
	_occupancy = occupancy
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	_load_bloom_config("res://assets/data/day_night.json")
	_bloom_node = Node2D.new()
	_bloom_node.name = "Bloom"
	_bloom_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var bmat := CanvasItemMaterial.new()
	bmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_bloom_node.material = bmat
	_bloom_node.draw.connect(_draw_bloom_items)
	add_child(_bloom_node)
	if camera != null:
		camera.moved.connect(queue_redraw)
	model.changed.connect(_on_model_changed)
	snap()


func _load_bloom_config(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		_bloom_cfg = GlowBloom.config_from(parsed as Dictionary)


## Total bytes held by the cached bloom textures (RGBA8).
func bloom_bytes() -> int:
	return _bloom_bytes


func _draw_bloom_items() -> void:
	for it: Array in _bloom_items:
		if (it[2] as Rect2).size == Vector2.ZERO:
			_bloom_node.draw_texture_rect(it[0] as Texture2D, it[1] as Rect2, false, it[3] as Color)
		else:
			_bloom_node.draw_texture_rect_region(it[0] as Texture2D, it[1] as Rect2, it[2] as Rect2, it[3] as Color)


## Cached bloom texture for a mask texture (built once). `key` identifies the mask.
func _bloom_for(key: String, tex: Texture2D, pad: int) -> Texture2D:
	var k := "%s|%d" % [key, pad]
	if not _bloom_tex.has(k):
		var bt: ImageTexture = null
		var img: Image = tex.get_image() if tex != null else null
		if img != null and not img.is_empty():
			var im: Image = GlowBloom.build(img, int(_bloom_cfg["divisor"]), int(_bloom_cfg["blur_passes"]),
					int(_bloom_cfg["radius"]), pad, float(_bloom_cfg["gain"]) * (float(_bloom_cfg["night_gain"]) if key.ends_with("_night.png") else 1.0))
			_bloom_norm[k] = GlowBloom.norm_factor(GlowBloom.mean_luminance(img), float(_bloom_cfg["ref_luma"]), float(_bloom_cfg["min_norm"]))
			bt = ImageTexture.create_from_image(im)
			_bloom_bytes += im.get_width() * im.get_height() * 4
		_bloom_tex[k] = bt
	return _bloom_tex[k]


## Bloom strength factor (<= 1) for a cached bloom, so bold masks do not double up into white-hot light.
func _norm_for(key: String, pad: int) -> float:
	return float(_bloom_norm.get("%s|%d" % [key, pad], 1.0))


func _on_model_changed() -> void:
	_runs_dirty = true
	queue_redraw()


## Rebuilds the structure run list when the model changed (structure runs are cheap to scan, rare to change).
func _refresh_runs() -> void:
	if not _runs_dirty:
		return
	_runs_dirty = false
	_runs = structure_runs(_model.structure_cells())
	for k: Variant in _run_levels.keys():
		if not _runs.any(func(r: Dictionary) -> bool: return r["key"] == k):
			_run_levels.erase(k)


## Target level of a structure run: always-lit rule, deterministic per run via its first cell.
func _run_target(r: Dictionary, t: float) -> float:
	var d: float = _darkness_at(t)
	return GlowModel.glow_level(0, Vector2i(int(r["xa"]), int(r["f"])), str(r["kind"]), 1, int(floor(t)) % 1440, d)


## Evaluates every level at the current time with no fade (load, jump, tests).
func snap() -> void:
	_levels.clear()
	_off_since.clear()
	_last_present.clear()
	_flags.clear()
	_drawn.clear()
	_last_time = float(_time_source.call())
	for p: TowerModel.Placement in _model.placements():
		_levels[p.uid] = _target(p, _last_time)
	_run_levels.clear()
	_run_drawn.clear()
	_runs_dirty = true
	_refresh_runs()
	for r: Dictionary in _runs:
		_run_levels[r["key"]] = _run_target(r, _last_time)
	queue_redraw()


func _process(_delta: float) -> void:
	if _model == null:
		return
	var t: float = float(_time_source.call())
	if not pass_due(t, _last_time, PASS_MINUTES):
		return
	var dt: float = t - _last_time
	_last_time = t
	if dt < 0.0 or dt > 60.0:  # jump: snap, no animation
		snap()
		return
	var changed := false
	for p: TowerModel.Placement in _model.placements():
		if not GlowModel.has_glow(p.def_id):
			continue
		var target: float = _target(p, t)
		var cur: float = float(_levels.get(p.uid, 0.0))
		if target < cur - 0.0001:
			if not _off_since.has(p.uid):
				_off_since[p.uid] = t
			if t - float(_off_since[p.uid]) < GlowModel.off_delay(p.uid, p.cell):
				continue
		else:
			_off_since.erase(p.uid)
		var step: float = dt / FADE_MINUTES
		cur = move_toward(cur, target, step)
		_levels[p.uid] = cur
		if _quant(cur) != int(_drawn.get(p.uid, -1)):
			changed = true
	_refresh_runs()
	for r: Dictionary in _runs:
		var cur_r: float = float(_run_levels.get(r["key"], 0.0))
		cur_r = move_toward(cur_r, _run_target(r, t), dt / FADE_MINUTES)
		_run_levels[r["key"]] = cur_r
		if _quant(cur_r) != int(_run_drawn.get(r["key"], -1)):
			changed = true
	if not changed and _drawn_dark >= 0 and roundi(_darkness_at(t) * LEVEL_STEPS) != _drawn_dark:
		changed = true  # darkness step moved: bloom strength follows it
	if changed:
		queue_redraw()


## True when the per-placement pass should run: the clock moved back (jump) or advanced by `interval` minutes.
## Example: `pass_due(10.2, 10.0, 1.0)` is false, `pass_due(11.0, 10.0, 1.0)` is true.
static func pass_due(t: float, last: float, interval: float) -> bool:
	return t < last or t - last >= interval


func _quant(level: float) -> int:
	return roundi(level * LEVEL_STEPS)


## Darkness at `t`, sampled once per distinct time instead of once per placement (about 1,500 per frame).
func _darkness_at(t: float) -> float:
	if t != _dark_t:
		_dark_t = t
		_dark = _day_night.sample(t).darkness
	return _dark


func _target(p: TowerModel.Placement, t: float) -> float:
	if not GlowModel.has_glow(p.def_id):
		return 0.0
	var minute: int = int(floor(t)) % 1440
	var occ: Vector2i = _occupancy.call(p) as Vector2i if _occupancy.is_valid() else Vector2i(1, 1)
	_last_inside = occ.x > 0
	if _last_inside:
		_last_present[p.uid] = t
	var empty_for: float = t - float(_last_present[p.uid]) if _last_present.has(p.uid) else 1.0e9
	var d: float = _darkness_at(t)
	return GlowModel.glow_level(p.uid, p.cell, p.def_id, occ.x, minute, d, occ.y != 0, empty_for, _residents_asleep(p, t))


## -1 unless the rule follows its residents; else 1 when all of them are asleep at `t` (PeopleView sleep window), 0 otherwise.
func _residents_asleep(p: TowerModel.Placement, t: float) -> int:
	if not _residents.is_valid() or not GlowModel.follows_residents(p.def_id):
		return -1
	var uids: PackedInt32Array = _residents.call(p) as PackedInt32Array
	if uids.is_empty() and GlowModel.legacy_when_empty(p.def_id):
		return -1
	var asleep := PeopleView.all_asleep_time(uids, t, 1440.0, PeopleView.sleep_setting(_variants, "bed_minute", PeopleView.SLEEP_BED_MIN),
			PeopleView.sleep_setting(_variants, "wake_minute", PeopleView.SLEEP_WAKE_MIN), PeopleView.sleep_setting(_variants, "offset_minutes", PeopleView.SLEEP_OFFSET_MIN))
	return 1 if asleep else 0


## Placement rect in world space (same as TowerView).
static func room_rect(p: TowerModel.Placement) -> Rect2:
	var top_left := TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + p.floors_tall - 1))
	return Rect2(top_left, Vector2(p.width * TowerGrid.CELL_W, p.floors_tall * TowerGrid.FLOOR_H - TowerGrid.SLAB_H))


func _draw() -> void:
	if _model == null:
		return
	var vis: Rect2 = _camera.get_visible_world_rect() if _camera != null \
			else get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	_drawn.clear()
	_bloom_items.clear()
	var dq: int = roundi(_darkness_at(_last_time) * LEVEL_STEPS)
	_drawn_dark = dq
	var dark: float = float(dq) / LEVEL_STEPS
	for p: TowerModel.Placement in _model.placements():
		if not GlowModel.has_glow(p.def_id):
			continue
		var level: float = float(_levels.get(p.uid, 0.0))
		var q: int = _quant(level)
		_drawn[p.uid] = q
		level = float(q) / LEVEL_STEPS
		if level <= MIN_LEVEL:
			continue
		var rect := room_rect(p)
		if not rect.intersects(vis):
			continue
		var c := GlowModel.tint(p.uid, p.cell, p.def_id)
		var night: bool = _night_lamp(p, dark) and _has_night_mask(p)
		# Night masks are already low-light (bedside lamp, TV): drawn near full level, not scaled down again.
		c.a = level * (float(_bloom_cfg["night_alpha"]) if night else ALPHA_SCALE)
		_draw_mask(p, rect, c, night)
		_queue_room_bloom(p, rect, c, level, dark, night)
	_refresh_runs()
	_run_drawn.clear()
	for r: Dictionary in _runs:
		var rq: int = _quant(float(_run_levels.get(r["key"], 0.0)))
		_run_drawn[r["key"]] = rq
		var rl: float = float(rq) / LEVEL_STEPS
		if rl <= MIN_LEVEL:
			continue
		var xa: int = int(r["xa"])
		var xb: int = int(r["xb"])
		var f: int = int(r["f"])
		var run_rect := Rect2(TowerGrid.cell_to_world(Vector2i(xa, f)), Vector2((xb - xa) * TowerGrid.CELL_W, TowerGrid.FLOOR_H))
		if not run_rect.intersects(vis):
			continue
		var rc := GlowModel.tint(0, Vector2i(xa, f), str(r["kind"]))
		rc.a = rl * ALPHA_SCALE
		for seg: Dictionary in structure_mask_segments(_variants, str(r["kind"]), xa, xb, f):
			var n: int = int(seg["n"])
			var dst := Rect2(TowerGrid.cell_to_world(Vector2i(int(seg["x"]), f)).round(), Vector2(n * TowerGrid.CELL_W, TowerGrid.FLOOR_H))
			if not dst.intersects(vis):
				continue
			var tex := _load_mask(str(seg["path"]))
			if tex == null:
				continue
			if bool(seg["mirror"]):
				draw_texture_rect(tex, Rect2(dst.position, Vector2(-dst.size.x, dst.size.y)), false, rc)
			else:
				draw_texture_rect_region(tex, dst, Rect2(int(seg["src_x"]), 0, n * TowerGrid.CELL_W, TowerGrid.FLOOR_H), rc)
			_queue_run_bloom(str(seg["path"]), tex, seg, dst, rl, dark, rc)
	_flush_bloom()


## Hands the finished bloom items to the child node (one redraw per quantised change, like the masks).
func _flush_bloom() -> void:
	if _bloom_node != null:
		_bloom_node.queue_redraw()


func _queue_room_bloom(p: TowerModel.Placement, rect: Rect2, c: Color, level: float, dark: float, night: bool = false) -> void:
	var w_px: int = p.width * TowerGrid.CELL_W
	var key: String = mask_path(_variants, p.def_id, p.variant, w_px)
	var tex: Texture2D = _real_mask(p, w_px, night)
	if night and tex != null:
		key = night_mask_path(key)
	if tex == null:
		key = "ph:%dx%d" % [w_px, int(rect.size.y)]
		tex = _placeholder(w_px, int(rect.size.y))
	var pad: int = GlowBloom.pad_for(int(_bloom_cfg["blur_passes"]), int(_bloom_cfg["radius"]))
	var bt := _bloom_for(key, tex, pad)
	if bt == null:
		return
	var grow: float = float(pad * int(_bloom_cfg["divisor"]))
	var big := rect.grow(grow)
	var sc: float = float(_bloom_cfg["scale"])
	var ctr := big.get_center()
	big = Rect2(ctr - big.size * sc * 0.5, big.size * sc)
	var halo: float = GlowBloom.halo_alpha(level, dark, float(_bloom_cfg["strength"]), float(_bloom_cfg["night_floor"]))
	var bc := Color(c.r, c.g, c.b, halo * _norm_for(key, pad))
	_bloom_items.append([bt, big, Rect2(), bc])


func _queue_run_bloom(path: String, tex: Texture2D, seg: Dictionary, dst: Rect2, level: float, dark: float, c: Color) -> void:
	var bt := _bloom_for(path, tex, 0)  # no pad: tiles join seamlessly
	if bt == null:
		return
	var halo: float = GlowBloom.halo_alpha(level, dark, float(_bloom_cfg["strength"]), float(_bloom_cfg["night_floor"]))
	var bc := Color(c.r, c.g, c.b, halo * _norm_for(path, 0))
	var div: float = float(_bloom_cfg["divisor"])
	var n: int = int(seg["n"])
	var src := Rect2(float(int(seg["src_x"])) / div, 0.0, float(n * TowerGrid.CELL_W) / div, float(TowerGrid.FLOOR_H) / div)
	if bool(seg["mirror"]):
		_bloom_items.append([bt, Rect2(dst.position, Vector2(-dst.size.x, dst.size.y)), src, bc])
	else:
		_bloom_items.append([bt, dst, src, bc])


func _load_mask(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]


## Maximal horizontal runs of glowing structure kinds (lobby, sky lobby) in a structure map
## (Vector2i -> kind), the same grouping TowerView draws. Each: {kind, xa, xb (exclusive), f, key}.
static func structure_runs(cells: Dictionary) -> Array[Dictionary]:
	var by_floor: Dictionary = {}
	for c: Vector2i in cells:
		if GlowModel.has_glow(str(cells[c])):
			if not by_floor.has(c.y):
				by_floor[c.y] = []
			(by_floor[c.y] as Array).append(c.x)
	var floors: Array = by_floor.keys()
	floors.sort()
	var out: Array[Dictionary] = []
	for f: int in floors:
		var xs: Array = by_floor[f]
		xs.sort()
		var start: int = int(xs[0])
		var prev: int = start
		var kind: String = str(cells[Vector2i(start, f)])
		for i in range(1, xs.size() + 1):
			var x: int = int(xs[i]) if i < xs.size() else 0
			var k: String = str(cells[Vector2i(x, f)]) if i < xs.size() else ""
			if i < xs.size() and x == prev + 1 and k == kind:
				prev = x
				continue
			out.append({"kind": kind, "xa": start, "xb": prev + 1, "f": f, "key": Vector3i(start, f, 0 if kind == "lobby" else 1)})
			if i < xs.size():
				start = x
				prev = x
				kind = k
	return out


## Glow mask draw segments for a structure run, with the same tile / end-cap / variant selection as TowerView.
## Each: {path, x (first cell), n (cells), mirror (right end cap), src_x (px into the mask)}. Empty when the
## run's art is missing (TowerView then draws its fallback, which has no mask). Lobby: tiles anchored to
## absolute columns (TowerView._draw_tiled_strip). Sky lobby: RoomVariants.sky_segments.
static func structure_mask_segments(variants: RoomVariants, kind: String, xa: int, xb: int, f: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind == "lobby" and variants.lobby_run_listed():
		var lrc: int = variants.lobby_run_endcap_cells()
		var lcells: int = variants.lobby_run_tile_cells()
		for seg: Dictionary in RoomVariants.lobby_run_segments(xa, xb, f, lcells, lrc, variants.lobby_run_tile_count(), variants.lobby_run_entrance_tile()):
			var k: String = str(seg["kind"])
			var src: String = variants.lobby_run_endcap_path(k == "endcap_r") if k != "tile" else variants.lobby_run_tile_path(int(seg["tile"]))
			out.append({"path": src.get_basename() + "_glow.png", "x": int(seg["x"]), "n": int(seg["n"]), "mirror": false, "src_x": 0})
	elif kind == "lobby" or kind == "floor":
		var info: Dictionary = variants.tile_info(kind)
		var tile_cells: int = int(info.get("width_px", 0)) / TowerGrid.CELL_W
		if info.is_empty() or tile_cells <= 0:
			return out
		var path: String = str(info["path"]).get_basename() + "_glow.png"
		var x: int = xa
		while x < xb:
			var offset: int = posmod(x, tile_cells)
			var n: int = mini(tile_cells - offset, xb - x)
			out.append({"path": path, "x": x, "n": n, "mirror": false, "src_x": offset * TowerGrid.CELL_W})
			x += n
	elif kind == TowerModel.SKY_LOBBY_ID:
		var v: int = RoomVariants.sky_variant(f, xa, variants.sky_variant_count())
		var tile_path: String = variants.sky_tile_path(v)
		var tile_cells: int = variants.sky_tile_cells()
		if tile_path == "" or tile_cells <= 0:
			return out
		var cap_path: String = variants.sky_endcap_path(v)
		var cap_cells: int = variants.sky_endcap_cells() if cap_path != "" else 0
		for seg: Dictionary in RoomVariants.sky_segments(xa, xb, tile_cells, cap_cells):
			var is_cap: bool = str(seg["kind"]) != "tile"
			out.append({"path": (cap_path if is_cap else tile_path).get_basename() + "_glow.png", "x": int(seg["x"]), "n": int(seg["n"]),
					"mirror": seg["kind"] == "endcap_r", "src_x": 0})
	return out


func _draw_mask(p: TowerModel.Placement, rect: Rect2, c: Color, night: bool = false) -> void:
	var w_px: int = p.width * TowerGrid.CELL_W
	var real: Texture2D = _real_mask(p, w_px, night)
	if real != null:
		draw_texture_rect(real, rect, false, c)
		return
	draw_texture_rect(_placeholder(w_px, int(rect.size.y)), rect, false, c)


## `<basename>_glow.png` beside the day sprite, or null when absent.
## With `night` the `_glow_night` mask (bedside lamp and TV only) is preferred; rooms without one use the main mask.
func _real_mask(p: TowerModel.Placement, w_px: int, night: bool = false) -> Texture2D:
	var path: String = mask_path(_variants, p.def_id, p.variant, w_px)
	if path == "":
		return null
	if night:
		var npath: String = night_mask_path(path)
		if not _textures.has(npath):
			_textures[npath] = load(npath) as Texture2D if ResourceLoader.exists(npath) else null
		if _textures[npath] != null:
			return _textures[npath]
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]


## res:// path of the glow mask for a room ("" when the room has no day sprite listed).
static func mask_path(variants: RoomVariants, def_id: String, variant: int, w_px: int) -> String:
	var day: String = variants.sprite_path(def_id, variant, w_px)
	if day == "" and def_id == "lobby":
		day = str(variants.tile_info("lobby").get("path", ""))
	return "" if day == "" else day.get_basename() + "_glow.png"


## True when the placement's variant ships a `_glow_night` mask.
func _has_night_mask(p: TowerModel.Placement) -> bool:
	var path: String = mask_path(_variants, p.def_id, p.variant, p.width * TowerGrid.CELL_W)
	if path == "":
		return false
	var npath: String = night_mask_path(path)
	if not _textures.has(npath):
		_textures[npath] = load(npath) as Texture2D if ResourceLoader.exists(npath) else null
	return _textures[npath] != null


## `<x>_glow.png` -> `<x>_glow_night.png`.
static func night_mask_path(path: String) -> String:
	return path.get_basename() + "_night.png"


## True when the room is in its night-lamp state (only bedside lamp and TV lit): GlowModel.night_lamp_active.
func _night_lamp(p: TowerModel.Placement, dark: float) -> bool:
	return GlowModel.night_lamp_active(p.uid, p.cell, p.def_id, int(floor(_last_time)) % 1440, dark, _residents_asleep(p, _last_time))


## Procedural stand-in mask: black, warm window panes on the back wall, one lamp pool. Built once per size.
func _placeholder(w: int, h: int) -> Texture2D:
	var key := "ph:%dx%d" % [w, h]
	if not _textures.has(key):
		_textures[key] = build_placeholder(w, h)
	return _textures[key]


## Static so tests can check it. Opaque black image with warm rectangles and a soft lamp pool.
static func build_placeholder(w: int, h: int) -> ImageTexture:
	w = maxi(1, w)
	h = maxi(1, h)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	var win := Color("#E0A860")
	var pane_w := 56
	var pane_h := maxi(8, int(h * 0.3))
	var pitch := 128
	var n := maxi(1, w / pitch)
	for i in n:
		var x0 := int((i + 0.5) * float(w) / n) - pane_w / 2
		img.fill_rect(Rect2i(maxi(0, x0), int(h * 0.18), mini(pane_w, w), pane_h), win)
	var cx := w / 2
	var cy := int(h * 0.85)
	var r := mini(60, w / 2)
	for y in range(maxi(0, cy - r / 2), mini(h, cy + r / 2)):
		for x in range(maxi(0, cx - r), mini(w, cx + r)):
			var dx := float(x - cx) / float(r)
			var dy := float(y - cy) / (float(r) * 0.5)
			var a := clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0) * 0.8
			if a > 0.0:
				img.set_pixel(x, y, Color("#FFD9A0") * Color(a, a, a, 1.0))
	return ImageTexture.create_from_image(img)
