class_name Minimap
extends Control
## Collapsible whole-tower elevation, bottom-right (design/ui/ux-spec.md section 3.5).
##
## Facilities are drawn as blocks coloured by FacilityDef.color AND filled with a pattern chosen by
## the def's build tab (stripes, dots, cross-hatch, plain), so type never relies on colour alone. The
## camera view is a framed rectangle. Tap, click or drag in the body to move the camera; the mouse
## wheel steps the main camera zoom. A 48 px chevron button in the header collapses the body.
##
## Camera: like FloorRuler, every pan emits `minimap_pan_requested(world_pos)`, and with
## `drive_camera` (default true) it also calls the existing public `CameraRig.center_on()` on the
## viewport's current Camera2D. The touch/camera thread may set `drive_camera = false` and connect the
## signal instead. Zoom uses `CameraRig.zoom_step_at()` the same way.
##
## Problems: `problem_provider` returns Dictionary floor -> severity (FloorRuler.SEV_*); pips are
## drawn at the right edge of the body on the problem's floor, with distinct shapes.

## The player tapped or dragged to world position `world_pos` (centre the camera there).
signal minimap_pan_requested(world_pos: Vector2)
## The body collapsed (true) or expanded (false). Hud forwards it via notify_dock_toggled(&"minimap", ...).
signal collapse_toggled(collapsed: bool)

const HEADER_H: float = 48.0  ## Header height, also the chevron hit size (minimum 48 px).
const BODY_SIZE := Vector2(280.0, 120.0)
const COLLAPSED_W: float = 176.0  ## Width of the slim collapsed "MINIMAP >" bar.
const DOCK_GAP: float = 8.0  ## Gap between the minimap bottom edge and the build bar top.
const PAD: float = 6.0
const PAD_CELLS: int = 6  ## Empty lot cells shown each side of the built extent.
const MIN_CELLS_WIDE: int = 40
const MIN_FLOORS_HIGH: int = 4
const PATTERN_COUNT: int = 4
const PROBLEM_REFRESH_S: float = 0.5
const LOAD_FULL_PER_FLOOR: int = 60  ## People on one floor that count as full load for the overview tint (placeholder, tuning).
const LOAD_TINT_ALPHA: float = 0.55  ## Opacity of the load tint at full load.
const FEED_DOT_R: float = 2.5
const MAX_STRETCH_X: float = 8.0  ## Horizontal stretch cap for tall towers (see map_rect).

var view_rect: Rect2 = Rect2()
var problem_provider: Callable = Callable()
var drive_camera: bool = true
var collapsed: bool = true : set = set_collapsed

var _model: TowerModel
var _version: int = -1
var _bounds: Rect2 = Rect2(0, -float(MIN_FLOORS_HIGH * TowerGrid.FLOOR_H), float(MIN_CELLS_WIDE * TowerGrid.CELL_W), float(MIN_FLOORS_HIGH * TowerGrid.FLOOR_H))
var _blocks: Array[Dictionary] = []  ## {rect: Rect2 (world), color: Color, pattern: int}
var _slabs: Array[Rect2] = []  ## world rects, one per floor row of structure
var _tab_index: Dictionary = {}  ## tab id -> int
var _problems: Dictionary = {}
var _problem_timer: float = 0.0
var _sim: Simulation  ## optional: problem_feed dots and load tint (read only)
var _feed_dots: Array[Dictionary] = []  ## {floor: int, x: float (cells), sev: int}
var _floor_load: Dictionary = {}  ## floor -> people present
var _dragging: bool = false
var _last_bar_top: float = -1.0
var _chev: ChevronButton
var _font: Font


## Chevron button drawn with lines so it needs no glyph: points left/down when expanded, right when collapsed.
class ChevronButton extends Button:
	var collapsed: bool = false

	func _draw() -> void:
		var c := size * 0.5
		var pts := PackedVector2Array()
		if collapsed:
			pts = PackedVector2Array([c + Vector2(-4, -7), c + Vector2(4, 0), c + Vector2(-4, 7)])
		else:
			pts = PackedVector2Array([c + Vector2(-7, -4), c + Vector2(0, 4), c + Vector2(7, -4)])
		draw_polyline(pts, ThemeBuilder.CREAM, 2.5)


# ---------------------------------------------------------------------------------------------
# Pure helpers (static, unit tested)
# ---------------------------------------------------------------------------------------------

