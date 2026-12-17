class_name FloorRuler
extends Control
## Vertical floor navigator on the right edge of the viewport (design/ui/ux-spec.md section 3.5).
##
## Shows floor labels every N floors (G, 1.., B1..), the span of floors the camera currently shows,
## and problem pips whose SHAPE carries the meaning (triangle = warning, square = critical), never
## colour alone. Tap, click or drag on the ruler to jump; mouse wheel steps one floor; with focus,
## Up/Down step one floor, PageUp/PageDown one screen, Home goes to the lobby, End to the top floor.
##
## Camera: the ruler never owns the camera. A jump always emits `floor_jump_requested`. As a
## convenience (`drive_camera`, default true) it also calls the existing public
## `CameraRig.center_on()` on the viewport's current Camera2D when that is a CameraRig, so it works
## with no wiring in main.gd. If the touch/camera thread wants to own the move (clamping,
## animation, motion preference), set `drive_camera = false` and connect the signal.
##
## Problem marks: `problem_provider` is a Callable returning Dictionary floor (int) -> severity
## (int, SEV_WARN or SEV_CRIT). Hud supplies `collect_problems(model, sim)` which reads
## FacilityState.grade read-only; no sim code is touched.

## A jump to `floor` was requested (floor index as in TowerModel: 0 = ground, negative = basement).
signal floor_jump_requested(floor: int)

const SEV_NONE: int = 0
const SEV_WARN: int = 1
const SEV_CRIT: int = 2

const WIDTH: float = 56.0  ## Column width in px; above the 48 px hit-target minimum.
const MIN_HIT: float = 48.0
const MIN_LABEL_PX: float = 26.0  ## Minimum vertical room per labelled tick.
const TICK_STEPS: Array[int] = [1, 2, 5, 10, 20, 25, 50]
const MIN_VISIBLE_FLOORS: int = 4  ## Ruler always spans at least floors 0..3.
const PROBLEM_REFRESH_S: float = 0.5
const OVERVIEW_FLOORS: int = 40  ## At more floors than this the ruler labels in tens (M7 B3).
const OVERVIEW_STEP: int = 10
const BAND_ALPHA: float = 0.32  ## Current-view band opacity: translucent so ticks stay visible.

var min_floor: int = 0
var max_floor: int = MIN_VISIBLE_FLOORS - 1
var view_rect: Rect2 = Rect2()  ## World rect the camera shows (Hud.camera_moved).
var problem_provider: Callable = Callable()
var drive_camera: bool = true

var _model: TowerModel
var _version: int = -1
var _problems: Dictionary = {}
var _problem_timer: float = 0.0
var _hover_floor: int = -9999
var _dragging: bool = false
var _last_jump: int = -9999
var _font: Font


# ---------------------------------------------------------------------------------------------
# Pure helpers (static, unit tested)
# ---------------------------------------------------------------------------------------------

## Height of one floor slot when `floor_count` floors share `height` px.
static func slot_height(floor_count: int, height: float) -> float:
	return height / float(maxi(floor_count, 1))


## Y (px, ruler-local) of the centre of floor `f`; the top floor sits at `top`, the lowest at the bottom.
static func floor_to_y(f: int, min_f: int, max_f: int, top: float, height: float) -> float:
	var slot := slot_height(max_f - min_f + 1, height)
	return top + (float(max_f - clampi(f, min_f, max_f)) + 0.5) * slot


## Floor under ruler-local `y`, clamped to min_f..max_f. Inverse of floor_to_y.
static func y_to_floor(y: float, min_f: int, max_f: int, top: float, height: float) -> int:
	var slot := slot_height(max_f - min_f + 1, height)
	return clampi(max_f - floori((y - top) / slot), min_f, max_f)


## Smallest label spacing (in floors) from TICK_STEPS that leaves `min_px` per labelled tick.
static func tick_step(floor_count: int, height: float, min_px: float = MIN_LABEL_PX) -> int:
	var slot := slot_height(floor_count, height)
	for s in TICK_STEPS:
		if float(s) * slot >= min_px:
			return s
	return TICK_STEPS[TICK_STEPS.size() - 1]


