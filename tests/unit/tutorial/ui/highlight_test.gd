extends GdUnitTestSuite
## TutorialHighlight: pointer side, off-screen detection and input transparency (tutorial-ux-spec section 4).


func _hl() -> TutorialHighlight:
	var h := TutorialHighlight.new()
	add_child(h)
	auto_free(h)
	return h


func test_never_takes_input() -> void:
	assert_int(_hl().mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


func test_pointer_side_faces_the_panel() -> void:
	var h := _hl()
	h.set_target(Rect2(900, 500, 100, 50))
	h.set_panel_rect(Rect2(16, 500, 440, 220))
	assert_str(h.pointer_side()).is_equal("left")
	h.set_panel_rect(Rect2(900, 900, 440, 100))
	assert_str(h.pointer_side()).is_equal("bottom")


func test_off_screen_target_is_detected() -> void:
	var h := _hl()
	h.set_target(Rect2(-500, -500, 50, 50))
	assert_bool(h.is_off_screen()).is_true()
	h.set_target(Rect2(10, 10, 50, 50))
	assert_bool(h.is_off_screen()).is_false()


func test_clear_removes_target_and_pulse_state() -> void:
	var h := _hl()
	h.set_target(Rect2(10, 10, 50, 50))
	h.pulse()
	h.clear()
	assert_bool(h.has_target()).is_false()


func test_reduce_motion_pulse_does_not_animate() -> void:
	var h := _hl()
	h.reduce_motion = true
	h.set_target(Rect2(10, 10, 50, 50))
	h.pulse()
	assert_bool(h.is_processing()).is_false()
	h.reduce_motion = false
	h.pulse()
	assert_bool(h.is_processing()).is_true()
