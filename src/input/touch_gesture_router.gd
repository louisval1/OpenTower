class_name TouchGestureRouter
extends RefCounted
## Pure touch gesture classifier: tap, long-press, one-finger drag, two-finger pan, pinch.
##
## Implements: design/ui/touch-controls-spec.md section 2 (gesture grammar) and section 8 task 2.
## No engine singletons: time is injected (`t_ms` on every call), thresholds come from
## assets/data/touch_input.json. One-finger drags either pan (Mode PAN) or become a
## paint/drag gesture (Mode DRAG); the owner picks the mode from the active tool.
## A second finger landing during a DRAG-mode drag cancels it (`paint_cancelled`).

enum OneFingerMode { PAN, DRAG }
enum _State { IDLE, PENDING, DRAGGING, LONG_PRESSED, MULTI, SPENT }

## Short touch inside slop and tap time.
signal tap(pos: Vector2)
## Held in place past the long-press time.
signal long_pressed(pos: Vector2)
## One-finger DRAG-mode drag passed slop; `start` is where the finger landed.
signal drag_started(start: Vector2)
signal drag_moved(pos: Vector2)
signal drag_ended(pos: Vector2)
## A DRAG-mode drag was aborted by a second finger; nothing must be built.
signal paint_cancelled
## Screen-space finger movement the view should follow (one-finger PAN mode or two-finger centroid).
signal pan(delta: Vector2)
## Pinch crossed a threshold: +1 zoom in, -1 zoom out, around `centroid`.
signal pinch_step(step: int, centroid: Vector2)

var slop_px: float = 10.0
var tap_max_ms: int = 350
## Largest real gap one clock() call may add. A slow frame (software GL, hi-dpi web canvas) delays the
## touch-up event by the whole frame, which would turn a quick tap into a 'long' one.
var max_gap_ms: int = 100
var _clock_ms: int = 0
var _clock_last_real: int = -1
var long_press_ms: int = 450
var long_press_ring_show_ms: int = 150
var zoom_in_ratio: float = 1.30
var zoom_out_ratio: float = 0.77
## What a single moving finger does (set from the active tool / Hand toggle).
var one_finger_mode: int = OneFingerMode.PAN
## Optional Callable(pos: Vector2) -> bool; true when a touch-down lands on HUD (ignored for the world).
var ui_blocker: Callable = Callable()

var _state: int = _State.IDLE
var _fingers: Dictionary = {}  # index -> Vector2 current position
var _order: Array[int] = []  # tracked finger indices (max 2), landing order
var _ignored: Dictionary = {}  # indices that landed on UI or as a 3rd finger
var _start_pos: Vector2
var _start_t: int = 0
var _last_pos: Vector2
var _last_centroid: Vector2
var _last_dist: float = 1.0
var _pinch_acc: float = 1.0


## Builds a router with thresholds from a JSON file; missing keys keep defaults.
static func load_from_file(path: String) -> TouchGestureRouter:
	var r := TouchGestureRouter.new()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return r
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data is Dictionary:
		r.configure(data as Dictionary)
	return r


## Applies thresholds from a dictionary (same keys as touch_input.json).
func configure(d: Dictionary) -> void:
	slop_px = float(d.get("slop_px", slop_px))
	tap_max_ms = int(d.get("tap_max_ms", tap_max_ms))
	max_gap_ms = int(d.get("max_gap_ms", max_gap_ms))
	long_press_ms = int(d.get("long_press_ms", long_press_ms))
	long_press_ring_show_ms = int(d.get("long_press_ring_show_ms", long_press_ring_show_ms))
	zoom_in_ratio = float(d.get("pinch_zoom_in_ratio", zoom_in_ratio))
	zoom_out_ratio = float(d.get("pinch_zoom_out_ratio", zoom_out_ratio))


## True while a finger is down and not yet classified.
func is_pending() -> bool:
	return _state == _State.PENDING


## Long-press ring progress 0..1 (0 until the ring shows), for the UI.
func long_press_progress(t_ms: int) -> float:
	if _state != _State.PENDING:
		return 0.0
	var e := t_ms - _start_t
	if e < long_press_ring_show_ms:
		return 0.0
	return clampf(float(e) / float(maxi(long_press_ms, 1)), 0.0, 1.0)


