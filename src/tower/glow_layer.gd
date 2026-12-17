class_name GlowLayer
extends Node2D
## Additive lit-window / lamp glow, drawn at each room rect after the tower structure.
## Sibling of TowerView (not a child) so people and lifts are not tinted twice.
##
## Implements design/quick-specs/day-night-lighting.md sections 2 and 4. Mask per room:
## `<day sprite basename>_glow.png` beside the day sprite (AR-011), loaded only if it exists,
## else a procedural placeholder (built once per size). Real masks swap in with no code change.
## Redraws only when a level steps (1/32) or a target flips; fades over FADE_MINUTES of game time.

const FADE_MINUTES := 15.0
const LEVEL_STEPS := 32.0
const ALPHA_SCALE := 0.6
const MIN_LEVEL := 0.02

var _model: TowerModel
var _variants: RoomVariants
var _day_night: DayNight
var _camera: CameraRig
## Callable(placement) -> Vector2i(present count, 1 if leased else 0). Defaults to (1, 1).
var _occupancy: Callable
var _levels: Dictionary = {}  ## uid -> float current level
var _drawn: Dictionary = {}  ## uid -> int quantised step last drawn
var _flags: Dictionary = {}  ## uid -> bool someone was inside at the last evaluation
var _off_since: Dictionary = {}  ## uid -> game minute the target fell below the level
var _last_time: float = -1.0
var _textures: Dictionary = {}  ## path or "ph:WxH" -> Texture2D (or null)
var _time_source: Callable
var _last_present: Dictionary = {}  ## uid -> game minute someone was last inside (closing-up lamp window).
var _last_inside: bool = false  ## Set by _target: someone is inside the placement just evaluated.


## `time_source`: Callable() -> float game minutes (continuous, wraps at day length by itself).
func setup(model: TowerModel, day_night: DayNight, camera: CameraRig, time_source: Callable, occupancy: Callable) -> void:
	_model = model
	_variants = model.variants
	_day_night = day_night
	_camera = camera
	_time_source = time_source
	_occupancy = occupancy
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	if camera != null:
		camera.moved.connect(queue_redraw)
	model.changed.connect(queue_redraw)
	snap()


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
	queue_redraw()


func _process(_delta: float) -> void:
	if _model == null:
		return
	var t: float = float(_time_source.call())
	if t == _last_time:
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
	if changed:
		queue_redraw()


func _quant(level: float) -> int:
	return roundi(level * LEVEL_STEPS)


func _target(p: TowerModel.Placement, t: float) -> float:
	if not GlowModel.has_glow(p.def_id):
		return 0.0
	var minute: int = int(floor(t)) % 1440
	var occ: Vector2i = _occupancy.call(p) as Vector2i if _occupancy.is_valid() else Vector2i(1, 1)
	_last_inside = occ.x > 0
	if _last_inside:
		_last_present[p.uid] = t
	var empty_for: float = t - float(_last_present[p.uid]) if _last_present.has(p.uid) else 1.0e9
	var d: float = _day_night.sample(t).darkness
	return GlowModel.glow_level(p.uid, p.cell, p.def_id, occ.x, minute, d, occ.y != 0, empty_for)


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
		c.a = level * ALPHA_SCALE
		_draw_mask(p, rect, c)


func _draw_mask(p: TowerModel.Placement, rect: Rect2, c: Color) -> void:
	var w_px: int = p.width * TowerGrid.CELL_W
	var real: Texture2D = _real_mask(p, w_px)
	if real != null:
		draw_texture_rect(real, rect, false, c)
		return
	draw_texture_rect(_placeholder(w_px, int(rect.size.y)), rect, false, c)


## `<basename>_glow.png` beside the day sprite, or null when absent.
func _real_mask(p: TowerModel.Placement, w_px: int) -> Texture2D:
	var path: String = mask_path(_variants, p.def_id, p.variant, w_px)
	if path == "":
		return null
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]


## res:// path of the glow mask for a room ("" when the room has no day sprite listed).
static func mask_path(variants: RoomVariants, def_id: String, variant: int, w_px: int) -> String:
	var day: String = variants.sprite_path(def_id, variant, w_px)
	if day == "" and def_id == "lobby":
		day = str(variants.tile_info("lobby").get("path", ""))
	return "" if day == "" else day.get_basename() + "_glow.png"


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
