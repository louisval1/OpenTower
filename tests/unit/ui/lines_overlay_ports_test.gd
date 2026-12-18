extends GdUnitTestSuite
## Pure helpers of the Utility view port rule (design/utilities/12): socket style, badge shapes, lanes.


func test_lit_socket_is_filled_with_stub() -> void:
	var s: Dictionary = LinesOverlay.socket_style(true, UtilityService.OK)
	assert_bool(s["filled"]).is_true()
	assert_bool(s["stub"]).is_true()
	assert_bool(s["alert"]).is_false()


func test_unlit_unserved_socket_is_empty_red_ring() -> void:
	var s: Dictionary = LinesOverlay.socket_style(false, UtilityService.NONE)
	assert_bool(s["filled"]).is_false()
	assert_bool(s["stub"]).is_false()
	assert_bool(s["alert"]).is_true()


func test_badge_shapes() -> void:
	assert_str(LinesOverlay.badge_for_state(UtilityService.OK)).is_equal("")
	assert_str(LinesOverlay.badge_for_state(UtilityService.STRAINED)).is_equal("")
	assert_str(LinesOverlay.badge_for_state(UtilityService.NONE, "power")).is_equal("slashed_bolt")
	assert_str(LinesOverlay.badge_for_state(UtilityService.DEAD, "water")).is_equal("slashed_drop")
	assert_str(LinesOverlay.badge_for_state(UtilityService.SHED, "water")).is_equal("overload")


func test_dim_only_when_unserved() -> void:
	assert_bool(LinesOverlay.dims_room(UtilityService.NONE)).is_true()
	assert_bool(LinesOverlay.dims_room(UtilityService.SHED)).is_false()
	assert_bool(LinesOverlay.dims_room(UtilityService.OK)).is_false()


func test_lanes_adjacent_and_near_ceiling() -> void:
	assert_float(LinesOverlay.lane_frac("power")).is_less(LinesOverlay.lane_frac("water"))
	assert_float(LinesOverlay.lane_frac("water")).is_less(0.3)
	assert_bool(LinesOverlay.stroke_color("power") != LinesOverlay.stroke_color("water")).is_true()
