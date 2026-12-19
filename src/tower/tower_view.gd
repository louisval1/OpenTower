class_name TowerView
extends Node2D
## Draws the tower cross-section with placeholder art (palette from design/GDD.md section 12).
##
## Pure presentation: reads TowerModel and TowerGrid, owns no game state. Only the visible
## world rectangle is drawn. Redraws only when something drawn changes: model.changed, preview and
## selection changes, camera movement, grid toggle, and a hotel room flipping dirty/clean (the one
## sim read in `_draw`, through `dirty_source`). Ambient is a `self_modulate`, so it needs no redraw.

const SLAB := Color("#3B4250")
const WALL := Color("#8C8F96")
const LOBBY_WALL := Color("#B9B3A5")
const SKY_SLAB := Color("#C9A24A")
const SKY_TRIM := Color("#E8D9A8")
const GROUND := Color("#4A3F36")
const LOT_LINE := Color("#F2B33D", 0.5)
const GRID_LINE := Color(1, 1, 1, 0.07)
const AMBER := Color("#F2B33D")
const GHOST_OK := Color("#5FA36A", 0.55)
const GHOST_BAD := Color("#D9534F", 0.55)
const TEXT := Color("#1E2A3F")
const LABEL_TEXT := Color("#E9E1D3")

var model: TowerModel
## Camera used for culling; if null the viewport canvas transform is used.
var camera: CameraRig:
	set(value):
		camera = value
		if camera != null and not camera.moved.is_connected(queue_redraw):
			camera.moved.connect(queue_redraw)
var show_grid: bool = false:
	set(value):
		show_grid = value
		queue_redraw()

const SPRITE_DIR := "res://assets/sprites/"
## Sprite basename per facility id (Codex art, AR-002); layers are wall then furniture.
const FACILITY_SPRITES := {
	"office": "office_suite",
	"apartment": "apartment",
	"snack_bar": "snack_bar",
}

## Optional `func(placement_uid: int) -> bool`: true when that hotel room is dirty (set by main via bind_dirty).
var dirty_source: Callable = Callable()
var _textures: Dictionary = {}
var _anim_frame: int = 0  ## current escalator tread frame (see RoomVariants.anim_frame)
var _anim_clock: Callable = Callable()  ## optional `func() -> float` seconds; tests/evidence may override
var _preview: Array[Dictionary] = []
var _label_layer: Node2D  ## see _ghost_labels()
var _selected: TowerModel.Placement
## Screen x the run handles must stay left of (floor ruler edge); INF = no limit. Set by BuildController.
var handle_limit_x: float = INF
var _handle_edges: PackedVector2Array = PackedVector2Array()  ## [left, right] world edge points, or empty.
## Number of `_draw` calls since creation (perf counter for tests and captures).
var draw_count: int = 0
## Per placement uid: [clean sprite path, dirty sprite path]; cleared on model.changed.
var _path_cache: Dictionary = {}
## Per structure kind: tile_info result; cleared on model.changed.
var _tile_cache: Dictionary = {}
## Floor label strings by floor number (labels never change).
var _label_cache: Dictionary = {}
## Hotel placements (those with a dirty twin) and the dirty flag last seen by the poll for each uid.
var _hotels: Array[TowerModel.Placement] = []
var _hotels_valid: bool = false
var _dirty_seen: Dictionary = {}


## Binds the model and redraws when it changes.
func setup(m: TowerModel) -> void:
	model = m
	model.changed.connect(_on_model_changed)
	queue_redraw()


func _on_model_changed() -> void:
	_path_cache.clear()
	_tile_cache.clear()
	_hotels_valid = false
	queue_redraw()


