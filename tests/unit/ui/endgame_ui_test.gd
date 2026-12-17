extends GdUnitTestSuite
## EndgameUi pure rule and formatting helpers (spec m7-endgame 3.1-3.3, 11 B1).

func _def(floors: String, tall: int = 1, kind: String = "facility") -> FacilityDef:
	return FacilityDef.from_dict({"id": "x", "name": "X", "kind": kind, "tab": "visitors", "tier": 4,
		"width": 10, "floors_tall": tall, "cost": 1, "floors": floors})


func test_below_items_offered_only_on_basement_floor() -> void:
	var hub := _def("below", 3)
	assert_bool(EndgameUi.offers_item(hub, -1)).is_true()
	assert_bool(EndgameUi.offers_item(hub, 0)).is_false()
	assert_bool(EndgameUi.offers_item(hub, 12)).is_false()
	assert_bool(EndgameUi.offers_item(_def("above"), 5)).is_true()
	assert_bool(EndgameUi.offers_item(_def("any"), -4)).is_true()
	assert_bool(EndgameUi.offers_item(null, -1)).is_false()


func test_tier_lock_text() -> void:
	assert_str(EndgameUi.tier_lock_text(4, 3)).is_equal("Tier IV")
	assert_str(EndgameUi.tier_lock_text(5, 1)).is_equal("Tier V")
	assert_str(EndgameUi.tier_lock_text(4, 4)).is_equal("")


func test_ghost_anchors_at_top_floor() -> void:
	assert_int(EndgameUi.ghost_bottom(_def("below", 3), -1)).is_equal(-3)
	assert_int(EndgameUi.ghost_bottom(_def("above", 4), 50)).is_equal(50)


func test_ghost_reason_needs_floor_above() -> void:
	var hub := _def("below", 3)
	assert_str(EndgameUi.ghost_reason(hub, TowerModel.Result.NO_FLOOR)).is_equal("Needs floor above")
	assert_str(EndgameUi.ghost_reason(hub, TowerModel.Result.NO_SUPPORT)).is_equal("Needs floor above")
	assert_str(EndgameUi.ghost_reason(hub, TowerModel.Result.WRONG_FLOOR)).is_equal(TowerModel.result_text(TowerModel.Result.WRONG_FLOOR))
	assert_str(EndgameUi.ghost_reason(_def("above"), TowerModel.Result.NO_FLOOR)).is_equal(TowerModel.result_text(TowerModel.Result.NO_FLOOR))


func test_basement_dim_rect() -> void:
	assert_bool(EndgameUi.basement_dim_rect(Rect2(0, -500, 100, 400)) == Rect2()).is_true()
	var r := EndgameUi.basement_dim_rect(Rect2(10, -100, 200, 400))
	assert_float(r.position.y).is_equal(0.0)
	assert_float(r.end.y).is_equal(300.0)
	assert_float(r.size.x).is_equal(200.0)


func test_extent_and_percent() -> void:
	assert_str(EndgameUi.basement_extent_text(-1, 3)).is_equal("Floors -1 to -3")
	assert_str(EndgameUi.basement_extent_text(-2, 1)).is_equal("Floor -2")
	assert_str(EndgameUi.percent_text(0.35)).is_equal("35%")
	assert_str(EndgameUi.percent_text(2.0)).is_equal("100%")
	assert_str(EndgameUi.shaft_extent_text(-2, 40)).is_equal("Serves floors -2 to 40 (2 below ground)")
	assert_str(EndgameUi.shaft_extent_text(0, 40)).is_equal("Serves floors 0 to 40")


func test_hub_rows_states() -> void:
	var none := EndgameUi.hub_rows(0, 0, 2, 0.0, 20)
	assert_str(none[0]["value"]).is_equal("Not built yet")
	assert_bool(none[2]["ok"]).is_false()
	var cut := EndgameUi.hub_rows(1, 0, 2, 0.0, 20)
	assert_str(cut[0]["value"]).contains("Cannot be reached")
	assert_bool(cut[0]["ok"]).is_false()
	var ok := EndgameUi.hub_rows(1, 1, 2, 0.35, 20)
	assert_str(ok[0]["value"]).is_equal("Reached (1 of 1)")
	assert_str(ok[2]["value"]).is_equal("35%")
	assert_str(ok[3]["value"]).is_equal("20 per minute per hub")


func test_garden_rows_floor_rule_and_stop() -> void:
	var low := EndgameUi.garden_rows(50, 49, null)
	assert_bool(low[0]["ok"]).is_false()
	assert_bool(EndgameUi.garden_rows(50, 50, null)[0]["ok"]).is_true()
	assert_str(low[1]["value"]).contains("Place an Express")
	assert_str(EndgameUi.garden_rows(50, 50, true)[1]["value"]).is_equal("Express stop on")
	assert_bool(EndgameUi.garden_rows(50, 50, false)[1]["ok"]).is_false()


func test_neighbour_hints_and_stop_labels() -> void:
	var h := EndgameUi.neighbour_hints({"bistro": 1, "recycling_plant": -2, "x": 0})
	assert_array(h["likes"]).is_equal(["Bistro"])
	assert_array(h["dislikes"]).is_equal(["Recycling Plant"])
	assert_str(EndgameUi.stop_label(50, true, false)).is_equal("50 (garden)")
	assert_str(EndgameUi.stop_label(-1, false, true)).is_equal("-1 (transit)")
	assert_str(EndgameUi.stop_label(-3, false, false)).is_equal("-3 (basement)")
	assert_str(EndgameUi.stop_label(7, false, false)).is_equal("7")
