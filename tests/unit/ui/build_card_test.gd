extends GdUnitTestSuite
## BuildCard state resolution and tooltip text (ux-spec 4.3 and 4.4), driven by catalog data.

const CATALOG_PATH := "res://assets/data/facilities.json"

var _catalog: FacilityCatalog


func before_test() -> void:
	_catalog = FacilityCatalog.load_from_file(CATALOG_PATH)


func _def(id: String) -> FacilityDef:
	return _catalog.get_def(id)


func test_affordable_unlocked() -> void:
	var d := _def("office")
	var st := BuildCard.resolve_state(d.cost, 1, d)
	assert_bool(st["locked"]).is_false()
	assert_bool(st["unaffordable"]).is_false()
	assert_int(st["short_amount"]).is_equal(0)
	assert_str(st["reason"]).is_equal("")


func test_unaffordable_reports_shortfall_and_stays_unlocked() -> void:
	var d := _def("office")
	var st := BuildCard.resolve_state(d.cost - 250, 1, d)
	assert_bool(st["locked"]).is_false()
	assert_bool(st["unaffordable"]).is_true()
	assert_int(st["short_amount"]).is_equal(250)


func test_locked_by_tier_gives_reason_and_never_unaffordable() -> void:
	var d := _def("hotel_single")
	var st := BuildCard.resolve_state(0, 1, d)
	assert_bool(st["locked"]).is_true()
	assert_bool(st["unaffordable"]).is_false()
	assert_int(st["short_amount"]).is_equal(0)
	assert_str(st["reason"]).is_equal("Tier II")


func test_unlocks_at_matching_tier() -> void:
	var d := _def("hotel_single")
	assert_bool(BuildCard.resolve_state(d.cost, 2, d)["locked"]).is_false()


func test_every_catalog_def_resolves_consistently() -> void:
	for d in _catalog.all_defs():
		for tier in [1, 2, 3]:
			var st := BuildCard.resolve_state(1000, tier, d)
			assert_bool(st["locked"]).is_equal(d.tier > tier)
			assert_bool(st["locked"] and st["unaffordable"]).is_false()
			assert_bool((st["reason"] != "")).is_equal(st["locked"])


func test_tooltip_rows_follow_catalog_numbers() -> void:
	var d := _def("office")
	var rows := BuildCard.tooltip_rows(d, _catalog.refund_for(d), 1)
	var by_key := {}
	for r in rows:
		by_key[r["key"]] = r["value"]
	assert_str(by_key["cost"]).contains(HudFormat.money(d.cost))
	assert_str(by_key["cost"]).contains(HudFormat.money(_catalog.refund_for(d)))
	assert_str(by_key["size"]).is_equal(HudFormat.size_text(d.width, d.floors_tall))
	assert_str(by_key["upkeep"]).contains(HudFormat.money(int(d.sim["upkeep_per_quarter"])))
	assert_str(by_key["income"]).contains(HudFormat.money(int(d.sim["rent_per_quarter"])))
	assert_str(by_key["capacity"]).contains(str(int(d.sim["occupants"])))
	assert_str(by_key["tier"]).is_equal("Tier I")
	assert_bool(by_key.has("requires")).is_false()


func test_tooltip_omits_rows_without_data() -> void:
	var d := _def("floor")
	var keys: Array = []
	for r in BuildCard.tooltip_rows(d, 0, 1):
		keys.append(r["key"])
	assert_array(keys).not_contains(["upkeep", "income", "capacity", "likes", "dislikes"])
	assert_array(keys).contains(["cost", "size", "tier"])


func test_tooltip_likes_dislikes_needs_from_sim_data() -> void:
	var d := FacilityDef.from_dict({"id": "x", "name": "X", "cost": 100, "floors": "above",
		"sim": {"likes": ["Offices"], "dislikes": ["Noise"], "needs": ["Lift"]}})
	var by_key := {}
	for r in BuildCard.tooltip_rows(d, 50, 1):
		by_key[r["key"]] = r["value"]
	assert_str(by_key["likes"]).is_equal("Offices")
	assert_str(by_key["dislikes"]).is_equal("Noise")
	assert_str(by_key["needs"]).contains("Lift")
	assert_str(by_key["needs"]).contains("Above the ground floor")


func test_tooltip_locked_adds_requirement_row() -> void:
	var d := _def("cleaning_crew")
	var text := BuildCard.tooltip_plain(d, "Cleaning Crew", 10000, 1)
	assert_str(text).starts_with("Cleaning Crew")
	assert_str(text).contains("REQUIRES: Tier II (not reached)")


func test_shaft_tooltip_shows_range_and_cars() -> void:
	var d := _def("lift")
	var by_key := {}
	for r in BuildCard.tooltip_rows(d, 1250, 1):
		by_key[r["key"]] = r["value"]
	assert_str(by_key["size"]).contains("%d to %d floors" % [d.floors_min, d.floors_max])
	assert_str(by_key["cars"]).is_equal("%d to %d" % [int(d.sim["cars_min"]), int(d.sim["cars_max"])])
	assert_str(by_key["cost"]).contains("/floor")


func test_funds_preview_variants() -> void:
	var d := _def("office")
	var ok := BuildCard.funds_preview(24300, d, BuildCard.resolve_state(24300, 1, d))
	assert_str(ok).contains("$24,300")
	assert_str(ok).contains(HudFormat.money(24300 - d.cost))
	var short := BuildCard.funds_preview(1000, d, BuildCard.resolve_state(1000, 1, d))
	assert_str(short).is_equal("Short %s" % HudFormat.money(d.cost - 1000))
	var h := _def("hotel_single")
	assert_str(BuildCard.funds_preview(10 ** 6, h, BuildCard.resolve_state(10 ** 6, 1, h))).contains("Tier II")


func test_description_uses_catalog_numbers() -> void:
	var d := _def("snack_bar")
	var t := BuildCard.description_text(d, "Snack Bar")
	assert_str(t).starts_with("Snack Bar")
	assert_str(t).contains(str(int(d.sim["seats"])))
	assert_str(t).contains(HudFormat.money(int(d.sim["upkeep_per_quarter"])))


func test_tab_lock_reason() -> void:
	assert_str(BuildTab.lock_reason_for(2, 1)).is_equal("Tier II")
	assert_str(BuildTab.lock_reason_for(1, 1)).is_equal("")
	assert_str(BuildTab.lock_reason_for(99, 1)).is_equal("")


func test_hold_clock_ignores_a_stalled_frame() -> void:
	# One 600 ms web hitch between a quick tap's press and release must not reach LONG_PRESS_S.
	var h := BuildCard.advance_hold(0.0, 0.6)
	assert_float(h).is_less(CardDetailPopup.LONG_PRESS_S)
	assert_float(h).is_equal(BuildCard.HOLD_MAX_STEP_S)


func test_hold_clock_idle_and_real_hold() -> void:
	assert_float(BuildCard.advance_hold(-1.0, 1.0)).is_equal(-1.0)
	var h := 0.0
	for i in 30:
		h = BuildCard.advance_hold(h, 1.0 / 60.0)
	assert_float(h).is_greater(CardDetailPopup.LONG_PRESS_S)