## Wires the dirty-room lookup. `changed_signal` (e.g. Simulation.minute_ticked) is only a cheap poll
## trigger: a redraw is queued when a hotel room's dirty flag differs from the one last drawn (the
## sim moves DIRTY to CLEANING without a signal, so room_dirty_changed alone would miss that flip).
## `immediate_signal` (Simulation.room_dirty_changed(uid, dirty)) queues a redraw at once.
func bind_dirty(source: Callable, changed_signal: Signal, immediate_signal: Signal = Signal()) -> void:
	dirty_source = source
	if not changed_signal.is_connected(_on_dirty_tick):
		changed_signal.connect(_on_dirty_tick)
	if not immediate_signal.is_null() and not immediate_signal.is_connected(_on_dirty_tick):
		immediate_signal.connect(_on_dirty_tick)


## Sets the night ambient multiply for the structure draw (one `self_modulate`; children such as
## people and lifts are not affected). `Color.WHITE` is the untouched day art.
func set_ambient(color: Color) -> void:
	self_modulate = color


## Escalator treads loop at the fps in room_variants.json (always, ~6 fps). Redraws only when the
## frame index changes and the tower has an escalator, so an idle tower costs one cheap check a frame.
func _process(_delta: float) -> void:
	if model == null or model.variants.anim_frame_count("escalator") <= 0:
		return
	var t: float = _anim_clock.call() if _anim_clock.is_valid() else float(Time.get_ticks_msec()) / 1000.0
	var f: int = RoomVariants.anim_frame(t, model.variants.anim_fps("escalator"), model.variants.anim_frame_count("escalator"))
	if f == _anim_frame:
		return
	_anim_frame = f
	for p in model.placements_cached():
		if p.def_id == "escalator":
			queue_redraw()
			return



func _on_dirty_tick(_a: Variant = null, _b: Variant = null) -> void:
	if model == null or not dirty_source.is_valid():
		return
	if not _hotels_valid:
		_hotels.clear()
		for p in model.placements_cached():
			if model.variants.has_dirty(p.def_id):
				_hotels.append(p)
		_hotels_valid = true
	var changed := false
	for p in _hotels:
		var d := bool(dirty_source.call(p.uid))
		if d != bool(_dirty_seen.get(p.uid, false)):
			_dirty_seen[p.uid] = d
			changed = true
	if changed:
		queue_redraw()


## Sprite for a placement: the dirty twin when the room is dirty and its file exists, else the clean one.
func _room_texture(p: TowerModel.Placement) -> Texture2D:
	var paths: PackedStringArray = _path_cache.get(p.uid, PackedStringArray()) as PackedStringArray
	if paths.is_empty():
		var w: int = p.width * TowerGrid.CELL_W
		paths = PackedStringArray([model.variants.sprite_path(p.def_id, p.variant, w), model.variants.dirty_sprite_path(p.def_id, p.variant, w)])
		_path_cache[p.uid] = paths
	if dirty_source.is_valid() and model.variants.has_dirty(p.def_id) and bool(dirty_source.call(p.uid)):
		var d := _abs_sprite(paths[1])
		if d != null:
			return d
	return _abs_sprite(paths[0])


const GHOST_LABEL_MIN_PX := 14.0

## Shows ghost rectangles: {cell:Vector2i, size:Vector2i, valid:bool, label:String}.
func set_preview(rects: Array[Dictionary]) -> void:
	_preview = rects
	queue_redraw()


func clear_preview() -> void:
	if not _preview.is_empty():
		_preview = []
		queue_redraw()


## Shows the two run-end handles (touch). Edges are world points at the run's outer left/right edge,
## mid-row; pass an empty array to hide. Handles draw RunHandles.HANDLE_PX square on screen at any zoom.
func set_run_handles(edges: PackedVector2Array) -> void:
	if edges != _handle_edges:
		_handle_edges = edges
		queue_redraw()


## Highlights a placement (or clears with null).
func set_selected(p: TowerModel.Placement) -> void:
	_selected = p
	queue_redraw()


## Loads a sprite once; returns null when the file is missing so callers fall back to rects.
func _sprite(rel_path: String) -> Texture2D:
	if not _textures.has(rel_path):
		var path := SPRITE_DIR + rel_path
		_textures[rel_path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[rel_path]


## Like `_sprite` for a full res:// path ("" or a missing file gives null).
func _abs_sprite(path: String) -> Texture2D:
	if path == "":
		return null
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]


