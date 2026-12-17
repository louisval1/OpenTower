extends GdUnitTestSuite
## InputModeService detection. Story type: Logic (BLOCKING). Spec: touch-controls-spec section 1.

var _s: InputModeService


func before_test() -> void:
	_s = InputModeService.new()


func test_touch_event_selects_touch_and_signals_once() -> void:
	var seen: Array[int] = []
	_s.input_mode_changed.connect(func(m: int) -> void: seen.append(m))
	_s.notify_event(InputEventScreenTouch.new())
	_s.notify_event(InputEventScreenDrag.new())
	assert_bool(_s.is_touch()).is_true()
	assert_array(seen).is_equal([InputModeService.Mode.TOUCH])


func test_emulated_mouse_does_not_select_mouse() -> void:
	_s.notify_event(InputEventScreenTouch.new())
	var m := InputEventMouseMotion.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	_s.notify_event(m)
	assert_bool(_s.is_touch()).is_true()
	assert_bool(InputModeService.is_emulated_mouse(m)).is_true()


func test_real_mouse_motion_selects_mouse() -> void:
	_s.notify_event(InputEventScreenTouch.new())
	_s.notify_event(InputEventMouseMotion.new())
	assert_bool(_s.is_touch()).is_false()


func test_override_beats_detection() -> void:
	_s.set_override(InputModeService.Override.TOUCH)
	_s.notify_event(InputEventMouseMotion.new())
	assert_bool(_s.is_touch()).is_true()
	_s.set_override(InputModeService.Override.AUTO)
	assert_bool(_s.is_touch()).is_false()


func test_initial_touch_starts_in_touch_without_signal() -> void:
	var seen: Array[int] = []
	_s.input_mode_changed.connect(func(m: int) -> void: seen.append(m))
	_s.set_initial_touch(true)
	assert_bool(_s.is_touch()).is_true()
	assert_array(seen).is_empty()
	# The first real touch event must not flip the mode (the HUD would re-lay out mid-tap).
	_s.notify_event(InputEventScreenTouch.new())
	assert_array(seen).is_empty()


func test_initial_touch_false_is_mouse() -> void:
	_s.set_initial_touch(true)
	_s.set_initial_touch(false)
	assert_bool(_s.is_touch()).is_false()