## World rect the minimap shows: built columns plus PAD_CELLS each side (at least MIN_CELLS_WIDE wide,
## clamped to the lot), from the lowest floor to one above the top floor (at least MIN_FLOORS_HIGH tall).
static func world_bounds(min_x: int, max_x: int, min_f: int, top_f: int) -> Rect2:
	var lo := min_x - PAD_CELLS
	var hi := max_x + 1 + PAD_CELLS
	var short := MIN_CELLS_WIDE - (hi - lo)
	if short > 0:
		lo -= short / 2
		hi += short - short / 2
	if hi - lo > TowerGrid.LOT_CELLS:
		lo = 0
		hi = TowerGrid.LOT_CELLS
	elif lo < 0:
		hi -= lo
		lo = 0
	elif hi > TowerGrid.LOT_CELLS:
		lo -= hi - TowerGrid.LOT_CELLS
		hi = TowerGrid.LOT_CELLS
	var top := maxi(top_f + 1, min_f + MIN_FLOORS_HIGH - 1)
	var y0 := -float((top + 1) * TowerGrid.FLOOR_H)
	var y1 := -float(min_f * TowerGrid.FLOOR_H)
	return Rect2(float(lo * TowerGrid.CELL_W), y0, float((hi - lo) * TowerGrid.CELL_W), y1 - y0)


## Largest uniform fit of `bounds` inside `body`, centred. This is the rect the world occupies on the map.
static func content_rect(bounds: Rect2, body: Rect2) -> Rect2:
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return body
	var s := minf(body.size.x / bounds.size.x, body.size.y / bounds.size.y)
	var sz := bounds.size * s
	return Rect2(body.position + (body.size - sz) * 0.5, sz)


## Like `content_rect`, but a tall tower (height-limited fit) is stretched horizontally, up to MAX_STRETCH_X
## times, so a 100-floor tower is not a 30 px strip. Dots and load bands then have room to read.
static func map_rect(bounds: Rect2, body: Rect2) -> Rect2:
	var c := content_rect(bounds, body)
	if c.size.x >= body.size.x - 0.5:
		return c
	var w := minf(body.size.x, c.size.x * MAX_STRETCH_X)
	return Rect2(Vector2(body.position.x + (body.size.x - w) * 0.5, c.position.y), Vector2(w, c.size.y))


## World point -> map point (not clamped).
static func world_to_map(p: Vector2, bounds: Rect2, content: Rect2) -> Vector2:
	return content.position + (p - bounds.position) / bounds.size * content.size


## Map point -> world point, clamped into `bounds` so a tap outside the tower still lands on its edge.
static func map_to_world(m: Vector2, bounds: Rect2, content: Rect2) -> Vector2:
	var u := ((m - content.position) / content.size).clamp(Vector2.ZERO, Vector2.ONE)
	return bounds.position + u * bounds.size


## A world rect on the map.
static func rect_to_map(r: Rect2, bounds: Rect2, content: Rect2) -> Rect2:
	var a := world_to_map(r.position, bounds, content)
	var b := world_to_map(r.end, bounds, content)
	return Rect2(a, b - a)


## Pattern index (0..PATTERN_COUNT-1) for a build tab index, so type is not conveyed by colour alone.
static func pattern_for(tab_index: int) -> int:
	return posmod(tab_index, PATTERN_COUNT)


## Control size: header plus body when expanded, header only when collapsed.
static func control_size(is_collapsed: bool) -> Vector2:
	return Vector2(COLLAPSED_W, HEADER_H) if is_collapsed else Vector2(BODY_SIZE.x, HEADER_H + BODY_SIZE.y)


