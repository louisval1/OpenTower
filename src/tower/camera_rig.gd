class_name CameraRig
extends Camera2D
## Pannable, pixel-snapped zoom camera for the tower side view.
##
## Implements: design/GDD.md section 2 (pan by drag, WASD, edge scroll; 4 zoom steps) and
## section 11 (left/right/top edge scroll only, so the bottom build bar is never fought).
## Input actions are registered in code if the project does not define them, so they can
## be rebound in the Input Map later.

## Emitted whenever position or zoom changes (the view redraws on it).
signal moved

const TOUCH_CONFIG_PATH := "res://assets/data/touch_input.json"

## Ease rate (1/s) of a smooth pan_to_world / jump_to_floor; the remaining distance decays as exp(-rate * t).
const SMOOTH_PAN_RATE: float = 14.0
## A smooth pan snaps to its target once closer than this many world px.
const SMOOTH_PAN_SNAP: float = 1.0

## Allowed zoom factors. At 64 px/m, 0.5 shows what 1.0 showed at 32 px/m, so the old indices keep their framing.
const ZOOM_STEPS: Array[float] = [0.25, 0.5, 1.0, 2.0]
const DEFAULT_ZOOM_INDEX: int = 1

## Keyboard / edge pan speed in screen pixels per second.
@export var pan_speed: float = 900.0
## Pixels from the left/right/top window edge that trigger edge scrolling.
@export var edge_margin: float = 6.0
## Extra world pixels the camera centre may travel beyond the lot.
@export var clamp_margin: float = 640.0 * TowerGrid.LEGACY_SCALE
@export var edge_scroll_enabled: bool = true

## Screen px covered by HUD (left, top, right, bottom): tray, floor ruler, minimap. Centring commands put their target in
## the middle of the uncovered area (People audit fix 7), so lobby arrivals are not under the tray.
var view_insets := Vector4.ZERO

var _zoom_index: int = DEFAULT_ZOOM_INDEX
var _mid_dragging: bool = false
var _pan_target: Vector2 = Vector2.ZERO
var _panning: bool = false

## Touch vs Mouse detection (design/ui/touch-controls-spec.md section 1).
var input_mode: InputModeService = InputModeService.new()
## Gesture classifier fed from raw touch events; BuildController and this rig subscribe to it.
var touch_router: TouchGestureRouter = TouchGestureRouter.load_from_file(TOUCH_CONFIG_PATH)


func _ready() -> void:
	_register_actions()
	input_mode.set_initial_touch(InputModeService.platform_prefers_touch())
	touch_router.pan.connect(func(d: Vector2) -> void: pan_by_screen(-d))
	touch_router.pinch_step.connect(zoom_step_at)
	_apply_zoom()


## World-space rectangle currently visible.
func get_visible_world_rect() -> Rect2:
	var size := get_viewport_rect().size / zoom.x
	return Rect2(position - size * 0.5, size)


## Moves the camera by a screen-space delta (positive moves the view right/down).
func pan_by_screen(delta: Vector2) -> void:
	_panning = false
	_set_center(position + delta / zoom.x)


## World-space offset between the screen centre and the centre of the area `insets` leave free.
static func inset_shift(insets: Vector4, zoom_factor: float) -> Vector2:
	return Vector2(insets.x - insets.z, insets.y - insets.w) * 0.5 / maxf(zoom_factor, 0.0001)


## Sets the HUD insets; keeps the world point at the centre of the free area where it was.
func set_view_insets(v: Vector4) -> void:
	if v.is_equal_approx(view_insets):
		return
	var old := inset_shift(view_insets, zoom.x)
	view_insets = v
	_set_center(position + old - inset_shift(v, zoom.x))


## Centres the camera on a world point (centre of the area the HUD insets leave free).
func center_on(p: Vector2) -> void:
	_panning = false
	_set_center(p - inset_shift(view_insets, zoom.x))


## Centres on the middle of a grid cell (problem feed Jump, Events log Jump).
func focus_cell(cell: Vector2i) -> void:
	center_on(TowerGrid.cell_to_world(cell) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5)

## Centres the camera on a world point; eased unless `smooth` is false (reduced motion, tests).
## Any manual pan or center_on cancels a running ease.
func pan_to_world(p: Vector2, smooth: bool = true) -> void:
	if not smooth:
		center_on(p)
		return
	_pan_target = p - inset_shift(view_insets, zoom.x)
	_panning = true


## Centres the camera vertically on floor `f`, keeping the current x (FloorRuler's jump).
func jump_to_floor(f: int, smooth: bool = true) -> void:
	pan_to_world(jump_target(f, (_pan_target.x if _panning else position.x) + inset_shift(view_insets, zoom.x).x), smooth)


## Camera centre for a jump to floor `f`, keeping x.
static func jump_target(f: int, cam_x: float) -> Vector2:
	return Vector2(cam_x, -(float(f) + 0.5) * float(TowerGrid.FLOOR_H))