func _visible_rect() -> Rect2:
	if camera != null:
		return camera.get_visible_world_rect()
	return get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()


func _draw() -> void:
	if model == null:
		return
	draw_count += 1
	var vis := _visible_rect().grow(float(TowerGrid.CELL_W))
	var zoom_f := camera.zoom.x if camera != null else 1.0
	var font := ThemeDB.fallback_font
	var fsize := clampi(roundi(14.0 / zoom_f), 14, 28)
	var lot_w := float(TowerGrid.LOT_CELLS * TowerGrid.CELL_W)

	# Ground and underground fill across the whole visible width.
	if vis.end.y > 0.0:
		draw_rect(Rect2(vis.position.x, 0.0, vis.size.x, vis.end.y), GROUND)

	var x0 := clampi(floori(vis.position.x / TowerGrid.CELL_W), 0, TowerGrid.LOT_CELLS)
	var x1 := clampi(ceili(vis.end.x / TowerGrid.CELL_W), 0, TowerGrid.LOT_CELLS)
	var f_lo := maxi(TowerGrid.MIN_FLOOR, ceili(-vis.end.y / TowerGrid.FLOOR_H) - 1)
	var f_hi := mini(TowerGrid.MAX_FLOOR, ceili(-vis.position.y / TowerGrid.FLOOR_H) - 1)

	_draw_structure(x0, x1, f_lo, f_hi)
	if show_grid:
		_draw_grid(x0, x1, f_lo, f_hi)

	# Lot outline.
	var top := float(-(TowerGrid.MAX_FLOOR + 1) * TowerGrid.FLOOR_H)
	var bottom := float(-TowerGrid.MIN_FLOOR * TowerGrid.FLOOR_H)
	draw_rect(Rect2(0.0, top, lot_w, bottom - top), LOT_LINE, false, 2.0 / zoom_f)
	draw_line(Vector2(vis.position.x, 0.0), Vector2(vis.end.x, 0.0), SLAB, 3.0 / zoom_f)

	# Floor labels at the left of the lot.
	for f in range(f_lo, f_hi + 1):
		var y := float(-f * TowerGrid.FLOOR_H) - 8.0 * TowerGrid.LEGACY_SCALE
		draw_string(font, Vector2(-64.0 * TowerGrid.LEGACY_SCALE, y), _floor_label(f), HORIZONTAL_ALIGNMENT_RIGHT, 52.0 * TowerGrid.LEGACY_SCALE, fsize, LABEL_TEXT)

	_draw_facilities(vis, font, fsize, zoom_f)
	# Basement: dimmed, and the opaque ground fill above means no sky shows underground (spec m7 3.1).
	var dim: Rect2 = EndgameUi.basement_dim_rect(vis)
	if dim.size != Vector2.ZERO:
		draw_rect(dim, Color(0.0, 0.0, 0.0, EndgameUi.BASEMENT_DIM_ALPHA))

	if _selected != null:
		draw_rect(_placement_rect(_selected).grow(2.0), AMBER, false, 3.0 / zoom_f)

	for r in _preview:
		var cell: Vector2i = r["cell"]
		var sz: Vector2i = r["size"]
		var rect := Rect2(TowerGrid.cell_to_world(Vector2i(cell.x, cell.y + sz.y - 1)), Vector2(sz.x * TowerGrid.CELL_W, sz.y * TowerGrid.FLOOR_H))
		var ok: bool = r["valid"]
		draw_rect(rect, GHOST_OK if ok else GHOST_BAD)
		draw_rect(rect, Color(GHOST_OK.r, GHOST_OK.g, GHOST_OK.b, 1.0) if ok else Color(GHOST_BAD.r, GHOST_BAD.g, GHOST_BAD.b, 1.0), false, 2.0 / zoom_f)

	_ghost_labels().queue_redraw()  # labels live on a raised layer so the utility-view dim never washes them out

	if _handle_edges.size() == 2:
		var px := RunHandles.HANDLE_PX / zoom_f
		for i in 2:
			var h := RunHandles.Handle.LEFT if i == 0 else RunHandles.Handle.RIGHT
			var c := _handle_edges[i] + Vector2(-px if h == RunHandles.Handle.LEFT else px, 0.0) * 0.5
			if handle_limit_x < INF:  # clamp in screen space, then back to world
				var ct := get_viewport().get_canvas_transform()
				var sc := RunHandles.center_for(ct * _handle_edges[i], h, handle_limit_x)
				c = ct.affine_inverse() * sc
			var hr := Rect2(c - Vector2(px, px) * 0.5, Vector2(px, px))
			draw_rect(hr, Color(AMBER.r, AMBER.g, AMBER.b, 0.85))
			draw_rect(hr, Color(0.1, 0.1, 0.12, 1.0), false, 2.0 / zoom_f)
			var ax := 1.0 if h == RunHandles.Handle.RIGHT else -1.0  # arrow points outward
			var m := px * 0.2
			draw_colored_polygon(PackedVector2Array([c + Vector2(ax * m, 0), c + Vector2(-ax * m, -m), c + Vector2(-ax * m, m)]),
				Color(0.1, 0.1, 0.12, 1.0))


