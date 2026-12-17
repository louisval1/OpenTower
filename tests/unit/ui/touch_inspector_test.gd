extends GdUnitTestSuite
## Long-press inspector: structure info, sheet reserve above the cluster, dismiss grace.

func test_structure_info_has_name_floor_and_refund() -> void:
	var i := Hud.structure_info("Lobby", "Floor G", "Refund $150")
	assert_str(str(i["name"])).is_equal("Lobby")
	assert_str(str(i["location"])).is_equal("Floor G")
	assert_str(str(i["detail"])).is_equal("Refund $150")
	assert_array(FacilityInspector.rows_for(i)).is_empty()


func test_sheet_reserve_clears_cluster() -> void:
	var r := Hud.sheet_reserve(1180.0, 24.0, 900.0, true, 80.0)
	assert_float(r).is_greater_equal(1180.0 - 24.0 - 900.0)
	assert_float(Hud.sheet_reserve(1180.0, 24.0, 900.0, false, 80.0)).is_equal(80.0)
	assert_float(Hud.sheet_reserve(1180.0, 24.0, 100.0, true, 80.0)).is_equal(80.0)


func test_sheet_stays_inside_safe_rect_portrait() -> void:
	var vp := Vector2(412, 839)
	var ins := {"left": 16.0, "top": 16.0, "right": 16.0, "bottom": 24.0}
	var reserve := Hud.sheet_reserve(vp.y, 24.0, 600.0, true, 60.0)
	var r := FacilityInspector.panel_rect(vp, ins, 56.0, reserve, 900.0, true)
	assert_float(r.end.y).is_less_equal(600.0)
	assert_float(r.position.y).is_greater_equal(56.0)
	assert_float(r.position.x).is_greater_equal(16.0)


func test_dismiss_blocked_only_right_after_long_press() -> void:
	assert_bool(BuildController.dismiss_blocked(1000, -1)).is_false()
	assert_bool(BuildController.dismiss_blocked(1100, 1000)).is_true()
	assert_bool(BuildController.dismiss_blocked(1000 + BuildController.DISMISS_GRACE_MS, 1000)).is_false()