## Label spacing with the 100-floor overview rule: `tick_step`, but never finer than every 10th floor once
## more than OVERVIEW_FLOORS floors share the ruler. Example: 110 floors in 440 px gives 10; 30 floors gives tick_step.
static func overview_step(floor_count: int, height: float, min_px: float = MIN_LABEL_PX) -> int:
	var s := tick_step(floor_count, height, min_px)
	if floor_count > OVERVIEW_FLOORS:
		return maxi(s, OVERVIEW_STEP)
	return s


## Floors that get a label: ground (0), every `step`-th floor, and the top floor. Multiples closer
## than a full step to an end are dropped so the end labels never collide.
static func tick_floors(min_f: int, max_f: int, step: int) -> Array[int]:
	var out: Array[int] = []
	var s := maxi(step, 1)
	var guard := s  # A full step: end labels never sit closer than one label slot to a neighbour.
	var f := min_f
	if f % s != 0:
		f += s - posmod(f, s)
	if min_f <= 0 and max_f >= 0:
		out.append(0)
	while f <= max_f:
		var near_end := (f - min_f < guard and f != min_f) or (max_f - f < guard and f != max_f)
		if f != 0 and not near_end and f != min_f and f != max_f:
			out.append(f)
		f += s
	if min_f != 0 and not out.has(min_f) and min_f < 0:
		out.append(min_f)
	if max_f != 0 and not out.has(max_f):
		out.append(max_f)
	out.sort()
	return out


## Inclusive floor range (low, high) a world-space rect shows. Rect2() gives (0, 0).
static func visible_floor_range(rect: Rect2) -> Vector2i:
	if rect.size.y <= 0.0:
		return Vector2i.ZERO
	var low := TowerGrid.world_to_cell(Vector2(0.0, rect.end.y - 1.0)).y
	var high := TowerGrid.world_to_cell(Vector2(0.0, rect.position.y)).y
	return Vector2i(mini(low, high), maxi(low, high))


## Floor at the vertical centre of a world rect.
static func centre_floor(rect: Rect2) -> int:
	return TowerGrid.world_to_cell(Vector2(0.0, rect.get_center().y)).y


## Camera centre for a jump to `f`, keeping the current x.
static func jump_target(f: int, cam_x: float) -> Vector2:
	return Vector2(cam_x, -(float(f) + 0.5) * float(TowerGrid.FLOOR_H))


## `f` moved by `delta` floors, clamped to the range.
static func step_floor(f: int, delta: int, min_f: int, max_f: int) -> int:
	return clampi(f + delta, min_f, max_f)


## Strongest severity (SEV_*) of a facility grade; AMBER warns, RED is critical.
static func severity_of_grade(grade: int) -> int:
	if grade == FacilityState.Grade.RED:
		return SEV_CRIT
	if grade == FacilityState.Grade.AMBER:
		return SEV_WARN
	return SEV_NONE


## Floor -> worst severity over every placement whose FacilityState grade is amber or red.
## Read-only; returns {} without a model or simulation.
static func collect_problems(model: TowerModel, sim: Simulation) -> Dictionary:
	var out: Dictionary = {}
	if model == null or sim == null:
		return out
	for p in model.placements_cached():
		var st := sim.facility_state(p.uid)
		if st == null:
			continue
		var sev := severity_of_grade(int(st.grade))
		if sev == SEV_NONE:
			continue
		for f in range(p.cell.y, p.cell.y + p.floors_tall):
			out[f] = maxi(int(out.get(f, SEV_NONE)), sev)
	return out


## Accessible text for a floor: "Floor 3, 1 critical" etc. (screen reader and tooltip).
static func floor_description(f: int, severity: int) -> String:
	var base := TranslationServer.translate("Go to floor %s") % TowerGrid.floor_label(f)
	if severity == SEV_CRIT:
		return base + ", " + TranslationServer.translate("critical problem")
	if severity == SEV_WARN:
		return base + ", " + TranslationServer.translate("warning")
	return base


# ---------------------------------------------------------------------------------------------
# Node
# ---------------------------------------------------------------------------------------------

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(WIDTH, MIN_HIT * 4.0)


func _ready() -> void:
	if ResourceLoader.exists(ThemeBuilder.UI_FONT_PATH):
		_font = load(ThemeBuilder.UI_FONT_PATH) as Font
	if _font == null:
		_font = ThemeDB.fallback_font
	_refresh_view_from_viewport()