## Raised child layer (z above the utility-view dim) that draws the ghost labels; created on first use.
func _ghost_labels() -> Node2D:
	if _label_layer == null:
		_label_layer = Node2D.new()
		_label_layer.name = "GhostLabels"
		_label_layer.z_index = 3
		_label_layer.draw.connect(_draw_ghost_labels)
		add_child(_label_layer)
	return _label_layer


func _draw_ghost_labels() -> void:
	var zoom_f := camera.zoom.x if camera != null else 1.0
	var font := ThemeDB.fallback_font
	for r in _preview:
		var label: String = r.get("label", "")
		if label == "":
			continue
		var cell: Vector2i = r["cell"]
		var sz: Vector2i = r["size"]
		var pos := TowerGrid.cell_to_world(Vector2i(cell.x, cell.y + sz.y - 1))
		_label_layer.draw_set_transform(Vector2.ZERO)
		_draw_ghost_label(font, pos, label, zoom_f)


## Ghost reason label: at least GHOST_LABEL_MIN_PX on screen at any zoom, on a dark backing plate.
func _draw_ghost_label(font: Font, rect_pos: Vector2, label: String, zoom_f: float) -> void:
	var fs := maxi(1, ceili(GHOST_LABEL_MIN_PX / maxf(zoom_f, 0.01)))
	var pad := 4.0 / maxf(zoom_f, 0.01)
	var ts := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var plate := Rect2(rect_pos + Vector2(0.0, -ts.y - pad * 2.0), ts + Vector2(pad * 2.0, pad * 2.0))
	_label_layer.draw_rect(plate, Color(0.08, 0.07, 0.1, 0.94))
	_label_layer.draw_string(font, plate.position + Vector2(pad, pad + font.get_ascent(fs)), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _floor_label(f: int) -> String:
	if not _label_cache.has(f):
		_label_cache[f] = TowerGrid.floor_label(f)
	return _label_cache[f]


func _placement_rect(p: TowerModel.Placement) -> Rect2:
	var top_left := TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + p.floors_tall - 1))
	return Rect2(
		top_left,
		Vector2(p.width * TowerGrid.CELL_W, p.floors_tall * TowerGrid.FLOOR_H - TowerGrid.SLAB_H)
	)


func _draw_structure(x0: int, x1: int, f_lo: int, f_hi: int) -> void:
	for f in range(f_lo, f_hi + 1):
		var run_start := -1
		var run_kind := ""
		for x in range(x0, x1 + 1):
			var kind := model.structure_at(Vector2i(x, f)) if x < x1 else ""
			if kind != run_kind:
				if run_kind != "":
					_draw_run(run_start, x, f, run_kind)
				run_start = x
				run_kind = kind


