extends GdUnitTestSuite
## CardDetailPopup content and placement, NEW tag helper and the 48 px hit-target minimums.

const CATALOG_PATH := "res://assets/data/facilities.json"
const VIEW := Vector2(1280, 720)

var _catalog: FacilityCatalog


func before_test() -> void:
	_catalog = FacilityCatalog.load_from_file(CATALOG_PATH)


func _keys(rows: Array[Dictionary]) -> Array:
	return rows.map(func(r: Dictionary) -> String: return String(r["key"]))


func test_rows_cover_the_stat_panel_from_catalog_data() -> void:
	var d := _catalog.get_def("snack_bar")
	var rows := CardDetailPopup.content_rows(d, _catalog.refund_for(d), 1)
	for k in ["cost", "size", "upkeep", "income", "capacity", "tier"]:
		assert_array(_keys(rows)).contains([k])
	var cost := String(rows[0]["value"])
	assert_str(cost).contains("$12,000").contains("$%s" % "6,000")
	assert_str(String(rows[_keys(rows).find("capacity")]["value"])).contains("10")


func test_needs_row_comes_from_floor_rule() -> void:
	var d := _catalog.get_def("office")
	assert_array(_keys(CardDetailPopup.content_rows(d, 9000, 1))).contains(["needs"])


func test_likes_and_dislikes_rows_follow_catalog_data_only() -> void:
	var d := FacilityDef.from_dict({"id": "x", "name": "X", "cost": 100, "sim": {"likes": ["Offices"], "dislikes": ["Noise"]}})
	var keys := _keys(CardDetailPopup.content_rows(d, 50, 1))
	assert_array(keys).contains(["likes", "dislikes"])
	var plain := _catalog.get_def("office")
	assert_array(_keys(CardDetailPopup.content_rows(plain, 9000, 1))).not_contains(["likes"])


func test_locked_def_adds_requires_row() -> void:
	var d := _catalog.get_def("hotel_single")
	assert_array(_keys(CardDetailPopup.content_rows(d, 3000, 1))).contains(["requires"])
	assert_array(_keys(CardDetailPopup.content_rows(d, 3000, 2))).not_contains(["requires"])


func test_clamp_prefers_above_the_card() -> void:
	var anchor := Rect2(400, 600, 140, 126)
	var p := CardDetailPopup.clamp_position(anchor, Vector2(330, 300), VIEW)
	assert_float(p.y).is_equal(600.0 - 300.0 - CardDetailPopup.GAP)
	assert_float(p.x).is_equal(400.0)


func test_clamp_keeps_right_edge_inside() -> void:
	var p := CardDetailPopup.clamp_position(Rect2(1200, 600, 140, 126), Vector2(330, 200), VIEW)
	assert_float(p.x + 330.0).is_less_equal(VIEW.x - CardDetailPopup.MARGIN)


func test_clamp_left_edge_and_top_edge() -> void:
	var p := CardDetailPopup.clamp_position(Rect2(-30, 20, 140, 126), Vector2(330, 200), VIEW)
	assert_float(p.x).is_greater_equal(CardDetailPopup.MARGIN)
	assert_float(p.y).is_greater_equal(CardDetailPopup.MARGIN)
	assert_float(p.y + 200.0).is_less_equal(VIEW.y - CardDetailPopup.MARGIN)


func test_clamp_flips_below_when_no_room_above() -> void:
	var anchor := Rect2(100, 40, 140, 100)
	var p := CardDetailPopup.clamp_position(anchor, Vector2(330, 200), VIEW)
	assert_float(p.y).is_equal(anchor.end.y + CardDetailPopup.GAP)


func test_clamp_oversized_popup_pins_to_margin() -> void:
	var p := CardDetailPopup.clamp_position(Rect2(500, 300, 140, 100), Vector2(2000, 2000), VIEW)
	assert_vector(p).is_equal(Vector2(CardDetailPopup.MARGIN, CardDetailPopup.MARGIN))


func test_clamp_always_inside_viewport_for_many_anchors() -> void:
	for ax in [-50.0, 0.0, 640.0, 1250.0]:
		for ay in [-20.0, 10.0, 300.0, 700.0]:
			var p := CardDetailPopup.clamp_position(Rect2(ax, ay, 140, 126), Vector2(330, 280), VIEW)
			assert_bool(Rect2(Vector2.ZERO, VIEW).encloses(Rect2(p, Vector2(330, 280)))).is_true()


func test_new_tag_is_catalog_tier_driven() -> void:
	var hotel := _catalog.get_def("hotel_single")
	var office := _catalog.get_def("office")
	assert_bool(BuildCard.is_new(hotel, 2)).is_true()
	assert_bool(BuildCard.is_new(hotel, 3)).is_false()
	assert_bool(BuildCard.is_new(office, 1)).is_false()
	assert_bool(BuildCard.resolve_state(10 ** 6, 2, hotel)["is_new"]).is_true()
	assert_bool(BuildCard.resolve_state(10 ** 6, 1, hotel)["is_new"]).is_false()  # locked


func test_short_state_still_selectable_with_amount() -> void:
	var d := _catalog.get_def("office")
	var st := BuildCard.resolve_state(d.cost - 700, 1, d)
	assert_bool(st["unaffordable"]).is_true()
	assert_int(st["short_amount"]).is_equal(700)
	assert_bool(st["locked"]).is_false()


func test_bar_minimum_sizes_meet_touch_target() -> void:
	var sizes := BuildCard.bar_min_sizes()
	for k: String in sizes:
		var v: Vector2 = sizes[k]
		assert_float(v.y).is_greater_equal(BuildCard.MIN_HIT)
		assert_float(v.x).is_greater_equal(BuildCard.MIN_HIT)


func test_built_controls_report_real_minimum_sizes() -> void:
	var tab := auto_free(BuildTab.new()) as BuildTab
	tab.setup("Work", null, 1)
	assert_float(tab.custom_minimum_size.y).is_greater_equal(BuildCard.MIN_HIT)
	tab.compact = true
	tab._refit()
	assert_float(tab.custom_minimum_size.x).is_greater_equal(BuildCard.MIN_HIT)
	var card := auto_free(BuildCard.new()) as BuildCard
	card.setup(_catalog.get_def("office"), 1, [null, null, null], Theme.new(), "Work", 9000)
	assert_float(card.custom_minimum_size.y).is_greater_equal(BuildCard.MIN_HIT)
	assert_float(card._info.size.x).is_greater_equal(BuildCard.MIN_HIT)
	assert_float(card._info.size.y).is_greater_equal(BuildCard.MIN_HIT)


func test_popup_sits_above_the_bar_top_when_given() -> void:
	var popup := auto_free(CardDetailPopup.new()) as CardDetailPopup
	var card := auto_free(BuildCard.new()) as BuildCard
	card.setup(_catalog.get_def("office"), 1, [null, null, null], Theme.new(), "Work", 9000)
	# Anchor math is the pure clamp; the bar-top merge keeps the popup clear of the tab row.
	var merged := Rect2(100, 500, 140, 126 + 60)
	var p := CardDetailPopup.clamp_position(merged, Vector2(330, 200), VIEW)
	assert_float(p.y + 200.0).is_less_equal(500.0)
	assert_object(popup).is_not_null()


func test_short_chip_text_exact_below_1k_and_rounded_up_above() -> void:
	assert_str(BuildCard.short_chip_text(750)).is_equal("SHORT $750")
	assert_str(BuildCard.short_chip_text(21000)).is_equal("SHORT $21K")
	assert_str(BuildCard.short_chip_text(21001)).is_equal("SHORT $22K")