## Pure: ruler rect for a viewport size, leaving `top` px for the top bar and `bottom` px for the build
## bar or minimap, `margin` from the right edge.
static func layout_rect(vp: Vector2, top: float, bottom: float, margin: float) -> Rect2:
	return Rect2(Vector2(vp.x - WIDTH - margin, top), Vector2(WIDTH, maxf(vp.y - top - bottom, MIN_HIT * 4.0)))


## Positions the ruler on the right edge for viewport size `vp` (call on size_changed).
func layout(vp: Vector2, top: float, bottom: float, margin: float = 8.0) -> void:
	var r := layout_rect(vp, top, bottom, margin)
	position = r.position
	size = r.size


## Binds the tower model (range) and an optional problem provider.
func bind(model: TowerModel, provider: Callable = Callable()) -> void:
	_model = model
	problem_provider = provider
	_version = -1
	_refresh_range()
	_refresh_problems()


## Feed the camera's visible world rect (connect to Hud.camera_moved).
func set_view_rect(rect: Rect2) -> void:
	if rect.is_equal_approx(view_rect):
		return
	view_rect = rect
	queue_redraw()


## Sets the floor range directly (tests, or models without a TowerModel).
func set_range(min_f: int, max_f: int) -> void:
	min_floor = mini(min_f, 0)
	max_floor = maxi(max_f, min_floor + MIN_VISIBLE_FLOORS - 1)
	queue_redraw()


func set_problems(problems: Dictionary) -> void:
	_problems = problems
	queue_redraw()


func _process(delta: float) -> void:
	if _model != null and _model.version != _version:
		_refresh_range()
	_problem_timer += delta
	if _problem_timer >= PROBLEM_REFRESH_S:
		_problem_timer = 0.0
		_refresh_problems()


func _refresh_range() -> void:
	if _model == null:
		return
	_version = _model.version
	set_range(mini(_model.lowest_build_floor(), 0), _model.top_floor() + 1)


func _refresh_problems() -> void:
	if problem_provider.is_valid():
		set_problems(problem_provider.call() as Dictionary)


func _refresh_view_from_viewport() -> void:
	var vp := get_viewport()
	if vp != null:
		set_view_rect(vp.get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, vp.get_visible_rect().size))


## Requests a jump to `f` (clamped). Emits the signal, and moves the camera when drive_camera is on.
func jump_to_floor(f: int) -> void:
	var target := clampi(f, min_floor, max_floor)
	_last_jump = target
	floor_jump_requested.emit(target)
	if drive_camera and is_inside_tree():
		var cam := get_viewport().get_camera_2d() as CameraRig
		if cam != null:
			cam.center_on(jump_target(target, cam.position.x))


func _track() -> Rect2:
	return Rect2(Vector2(0.0, 6.0), Vector2(size.x, maxf(size.y - 12.0, 1.0)))


func _floor_at(local_y: float) -> int:
	var t := _track()
	return y_to_floor(local_y, min_floor, max_floor, t.position.y, t.size.y)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				grab_focus()
				jump_to_floor(_floor_at(mb.position.y))
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			jump_to_floor(step_floor(centre_floor(view_rect), 1, min_floor, max_floor))
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			jump_to_floor(step_floor(centre_floor(view_rect), -1, min_floor, max_floor))
			accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		var f := _floor_at(mm.position.y)
		if f != _hover_floor:
			_hover_floor = f
			tooltip_text = floor_description(f, int(_problems.get(f, SEV_NONE)))
			queue_redraw()
		if _dragging and f != _last_jump:
			jump_to_floor(f)
		accept_event()
		return
	var k := event as InputEventKey
	if k != null and k.pressed:
		var cur := centre_floor(view_rect)
		var page := maxi(1, visible_floor_range(view_rect).y - visible_floor_range(view_rect).x)
		var handled := true
		match k.keycode:
			KEY_UP: jump_to_floor(step_floor(cur, 1, min_floor, max_floor))
			KEY_DOWN: jump_to_floor(step_floor(cur, -1, min_floor, max_floor))
			KEY_PAGEUP: jump_to_floor(step_floor(cur, page, min_floor, max_floor))
			KEY_PAGEDOWN: jump_to_floor(step_floor(cur, -page, min_floor, max_floor))
			KEY_HOME: jump_to_floor(0)
			KEY_END: jump_to_floor(max_floor)
			_: handled = false
		if handled:
			accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_floor = -9999
		_dragging = false
		queue_redraw()
	elif what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()