func _draw_run(xa: int, xb: int, f: int, kind: String) -> void:
	if kind == TowerModel.SKY_LOBBY_ID:
		if not _draw_sky_lobby_run(xa, xb, f):
			_draw_sky_lobby_fallback(xa, xb, f)
		return
	if kind == "lobby" and _draw_lobby_run(xa, xb, f):
		return
	var prefix := "structure/lobby_" if kind == "lobby" else "structure/empty_floor_"
	if _draw_tiled_strip(xa, xb, f, kind):
		return
	var left := _sprite(prefix + "left_day.png")
	var middle := _sprite(prefix + "middle_day.png")
	var right := _sprite(prefix + "right_day.png")
	if left != null and middle != null and right != null:
		for x in range(xa, xb):
			var tile := middle
			if x == xa:
				tile = left
			elif x == xb - 1:
				tile = right
			# Legacy sprites were drawn for 32 px cells: scale them to the current cell size.
			draw_texture_rect(tile, Rect2(TowerGrid.cell_to_world(Vector2i(x, f)).round(),
					tile.get_size() * TowerGrid.LEGACY_SCALE), false)
		return
	var p := TowerGrid.cell_to_world(Vector2i(xa, f))
	var w := float((xb - xa) * TowerGrid.CELL_W)
	var wall_h := float(TowerGrid.FLOOR_H - TowerGrid.SLAB_H)
	draw_rect(Rect2(p, Vector2(w, wall_h)), LOBBY_WALL if kind == "lobby" else WALL)
	draw_rect(Rect2(p + Vector2(0.0, wall_h), Vector2(w, TowerGrid.SLAB_H)), SLAB)


## Draws the glossy lobby / empty-floor strip tiled across cells xa..xb-1 of floor `f`. The tile pattern is
## anchored to absolute columns so neighbouring runs line up. False when the art is missing.
## Sky lobby floor strip: warm wall, gold slab and a thin trim line, so it reads apart from lobby and empty floor.
func _draw_sky_lobby_fallback(xa: int, xb: int, f: int) -> void:
	var def := model.catalog.get_def("sky_lobby")
	var base: Color = def.color if def != null else Color("#F4EBD8")
	var p := TowerGrid.cell_to_world(Vector2i(xa, f))
	var w := float((xb - xa) * TowerGrid.CELL_W)
	var wall_h := float(TowerGrid.FLOOR_H - TowerGrid.SLAB_H)
	draw_rect(Rect2(p, Vector2(w, wall_h)), base.darkened(0.2))
	draw_rect(Rect2(p + Vector2(0.0, wall_h * 0.62), Vector2(w, 4.0)), SKY_TRIM)
	draw_rect(Rect2(p + Vector2(0.0, wall_h), Vector2(w, TowerGrid.SLAB_H)), SKY_SLAB)


func _draw_tiled_strip(xa: int, xb: int, f: int, kind: String) -> bool:
	if not _tile_cache.has(kind):
		_tile_cache[kind] = model.variants.tile_info(kind)
	var info: Dictionary = _tile_cache[kind]
	if info.is_empty():
		return false
	var tex := _abs_sprite(info["path"] as String)
	var tile_cells: int = int(info["width_px"]) / TowerGrid.CELL_W
	if tex == null or tile_cells <= 0:
		return false
	var x := xa
	while x < xb:
		var offset := x % tile_cells
		var n := mini(tile_cells - offset, xb - x)
		var dst := Rect2(TowerGrid.cell_to_world(Vector2i(x, f)).round(), Vector2(n * TowerGrid.CELL_W, TowerGrid.FLOOR_H))
		var src := Rect2(offset * TowerGrid.CELL_W, 0, n * TowerGrid.CELL_W, TowerGrid.FLOOR_H)
		draw_texture_rect_region(tex, dst, src)
		x += n
	return true


