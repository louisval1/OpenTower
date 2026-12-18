extends GdUnitTestSuite
## Staff ledger view: sub-lines split the staffed-facility upkeep and sum to it. Story type: Logic (BLOCKING).


func test_split_by_trade_sums_to_total() -> void:
	var rows: Array = [
		{"def_id": "cleaning_crew", "upkeep": 2400},
		{"def_id": "cleaning_crew", "upkeep": 2400},
		{"def_id": "security_post", "upkeep": 1500},
		{"def_id": "office", "upkeep": 600},
	]
	var s: Dictionary = Settlement.staff_split(rows)
	assert_int(s["cleaning"]).is_equal(4800)
	assert_int(s["security"]).is_equal(1500)
	assert_int(s["technical"]).is_equal(0)
	assert_int(s["service"]).is_equal(0)
	assert_int(s["total"]).is_equal(6300)
	assert_int(int(s["technical"]) + int(s["cleaning"]) + int(s["security"]) + int(s["service"])).is_equal(s["total"])


func test_empty_split_is_zero() -> void:
	assert_int(Settlement.staff_split([])["total"]).is_equal(0)


func test_rows_from_model_match_catalog_upkeep() -> void:
	var m: TowerModel = HotelFixtures.make_model(2, 2)
	assert_int(m.place("cleaning_crew", Vector2i(HotelFixtures.ROOM_X, 1))).is_equal(TowerModel.Result.OK)
	assert_int(m.place("security_post", Vector2i(HotelFixtures.ROOM_X + 6, 1))).is_equal(TowerModel.Result.OK)
	var s: Dictionary = Settlement.staff_split(Settlement.staff_rows(m))
	var want_clean: int = int(m.catalog.get_def("cleaning_crew").sim.get("upkeep_per_quarter", 0))
	var want_sec: int = int(m.catalog.get_def("security_post").sim.get("upkeep_per_quarter", 0))
	assert_int(s["cleaning"]).is_equal(want_clean)
	assert_int(s["security"]).is_equal(want_sec)
	assert_int(s["total"]).is_equal(want_clean + want_sec)


func test_view_rows_label_unbuilt_trades_and_do_not_hide() -> void:
	var rows: Array[Dictionary] = HudFormat.staff_rows(Settlement.staff_split([{"def_id": "security_post", "upkeep": 1500}]))
	var labels: PackedStringArray = []
	for r: Dictionary in rows:
		labels.append(String(r["label"]))
	assert_bool(labels.has("Technical (no office yet)")).is_true()
	assert_bool(labels.has("Service (no desks yet)")).is_true()
	assert_str(String(rows[0]["text"])).is_equal("-$1,500")