func _draw() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(ThemeBuilder.CHARCOAL, 0.94)
	panel.border_color = ThemeBuilder.BRASS_LO
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(10)
	draw_style_box(panel, Rect2(Vector2.ZERO, size))
	if has_focus():
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = ThemeBuilder.GOLD_HI
		ring.set_border_width_all(3)
		ring.set_corner_radius_all(10)
		draw_style_box(ring, Rect2(Vector2.ZERO, size))
	var t := _track()
	var count := max_floor - min_floor + 1
	var slot := slot_height(count, t.size.y)
	# Current-view span: filled band plus brackets, readable without colour.
	var vr := visible_floor_range(view_rect)
	var band_rect := Rect2()
	if view_rect.size.y > 0.0:
		var y_hi := floor_to_y(vr.y, min_floor, max_floor, t.position.y, t.size.y) - slot * 0.5
		var y_lo := floor_to_y(vr.x, min_floor, max_floor, t.position.y, t.size.y) + slot * 0.5
		y_hi = clampf(y_hi, t.position.y, t.end.y)
		y_lo = clampf(y_lo, t.position.y, t.end.y)
		var band := Rect2(3.0, y_hi, size.x - 6.0, maxf(y_lo - y_hi, 4.0))
		draw_rect(band, Color(ThemeBuilder.BRASS, BAND_ALPHA))
		draw_rect(band, ThemeBuilder.CREAM, false, 2.0)
		band_rect = band
	# Ticks and labels: cream on the translucent band, with a dark offset shadow so they stay readable.
	var step := overview_step(count, t.size.y)
	for f in tick_floors(min_floor, max_floor, step):
		var y := floor_to_y(f, min_floor, max_floor, t.position.y, t.size.y)
		var on_band := band_rect.has_point(Vector2(8.0, y))
		draw_line(Vector2(size.x - 20.0, y), Vector2(size.x - 15.0, y), ThemeBuilder.CREAM if on_band else ThemeBuilder.BRASS, 1.5)
		var label := TowerGrid.floor_label(f)
		if on_band:
			draw_string(_font, Vector2(6.0, y + 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 22.0, 14, Color(ThemeBuilder.INK, 0.85))
		draw_string(_font, Vector2(5.0, y + 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 22.0, 14, ThemeBuilder.CREAM)
	# Problem pips: triangle = warning, square with a bar = critical.
	for key in _problems:
		var pf := int(key)
		if pf < min_floor or pf > max_floor:
			continue
		var py := floor_to_y(pf, min_floor, max_floor, t.position.y, t.size.y)
		draw_pip(self, Vector2(size.x - 9.0, py), int(_problems[key]), 5.0)
	# Hover marker.
	if _hover_floor != -9999:
		var hy := floor_to_y(_hover_floor, min_floor, max_floor, t.position.y, t.size.y)
		draw_line(Vector2(2.0, hy), Vector2(size.x - 2.0, hy), ThemeBuilder.CREAM, 1.0)


## Draws a problem pip centred at `c` on `ci`: SEV_WARN triangle, SEV_CRIT square with an exclamation bar.
static func draw_pip(ci: CanvasItem, c: Vector2, severity: int, r: float) -> void:
	if severity == SEV_CRIT:
		var sq := Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
		ci.draw_rect(sq, Color("#D9534F"))
		ci.draw_rect(sq, ThemeBuilder.CREAM, false, 1.0)
		ci.draw_line(c + Vector2(0, -r * 0.5), c + Vector2(0, r * 0.15), ThemeBuilder.CREAM, 1.5)
		ci.draw_rect(Rect2(c + Vector2(-0.75, r * 0.45), Vector2(1.5, 1.5)), ThemeBuilder.CREAM)
	elif severity == SEV_WARN:
		var tri := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)])
		ci.draw_colored_polygon(tri, ThemeBuilder.GOLD_HI)
		tri.append(tri[0])
		ci.draw_polyline(tri, ThemeBuilder.INK, 1.0)