## One ease step from `current` towards `target` over `dt` seconds; returns `target` once within SMOOTH_PAN_SNAP.
static func ease_step(current: Vector2, target: Vector2, dt: float, rate: float = SMOOTH_PAN_RATE) -> Vector2:
	if current.distance_to(target) <= SMOOTH_PAN_SNAP:
		return target
	return current.lerp(target, 1.0 - exp(-rate * maxf(dt, 0.0)))


## Sets zoom by index into ZOOM_STEPS (clamped).
func set_zoom_index(i: int) -> void:
	_zoom_index = clampi(i, 0, ZOOM_STEPS.size() - 1)
	_apply_zoom()
	_set_center(position)


## Picks the largest zoom step that fits `rect` in the viewport and centres on it.
func frame_rect(rect: Rect2) -> void:
	var vp := get_viewport_rect().size - Vector2(view_insets.x + view_insets.z, view_insets.y + view_insets.w)
	_zoom_index = 0
	for i in ZOOM_STEPS.size():
		if rect.size.x * ZOOM_STEPS[i] <= vp.x and rect.size.y * ZOOM_STEPS[i] <= vp.y:
			_zoom_index = i
	_apply_zoom()
	_set_center(rect.get_center() - inset_shift(view_insets, zoom.x))


## Zooms one ZOOM_STEPS step in (+1) or out (-1) keeping the world point under `screen_pos` fixed.
func zoom_step_at(step: int, screen_pos: Vector2) -> void:
	_zoom_at(step, screen_pos)


## Feeds the HUD blocker hit test used on touch-down (Callable(Vector2) -> bool).
func set_touch_ui_blocker(blocker: Callable) -> void:
	touch_router.ui_blocker = blocker


## Raw events are read in _input so touch releases are never lost behind the HUD.
func _input(event: InputEvent) -> void:
	input_mode.notify_event(event)
	touch_router.handle_event(event, touch_router.clock(Time.get_ticks_msec()))


func _process(delta: float) -> void:
	touch_router.update(touch_router.clock(Time.get_ticks_msec()))
	if _panning:
		_set_center(ease_step(position, _pan_target, delta))
		if position.distance_to(_pan_target) <= SMOOTH_PAN_SNAP or position == _clamped(_pan_target):
			_set_center(_pan_target)  # land exactly on the target
			_panning = false
	var dir := Input.get_vector(&"cam_left", &"cam_right", &"cam_up", &"cam_down")
	dir += _edge_direction()
	if dir != Vector2.ZERO:
		pan_by_screen(dir * pan_speed * delta)


func _unhandled_input(event: InputEvent) -> void:
	if InputModeService.is_emulated_mouse(event):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_MIDDLE:
				_mid_dragging = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_zoom_at(1, mb.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_zoom_at(-1, mb.position)
	elif event is InputEventMouseMotion and _mid_dragging:
		pan_by_screen(-(event as InputEventMouseMotion).relative)


func _edge_direction() -> Vector2:
	if not edge_scroll_enabled or input_mode.is_touch() or not get_window().has_focus():
		return Vector2.ZERO
	var vp := get_viewport()
	var size := vp.get_visible_rect().size
	var m := vp.get_mouse_position()
	if m.x < 0.0 or m.y < 0.0 or m.x > size.x or m.y > size.y:
		return Vector2.ZERO
	var d := Vector2.ZERO
	if m.x <= edge_margin:
		d.x = -1.0
	elif m.x >= size.x - edge_margin:
		d.x = 1.0
	if m.y <= edge_margin:
		d.y = -1.0  # top only; never the bottom edge
	return d


func _zoom_at(step: int, screen_pos: Vector2) -> void:
	var ni := clampi(_zoom_index + step, 0, ZOOM_STEPS.size() - 1)
	if ni == _zoom_index:
		return
	var half := get_viewport_rect().size * 0.5
	var world := position + (screen_pos - half) / zoom.x
	_zoom_index = ni
	_apply_zoom()
	_set_center(world - (screen_pos - half) / zoom.x)


func _apply_zoom() -> void:
	var z := ZOOM_STEPS[_zoom_index]
	zoom = Vector2(z, z)


func _clamped(p: Vector2) -> Vector2:
	var lo := Vector2(-clamp_margin, float(-(TowerGrid.MAX_FLOOR + 1) * TowerGrid.FLOOR_H) - clamp_margin)
	var hi := Vector2(
		float(TowerGrid.LOT_CELLS * TowerGrid.CELL_W) + clamp_margin,
		float(-TowerGrid.MIN_FLOOR * TowerGrid.FLOOR_H) + clamp_margin
	)
	return p.clamp(lo, hi)


func _set_center(p: Vector2) -> void:
	position = _clamped(p)
	moved.emit()


func _register_actions() -> void:
	InputActions.ensure_registered()  # cam_* actions and their keys: assets/data/input_actions.json