## Routes a raw ScreenTouch/ScreenDrag; returns true when it was a touch event.
func handle_event(event: InputEvent, t_ms: int) -> bool:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			touch_down(st.index, st.position, t_ms)
		else:
			touch_up(st.index, st.position, t_ms)
		return true
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		touch_move(sd.index, sd.position, t_ms)
		return true
	return false


## Stall-tolerant gesture clock: feed it Time.get_ticks_msec(); gaps over max_gap_ms are clamped.
func clock(real_ms: int) -> int:
	if _clock_last_real >= 0:
		_clock_ms += clampi(real_ms - _clock_last_real, 0, max_gap_ms)
	_clock_last_real = real_ms
	return _clock_ms


## Finger landed.
func touch_down(index: int, pos: Vector2, t_ms: int) -> void:
	if _fingers.is_empty() and ui_blocker.is_valid() and bool(ui_blocker.call(pos)):
		_ignored[index] = true
		return
	if _order.size() >= 2:
		_ignored[index] = true
		return
	if _state == _State.SPENT or _state == _State.LONG_PRESSED:
		_ignored[index] = true
		return
	_fingers[index] = pos
	_order.append(index)
	if _order.size() == 1:
		_state = _State.PENDING
		_start_pos = pos
		_last_pos = pos
		_start_t = t_ms
		return
	if _state == _State.DRAGGING and one_finger_mode == OneFingerMode.DRAG:
		paint_cancelled.emit()
	_state = _State.MULTI
	_last_centroid = _centroid()
	_last_dist = maxf(_distance(), 0.001)
	_pinch_acc = 1.0


## Finger moved.
func touch_move(index: int, pos: Vector2, t_ms: int) -> void:
	if not _fingers.has(index):
		return
	_fingers[index] = pos
	match _state:
		_State.PENDING:
			update(t_ms)
			if _state == _State.PENDING and pos.distance_to(_start_pos) > slop_px:
				_state = _State.DRAGGING
				if one_finger_mode == OneFingerMode.DRAG:
					drag_started.emit(_start_pos)
				_one_finger_move(pos)
		_State.DRAGGING:
			_one_finger_move(pos)
		_State.MULTI:
			var c := _centroid()
			var d := maxf(_distance(), 0.001)
			if c != _last_centroid:
				pan.emit(c - _last_centroid)
			_pinch_acc *= d / _last_dist
			_last_centroid = c
			_last_dist = d
			if _pinch_acc > zoom_in_ratio:
				_pinch_acc = 1.0
				pinch_step.emit(1, c)
			elif _pinch_acc < zoom_out_ratio:
				_pinch_acc = 1.0
				pinch_step.emit(-1, c)


## Finger lifted.
func touch_up(index: int, pos: Vector2, t_ms: int) -> void:
	if _ignored.has(index):
		_ignored.erase(index)
		return
	if not _fingers.has(index):
		return
	update(t_ms)
	match _state:
		_State.PENDING:
			if t_ms - _start_t <= tap_max_ms and pos.distance_to(_start_pos) <= slop_px:
				tap.emit(pos)
		_State.DRAGGING:
			if one_finger_mode == OneFingerMode.DRAG:
				drag_ended.emit(pos)
		_State.MULTI:
			_state = _State.SPENT
	_fingers.erase(index)
	_order.erase(index)
	if _fingers.is_empty():
		_state = _State.IDLE
		_ignored.clear()


## Advances time-based detection (long-press); call every frame or on any event.
func update(t_ms: int) -> void:
	if _state == _State.PENDING and t_ms - _start_t >= long_press_ms:
		_state = _State.LONG_PRESSED
		long_pressed.emit(_start_pos)


## Drops all state without emitting (focus loss, tool change mid-gesture).
func reset() -> void:
	_state = _State.IDLE
	_fingers.clear()
	_order.clear()
	_ignored.clear()


func _one_finger_move(pos: Vector2) -> void:
	if one_finger_mode == OneFingerMode.DRAG:
		drag_moved.emit(pos)
	else:
		pan.emit(pos - _last_pos)
	_last_pos = pos


func _centroid() -> Vector2:
	return (_fingers[_order[0]] + _fingers[_order[1]]) * 0.5


func _distance() -> float:
	return (_fingers[_order[0]] as Vector2).distance_to(_fingers[_order[1]])
