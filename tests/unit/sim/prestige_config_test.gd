extends GdUnitTestSuite
## Prestige data and the LOCKED placement result. Story type: Logic (BLOCKING).


func test_defaults_load_and_rows_ascend() -> void:
	var c: PrestigeConfig = PrestigeConfig.load_from_file()
	assert_bool(c.loaded).is_true()
	assert_array(c.validate()).is_empty()
	assert_int(c.rows.size()).is_equal(4)
	assert_int(c.hold_quarters).is_equal(2)
	assert_int(c.census_minute).is_equal(1320)
	assert_int(c.finance_history_quarters).is_equal(12)
	assert_int(c.row_for(2).grant).is_equal(150000)
	assert_int(c.row_for(3).grant).is_equal(400000)
	assert_float(c.row_for(2).wait).is_equal(PrestigeConfig.NA)
	assert_float(c.row_for(3).wait).is_equal(1150.0)
	assert_float(c.row_for(5).mix).is_equal(0.5)
	assert_that(c.row_for(9)).is_null()
	var last: int = 0
	for r: PrestigeConfig.Row in c.rows:
		assert_int(r.tier).is_greater(last)
		last = r.tier


func test_gates_are_inclusive() -> void:
	var r: PrestigeConfig.Row = PrestigeConfig.load_from_file().row_for(3)
	assert_bool(PrestigeConfig.qualifies(r, 120.0, 0.60, 1150.0, 0.9)).is_true()
	assert_bool(PrestigeConfig.qualifies(r, 119.9, 0.60, 1150.0, 0.9)).is_false()
	assert_bool(PrestigeConfig.qualifies(r, 120.0, 0.5999, 1150.0, 0.9)).is_false()
	assert_bool(PrestigeConfig.qualifies(r, 120.0, 0.60, 1150.1, 0.9)).is_false()
	assert_bool(PrestigeConfig.qualifies(r, 120.0, 0.60, PrestigeConfig.NA, 0.9)).is_false()
	assert_bool(PrestigeConfig.qualifies(r, 120.0, PrestigeConfig.NA, 10.0, 0.9)).is_false()


func test_shipped_data_has_start_funds_1m_and_tier_field() -> void:
	var cat: FacilityCatalog = FacilityCatalog.from_dict(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/facilities.json")))
	assert_int(cat.start_funds).is_equal(1000000)
	assert_int(cat.get_def("office").tier).is_equal(1)


func test_unknown_build_id_is_unmet() -> void:
	var m: TowerModel = SimFixtures.make_model()
	var sim: Simulation = PrestigeFixtures.make_sim(m)
	var row: PrestigeConfig.Row = sim.prestige.row_for(4)
	assert_bool(sim._all_build_met(row)).is_false()
	assert_bool(sim._build_met_map(row)["nonexistent_thing"]).is_false()


func test_locked_for_tier_above_current() -> void:
	var d: Dictionary = SimFixtures.catalog_dict()
	(d["facilities"] as Array).append({"id": "lab", "kind": "facility", "tab": "structure", "tier": 2,
			"width": 4, "cost": 100, "floors": "above"})
	var m := TowerModel.new(FacilityCatalog.from_dict(d))
	for f: int in range(1, 2):
		m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, f, SimFixtures.LOBBY_W))
	assert_int(m.check_place("lab", Vector2i(20, 1))).is_equal(TowerModel.Result.LOCKED)
	m.tier = 2
	assert_int(m.check_place("lab", Vector2i(20, 1))).is_equal(TowerModel.Result.OK)