## Problem-feed entries (ProblemFeed.ranked rows) -> map dots {floor, x (cells), sev (FloorRuler.SEV_*)}.
## Urgent (3) is critical, warning (2) is a warning, info (1) is dropped. Allocation is one dictionary per dot.
static func feed_dots(entries: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Variant in entries:
		var d := e as Dictionary
		var sv := int(d.get("severity", 0))
		if sv < ProblemFeed.WARNING:
			continue
		var src: Dictionary = d.get("source", {})
		out.append({"floor": int(src.get("floor", 0)), "x": float(src.get("x", 0.0)),
				"sev": FloorRuler.SEV_CRIT if sv >= ProblemFeed.URGENT else FloorRuler.SEV_WARN})
	return out


## Adds `count` people to every floor a placement spans: floor -> people. `items` are {floor, tall, count}.
static func load_by_floor(items: Array) -> Dictionary:
	var out: Dictionary = {}
	for it: Variant in items:
		var d := it as Dictionary
		var n := int(d.get("count", 0))
		if n <= 0:
			continue
		var tall := maxi(int(d.get("tall", 1)), 1)
		var share := ceili(float(n) / float(tall))
		for f in range(int(d.get("floor", 0)), int(d.get("floor", 0)) + tall):
			out[f] = int(out.get(f, 0)) + share
	return out


## Load 0..1 of a floor: people present over `full`.
static func load_level(count: int, full: int = LOAD_FULL_PER_FLOOR) -> float:
	return clampf(float(count) / float(maxi(full, 1)), 0.0, 1.0)


## Tint for the slab of a floor at `level` (0..1): amber, opacity rising with load; transparent when idle.
static func load_color(level: float) -> Color:
	return Color(ThemeBuilder.GOLD_HI, LOAD_TINT_ALPHA * clampf(level, 0.0, 1.0))


# ---------------------------------------------------------------------------------------------
# Node
# ---------------------------------------------------------------------------------------------

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	custom_minimum_size = control_size(collapsed)
	size = custom_minimum_size


func _ready() -> void:
	if ResourceLoader.exists(ThemeBuilder.UI_FONT_PATH):
		_font = load(ThemeBuilder.UI_FONT_PATH) as Font
	if _font == null:
		_font = ThemeDB.fallback_font
	_chev = ChevronButton.new()
	_chev.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_chev.custom_minimum_size = Vector2(HEADER_H, HEADER_H)
	_chev.size = Vector2(HEADER_H, HEADER_H)
	_chev.focus_mode = Control.FOCUS_ALL
	_chev.tooltip_text = tr("Collapse minimap")
	_chev.pressed.connect(func() -> void: collapsed = not collapsed)
	add_child(_chev)
	_apply_collapsed()
	var vp := get_viewport()
	if vp != null:
		set_view_rect(vp.get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, vp.get_visible_rect().size))


## Pure: top-left of the minimap bottom-right of a viewport of size `vp`.
static func layout_position(vp: Vector2, ctrl_size: Vector2, margin: float) -> Vector2:
	return vp - ctrl_size - Vector2(margin, margin)


## Pure: minimap rect docked above the build bar's right end. Its bottom edge sits `gap` above
## `bar_top` (the build bar's top y), so it grows upward and never overlaps the bar. Clamped to y >= 0.
static func dock_rect(vp: Vector2, ctrl_size: Vector2, bar_top: float, margin: float, gap: float = DOCK_GAP) -> Rect2:
	return Rect2(Vector2(vp.x - ctrl_size.x - margin, maxf(bar_top - gap - ctrl_size.y, 0.0)), ctrl_size)


## Docks the minimap above the build bar (top y `bar_top`); call on size_changed, bar resize and collapse.
func layout(vp: Vector2, bar_top: float = -1.0, margin: float = 8.0) -> void:
	if bar_top < 0.0:
		bar_top = vp.y
	_last_bar_top = bar_top
	position = dock_rect(vp, size, bar_top, margin).position


## Binds the tower model and an optional problem provider.
func bind(model: TowerModel, provider: Callable = Callable()) -> void:
	_model = model
	problem_provider = provider
	_version = -1
	_rebuild()
	_refresh_problems()


## Feed the camera's visible world rect (connect to Hud.camera_moved).
func set_view_rect(rect: Rect2) -> void:
	if rect.is_equal_approx(view_rect):
		return
	view_rect = rect
	queue_redraw()


func set_problems(problems: Dictionary) -> void:
	_problems = problems
	queue_redraw()


func set_collapsed(value: bool) -> void:
	if value == collapsed:
		return
	collapsed = value
	_apply_collapsed()
	if is_inside_tree():
		layout(get_viewport().get_visible_rect().size)
	collapse_toggled.emit(collapsed)


func _apply_collapsed() -> void:
	custom_minimum_size = control_size(collapsed)
	size = custom_minimum_size
	if _chev != null:
		_chev.collapsed = collapsed
		_chev.tooltip_text = tr("Expand minimap") if collapsed else tr("Collapse minimap")
		_chev.position = Vector2(size.x - HEADER_H, 0.0)
		_chev.queue_redraw()
	queue_redraw()


func _process(delta: float) -> void:
	if _model != null and _model.version != _version:
		_rebuild()
	_problem_timer += delta
	if _problem_timer >= PROBLEM_REFRESH_S:
		_problem_timer = 0.0
		_refresh_problems()


func _refresh_problems() -> void:
	if problem_provider.is_valid():
		set_problems(problem_provider.call() as Dictionary)
	_refresh_sim_overview()