## Glossy sky lobby run: endcap, 512 px tiles from the run start, mirrored endcap. One art variant (t1/t2)
## per run, deterministic in (floor, run start). False when the art is missing, so the caller uses the old fallback.
func _draw_sky_lobby_run(xa: int, xb: int, f: int) -> bool:
	var rv: RoomVariants = model.variants
	var v: int = RoomVariants.sky_variant(f, xa, rv.sky_variant_count())
	var tile := _abs_sprite(rv.sky_tile_path(v))
	var cap := _abs_sprite(rv.sky_endcap_path(v))
	var tile_cells: int = rv.sky_tile_cells()
	if tile == null or tile_cells <= 0:
		return false
	var cap_cells: int = rv.sky_endcap_cells() if cap != null else 0
	for seg: Dictionary in RoomVariants.sky_segments(xa, xb, tile_cells, cap_cells):
		var n: int = int(seg["n"])
		var dst := Rect2(TowerGrid.cell_to_world(Vector2i(int(seg["x"]), f)).round(), Vector2(n * TowerGrid.CELL_W, TowerGrid.FLOOR_H))
		match seg["kind"]:
			"endcap_l":
				draw_texture_rect(cap, dst, false)
			"endcap_r":
				draw_texture_rect(cap, Rect2(dst.position, Vector2(-dst.size.x, dst.size.y)), false)  # negative width mirrors, rect stays at dst
			_:
				draw_texture_rect_region(tile, dst, Rect2(0, 0, n * TowerGrid.CELL_W, TowerGrid.FLOOR_H))
	return true


## Glossy ground lobby run: left cap, 512 px tiles (picked by RoomVariants.lobby_run_segments, entrance near
## the middle), a distinct right cap. False when the art is missing, so the old single-tile strip is used.
func _draw_lobby_run(xa: int, xb: int, f: int) -> bool:
	var rv: RoomVariants = model.variants
	if not rv.lobby_run_listed():
		return false
	var tiles: Array[Texture2D] = []
	for i: int in rv.lobby_run_tile_count():
		var t := _abs_sprite(rv.lobby_run_tile_path(i))
		if t == null:
			return false
		tiles.append(t)
	var cap_l := _abs_sprite(rv.lobby_run_endcap_path(false))
	var cap_r := _abs_sprite(rv.lobby_run_endcap_path(true))
	var cap_cells: int = rv.lobby_run_endcap_cells() if (cap_l != null and cap_r != null) else 0
	for seg: Dictionary in RoomVariants.lobby_run_segments(xa, xb, f, rv.lobby_run_tile_cells(), cap_cells, tiles.size(), rv.lobby_run_entrance_tile()):
		var n: int = int(seg["n"])
		var dst := Rect2(TowerGrid.cell_to_world(Vector2i(int(seg["x"]), f)).round(), Vector2(n * TowerGrid.CELL_W, TowerGrid.FLOOR_H))
		match seg["kind"]:
			"endcap_l":
				draw_texture_rect(cap_l, dst, false)
			"endcap_r":
				draw_texture_rect(cap_r, dst, false)
			_:
				draw_texture_rect_region(tiles[int(seg["tile"])], dst, Rect2(0, 0, n * TowerGrid.CELL_W, TowerGrid.FLOOR_H))
	return true


func _draw_grid(x0: int, x1: int, f_lo: int, f_hi: int) -> void:
	var y_top := float(-(f_hi + 1) * TowerGrid.FLOOR_H)
	var y_bot := float(-f_lo * TowerGrid.FLOOR_H)
	for x in range(x0, x1 + 1):
		var wx := float(x * TowerGrid.CELL_W)
		draw_line(Vector2(wx, y_top), Vector2(wx, y_bot), GRID_LINE)
	for f in range(f_lo, f_hi + 2):
		var wy := float(-f * TowerGrid.FLOOR_H)
		draw_line(Vector2(x0 * TowerGrid.CELL_W, wy), Vector2(x1 * TowerGrid.CELL_W, wy), GRID_LINE)


