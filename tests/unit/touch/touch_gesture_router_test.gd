extends GdUnitTestSuite
## TouchGestureRouter classification. Story type: Logic (BLOCKING).
## Spec: design/ui/touch-controls-spec.md section 2. Time is injected; no real clock.

const CONFIG_PATH := "res://assets/data/touch_input.json"

var _r: TouchGestureRouter
var _log: Array[String]
var _pan_total: Vector2
var _steps: Array[int]


func before_test() -> void:
	_r = TouchGestureRouter.load_from_file(CONFIG_PATH)
	_log = []
	_steps = []
	_pan_total = Vector2.ZERO
	_r.tap.connect(func(_p: Vector2) -> void: _log.append("tap"))
	_r.long_pressed.connect(func(_p: Vector2) -> void: _log.append("long"))
	_r.drag_started.connect(func(_p: Vector2) -> void: _log.append("drag_start"))
	_r.drag_ended.connect(func(_p: Vector2) -> void: _log.append("drag_end"))
	_r.paint_cancelled.connect(func() -> void: _log.append("cancel"))
	_r.pan.connect(func(d: Vector2) -> void: _pan_total += d)
	_r.pinch_step.connect(func(s: int, _c: Vector2) -> void: _steps.append(s))


func test_config_file_loads_spec_values() -> void:
	assert_float(_r.slop_px).is_equal(10.0)
	assert_int(_r.tap_max_ms).is_equal(350)
	assert_int(_r.long_press_ms).is_equal(450)


func test_quick_short_touch_is_tap() -> void:
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_up(0, Vector2(104, 103), 200)
	assert_array(_log).is_equal(["tap"])


func test_slow_release_after_tap_window_is_not_tap() -> void:
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_up(0, Vector2(100, 100), 400)
	assert_array(_log).is_empty()


func test_move_beyond_slop_is_drag_not_tap() -> void:
	_r.one_finger_mode = TouchGestureRouter.OneFingerMode.DRAG
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_move(0, Vector2(130, 100), 50)
	_r.touch_up(0, Vector2(130, 100), 100)
	assert_array(_log).is_equal(["drag_start", "drag_end"])


func test_move_within_slop_stays_tap() -> void:
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_move(0, Vector2(105, 100), 50)
	_r.touch_up(0, Vector2(105, 100), 100)
	assert_array(_log).is_equal(["tap"])


func test_one_finger_pan_mode_emits_pan_without_losing_slop_distance() -> void:
	_r.one_finger_mode = TouchGestureRouter.OneFingerMode.PAN
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_move(0, Vector2(130, 100), 50)
	_r.touch_move(0, Vector2(150, 110), 60)
	_r.touch_up(0, Vector2(150, 110), 80)
	assert_vector(_pan_total).is_equal(Vector2(50, 10))
	assert_array(_log).is_empty()


func test_long_press_fires_once_and_release_is_not_tap() -> void:
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.update(449)
	assert_array(_log).is_empty()
	_r.update(450)
	_r.update(900)
	_r.touch_up(0, Vector2(100, 100), 950)
	assert_array(_log).is_equal(["long"])


func test_moving_past_slop_cancels_long_press() -> void:
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_move(0, Vector2(140, 100), 100)
	_r.update(600)
	assert_array(_log).is_empty()


func test_two_finger_drag_pans_by_centroid_delta() -> void:
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_down(1, Vector2(200, 100), 10)
	_r.touch_move(0, Vector2(120, 110), 20)
	_r.touch_move(1, Vector2(220, 110), 21)
	assert_vector(_pan_total).is_equal_approx(Vector2(20, 10), Vector2(0.01, 0.01))
	assert_array(_steps).is_empty()


func test_pinch_out_steps_zoom_in_once_past_threshold() -> void:
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_down(1, Vector2(200, 100), 10)
	_r.touch_move(1, Vector2(240, 100), 20)  # ratio 1.4 > 1.30
	assert_array(_steps).is_equal([1])
	_r.touch_move(1, Vector2(241, 100), 30)  # accumulator was reset
	assert_array(_steps).is_equal([1])


func test_pinch_in_steps_zoom_out() -> void:
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_down(1, Vector2(300, 100), 10)
	_r.touch_move(1, Vector2(240, 100), 20)  # 140/200 = 0.7 < 0.77
	assert_array(_steps).is_equal([-1])


func test_second_finger_during_paint_cancels_and_never_ends_drag() -> void:
	_r.one_finger_mode = TouchGestureRouter.OneFingerMode.DRAG
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_move(0, Vector2(160, 100), 30)
	_r.touch_down(1, Vector2(300, 300), 40)
	_r.touch_up(1, Vector2(300, 300), 80)
	_r.touch_up(0, Vector2(160, 100), 90)
	assert_array(_log).is_equal(["drag_start", "cancel"])


func test_remaining_finger_after_multi_does_not_tap_or_drag() -> void:
	_r.touch_down(0, Vector2(100, 100), 0)
	_r.touch_down(1, Vector2(200, 100), 10)
	_r.touch_up(1, Vector2(200, 100), 20)
	_r.touch_move(0, Vector2(300, 100), 30)
	_r.touch_up(0, Vector2(300, 100), 40)
	assert_array(_log).is_empty()
	assert_vector(_pan_total).is_equal(Vector2.ZERO)


func test_touch_down_on_ui_is_ignored() -> void:
	_r.ui_blocker = func(p: Vector2) -> bool: return p.y > 500.0
	_r.touch_down(0, Vector2(100, 600), 0)
	_r.touch_up(0, Vector2(100, 600), 50)
	assert_array(_log).is_empty()
	_r.touch_down(1, Vector2(100, 100), 100)
	_r.touch_up(1, Vector2(100, 100), 150)
	assert_array(_log).is_equal(["tap"])


func test_handle_event_routes_screen_touch() -> void:
	var d := InputEventScreenTouch.new()
	d.index = 0
	d.position = Vector2(50, 50)
	d.pressed = true
	assert_bool(_r.handle_event(d, 0)).is_true()
	var u := InputEventScreenTouch.new()
	u.index = 0
	u.position = Vector2(50, 50)
	u.pressed = false
	_r.handle_event(u, 100)
	assert_array(_log).is_equal(["tap"])
	assert_bool(_r.handle_event(InputEventKey.new(), 0)).is_false()


func test_slow_frame_between_down_and_up_still_taps() -> void:
	# Web export at dpr 2 renders a ~400 ms frame between touch-down and touch-up.
	var t0 := _r.clock(1000)
	_r.touch_down(0, Vector2(100, 100), t0)
	var t1 := _r.clock(1400)
	_r.touch_up(0, Vector2(100, 100), t1)
	assert_array(_log).is_equal(["tap"])


func test_clock_clamps_each_gap_but_still_reaches_long_press() -> void:
	var t := _r.clock(0)
	_r.touch_down(0, Vector2(5, 5), t)
	for i in 6:
		t = _r.clock(400 * (i + 1))
		_r.update(t)
	assert_array(_log).is_equal(["long"])