## Binds a simulation for problem-feed dots and the load tint (read only). Safe to call with null.
func bind_sim(sim: Simulation) -> void:
	_sim = sim
	_refresh_sim_overview()


func _refresh_sim_overview() -> void:
	if _sim == null or collapsed:
		return
	_feed_dots = feed_dots(_sim.problem_feed.ranked(int(_sim.clock.time_minutes())))
	if _model != null:
		var items: Array = []
		for p in _model.placements_cached():
			items.append({"floor": p.cell.y, "tall": p.floors_tall, "count": _sim.present_count(p.uid)})
		_floor_load = load_by_floor(items)
	queue_redraw()


## Rebuilds the cached blocks, slabs and bounds from the model (only when its version changed).
func _rebuild() -> void:
	if _model == null:
		return
	_version = _model.version
	_blocks.clear()
	_slabs.clear()
	if _tab_index.is_empty() and _model.catalog != null:
		for i in _model.catalog.tabs.size():
			_tab_index[String(_model.catalog.tabs[i]["id"])] = i
	var min_x := TowerGrid.LOT_CELLS
	var max_x := 0
	var rows: Dictionary = {}  ## floor -> Vector2i(min x, max x)
	var cells := _model.structure_cells()
	for c: Vector2i in cells:
		min_x = mini(min_x, c.x)
		max_x = maxi(max_x, c.x)
		var r: Vector2i = rows.get(c.y, Vector2i(c.x, c.x))
		rows[c.y] = Vector2i(mini(r.x, c.x), maxi(r.y, c.x))
	for f: int in rows:
		var r: Vector2i = rows[f]
		_slabs.append(Rect2(TowerGrid.cell_to_world(Vector2i(r.x, f)), Vector2(float((r.y - r.x + 1) * TowerGrid.CELL_W), float(TowerGrid.FLOOR_H))))
	for p in _model.placements_cached():
		var def: FacilityDef = _model.catalog.get_def(p.def_id)
		min_x = mini(min_x, p.cell.x)
		max_x = maxi(max_x, p.cell.x + p.width - 1)
		var top_cell := Vector2i(p.cell.x, p.cell.y + p.floors_tall - 1)
		_blocks.append({
			"rect": Rect2(TowerGrid.cell_to_world(top_cell), Vector2(float(p.width * TowerGrid.CELL_W), float(p.floors_tall * TowerGrid.FLOOR_H))),
			"color": def.color if def != null else Color.GRAY,
			"pattern": pattern_for(int(_tab_index.get(def.tab if def != null else "", 0))),
		})
	if min_x > max_x:
		min_x = _model.catalog.start_lobby_x if _model.catalog != null else 0
		max_x = min_x
	_bounds = world_bounds(min_x, max_x, mini(_model.lowest_build_floor(), 0), _model.top_floor())
	queue_redraw()


func _body() -> Rect2:
	return Rect2(Vector2(PAD, HEADER_H), Vector2(size.x - PAD * 2.0, BODY_SIZE.y - PAD))


func _gui_input(event: InputEvent) -> void:
	if collapsed:
		var cb := event as InputEventMouseButton
		if cb != null and cb.pressed and cb.button_index == MOUSE_BUTTON_LEFT:
			collapsed = false  # the whole slim bar is the hit target
			accept_event()
		return
	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and not _body().has_point(mb.position):
				return
			_dragging = mb.pressed
			if mb.pressed:
				_pan_to(mb.position)
			accept_event()
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var step := 1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1
			if drive_camera and is_inside_tree():
				var cam := get_viewport().get_camera_2d() as CameraRig
				if cam != null:
					cam.zoom_step_at(step, get_viewport().get_visible_rect().size * 0.5)
			accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _dragging:
		_pan_to(mm.position)
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_dragging = false


## Requests the camera centre at the world point under map position `m`.
func _pan_to(m: Vector2) -> void:
	var content := map_rect(_bounds, _body())
	var world := map_to_world(m, _bounds, content)
	minimap_pan_requested.emit(world)
	if drive_camera and is_inside_tree():
		var cam := get_viewport().get_camera_2d() as CameraRig
		if cam != null:
			cam.center_on(world)