func _draw_facilities(vis: Rect2, font: Font, fsize: int, zoom_f: float) -> void:
	for p in model.placements_cached():
		var rect := _placement_rect(p)
		if not rect.intersects(vis):
			continue
		var def := model.catalog.get_def(p.def_id)
		if def != null and def.is_shaft():
			continue  # LiftView draws shafts
		if _draw_facility_sprites(p):
			continue
		var col := def.color if def != null else Color.MAGENTA
		var inner := rect.grow(-2.0)
		draw_rect(inner, col)
		draw_rect(inner, col.darkened(0.45), false, 2.0 / zoom_f)
		if p.def_id == "stairs" or p.def_id == "escalator":
			_draw_stairs(inner, p.floors_tall, col.darkened(0.5), zoom_f)
		var name_text := def.name if def != null else p.def_id
		var tc := TEXT if col.get_luminance() > 0.45 else Color.WHITE
		draw_string(font, inner.position + Vector2(6.0, float(fsize) + 4.0), name_text, HORIZONTAL_ALIGNMENT_LEFT, inner.size.x - 8.0, fsize, tc)


## Draws the Codex sprites for a placement; false means no art exists, use the placeholder.
func _draw_facility_sprites(p: TowerModel.Placement) -> bool:
	var origin := TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + p.floors_tall - 1))
	var glossy := _room_texture(p)
	if glossy != null and model.variants.is_whole_footprint(p.def_id):
		# One image over the whole multi-floor footprint (cinema, escalator); escalator treads animate.
		if p.def_id == "escalator":
			var step := _abs_sprite(model.variants.anim_frame_path(p.def_id, _anim_frame, p.variant))
			if step != null:
				glossy = step
		var top := TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + p.floors_tall - 1)).round()
		draw_texture_rect(glossy, Rect2(top, Vector2(p.width * TowerGrid.CELL_W, p.floors_tall * TowerGrid.FLOOR_H)), false)
		return true
	if glossy != null:
		# One flattened sprite per floor (slab baked in); stairs repeat per floor.
		for i in p.floors_tall:
			var pos := TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + i)).round()
			draw_texture_rect(glossy, Rect2(pos, Vector2(p.width * TowerGrid.CELL_W, TowerGrid.FLOOR_H)), false)
		return true
	if p.def_id == "stairs":
		var stairs := _sprite("transport/stairs.png")
		if stairs == null:
			return false
		for i in p.floors_tall:
			draw_texture_rect(stairs, Rect2(TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + i)).round(),
					stairs.get_size() * TowerGrid.LEGACY_SCALE), false)
		return true
	if p.def_id == "escalator":
		return _draw_escalator_sprite(p)
	if not FACILITY_SPRITES.has(p.def_id):
		return false
	var base: String = "facilities/%s_vacant_" % FACILITY_SPRITES[p.def_id]
	var wall := _sprite(base + "wall.png")
	var furniture := _sprite(base + "furniture.png")
	if wall == null or furniture == null:
		return false
	draw_texture_rect(wall, Rect2(origin.round(), wall.get_size() * TowerGrid.LEGACY_SCALE), false)
	draw_texture_rect(furniture, Rect2(origin.round(), furniture.get_size() * TowerGrid.LEGACY_SCALE), false)
	return true


## Escalator art: one 768x128 (legacy 32 px) sprite is a 6-wide, 2-floor piece, repeated per two floors.
## False when the file is missing (placeholder rect with arrows is drawn instead).
func _draw_escalator_sprite(p: TowerModel.Placement) -> bool:
	var tex := _sprite("transport/escalator.png")
	if tex == null:
		return false
	var h := float(TowerGrid.FLOOR_H)
	for i in p.floors_tall:
		var pos := TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + i)).round()
		draw_texture_rect(tex, Rect2(pos, Vector2(p.width * TowerGrid.CELL_W, h)), false)
	return true


func _draw_stairs(inner: Rect2, floors: int, col: Color, zoom_f: float) -> void:
	# Zigzag: one diagonal run per floor, alternating direction.
	var seg_h := inner.size.y / float(floors)
	for i in floors:
		var y_top := inner.position.y + seg_h * i
		var a := Vector2(inner.position.x + 6.0, y_top + seg_h - 6.0)
		var b := Vector2(inner.end.x - 6.0, y_top + 6.0)
		if i % 2 == 1:
			a.x = inner.end.x - 6.0
			b.x = inner.position.x + 6.0
		draw_line(a, b, col, 3.0 / zoom_f)