func _draw() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(ThemeBuilder.CHARCOAL, 0.95)
	panel.border_color = ThemeBuilder.BRASS
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(10)
	draw_style_box(panel, Rect2(Vector2.ZERO, size))
	draw_string(_font, Vector2(14.0, HEADER_H * 0.5 + 5.0), tr("MINIMAP").to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - HEADER_H - 20.0, 14, ThemeBuilder.TEXT)
	if collapsed:
		return
	var body := _body()
	draw_rect(body, ThemeBuilder.NAVY_DEEP)
	var content := map_rect(_bounds, body)
	draw_rect(content, Color(ThemeBuilder.SLATE, 0.35))
	# Ground line.
	var gy := world_to_map(Vector2(0.0, 0.0), _bounds, content).y
	draw_line(Vector2(content.position.x, gy), Vector2(content.end.x, gy), ThemeBuilder.BRASS_LO, 1.0)
	for s in _slabs:
		var r := rect_to_map(s, _bounds, content)
		draw_rect(Rect2(r.position, Vector2(r.size.x, maxf(r.size.y, 1.0))), Color(ThemeBuilder.CREAM, 0.18))
	# Load tint: one amber band per loaded floor over the slabs (brightness, not hue, carries the load).
	for key in _floor_load:
		var lv := load_level(int(_floor_load[key]))
		if lv <= 0.0:
			continue
		var top_y := world_to_map(Vector2(0.0, -float((int(key) + 1) * TowerGrid.FLOOR_H)), _bounds, content).y
		var bot_y := world_to_map(Vector2(0.0, -float(int(key) * TowerGrid.FLOOR_H)), _bounds, content).y
		draw_rect(Rect2(content.position.x, top_y, content.size.x, maxf(bot_y - top_y, 1.0)), load_color(lv))
	for b in _blocks:
		var r := rect_to_map(b["rect"] as Rect2, _bounds, content)
		r.size = r.size.max(Vector2(1.0, 1.0))
		draw_rect(r, b["color"] as Color)
		_draw_pattern(r, int(b["pattern"]))
	# Problem pips on the right edge of the body.
	for key in _problems:
		var f := int(key)
		var y := world_to_map(Vector2(0.0, -(float(f) + 0.5) * float(TowerGrid.FLOOR_H)), _bounds, content).y
		if y >= body.position.y and y <= body.end.y:
			FloorRuler.draw_pip(self, Vector2(body.end.x - 7.0, y), int(_problems[key]), 4.0)
	# Problem dots from the feed at the problem's own position (ring for warning, filled for critical).
	for d in _feed_dots:
		var dp := world_to_map(Vector2(float(d["x"]) * float(TowerGrid.CELL_W), -(float(d["floor"]) + 0.5) * float(TowerGrid.FLOOR_H)), _bounds, content)
		if not body.has_point(dp):
			continue
		if int(d["sev"]) == FloorRuler.SEV_CRIT:
			draw_circle(dp, FEED_DOT_R + 1.0, Color("#D9534F"))
			draw_arc(dp, FEED_DOT_R + 1.0, 0.0, TAU, 12, ThemeBuilder.CREAM, 1.0)
		else:
			draw_arc(dp, FEED_DOT_R, 0.0, TAU, 12, ThemeBuilder.GOLD_HI, 1.5)
	# Camera frame: dark under-stroke plus cream stroke so it reads on any block colour.
	if view_rect.size.x > 0.0:
		var vr := rect_to_map(view_rect, _bounds, content).intersection(body)
		if vr.size.x > 0.0 and vr.size.y > 0.0:
			draw_rect(vr, Color(ThemeBuilder.CREAM, 0.08))
			draw_rect(vr, ThemeBuilder.INK, false, 3.0)
			draw_rect(vr, ThemeBuilder.CREAM, false, 1.5)


func _draw_pattern(r: Rect2, pattern: int) -> void:
	if r.size.x < 5.0 or r.size.y < 4.0:
		return
	var ink := Color(0, 0, 0, 0.35)
	match pattern:
		0:  # diagonal stripes
			var x := r.position.x
			while x < r.end.x:
				var a := Vector2(x, r.end.y)
				var b := Vector2(minf(x + r.size.y, r.end.x), r.position.y + maxf(0.0, r.size.y - (r.end.x - x)))
				draw_line(a, b, ink, 1.0)
				x += 4.0
		1:  # dots
			var y := r.position.y + 2.0
			while y < r.end.y - 1.0:
				var x := r.position.x + 2.0
				while x < r.end.x - 1.0:
					draw_rect(Rect2(x, y, 1.0, 1.0), ink)
					x += 4.0
				y += 4.0
		2:  # cross-hatch
			var x := r.position.x + 2.0
			while x < r.end.x:
				draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), ink, 1.0)
				x += 4.0
			var y := r.position.y + 2.0
			while y < r.end.y:
				draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), ink, 1.0)
				y += 4.0
		_:
			pass  # plain
