extends GdUnitTestSuite
## FV1 visit demand, FU1 upkeep growth and facility data (spec m5 3.5-3.7). Story type: Logic (BLOCKING).

var _cfg: SimConfig = SimFixtures.make_config()


func _bistro() -> FacilitySim:
	return FacilitySim.from_dict((VisitFixtures.catalog_dict()["facilities"] as Array).filter(
			func(f: Dictionary) -> bool: return f["id"] == "bistro")[0]["sim"] as Dictionary)


func test_fv1_worked_example_splits_into_lunch_and_dinner() -> void:
	var f: FacilitySim = _bistro()
	var vday: int = VisitModel.v_day(f, 1300.0, false, FacilityState.Grade.GREEN, 1.0, _cfg)
	assert_int(vday).is_equal(43)
	assert_int(VisitModel.window_visits(f, vday, f.windows[0])).is_equal(19)
	assert_int(VisitModel.window_visits(f, vday, f.windows[1])).is_equal(24)


func test_window_cap_holds() -> void:
	var f: FacilitySim = _bistro()
	assert_int(VisitModel.window_cap(f, 690, 840)).is_equal(120)
	assert_int(VisitModel.window_visits(f, 1000, f.windows[0])).is_equal(120)


func test_weekend_pull_clamps_and_grade() -> void:
	var f: FacilitySim = _bistro()
	assert_int(VisitModel.v_day(f, 1200.0, true, FacilityState.Grade.GREEN, 1.0, _cfg)).is_equal(48)
	assert_float(VisitModel.pull(0.0, _cfg)).is_equal_approx(0.3, 0.0001)
	assert_float(VisitModel.pull(99999.0, _cfg)).is_equal_approx(2.0, 0.0001)
	assert_int(VisitModel.v_day(f, 1200.0, false, FacilityState.Grade.RED, 1.0, _cfg)).is_equal(20)
	assert_int(VisitModel.v_day(f, 1200.0, false, FacilityState.Grade.AMBER, 1.0, _cfg)).is_equal(34)


func test_car_park_multiplier_and_fee() -> void:
	assert_float(VisitModel.park_mult(120, _cfg)).is_equal_approx(1.25, 0.0001)
	assert_float(VisitModel.park_mult(60, _cfg)).is_equal_approx(1.125, 0.0001)
	assert_int(roundi((1.0 - 1.0 / 1.25) * 43.0 * 12.0)).is_equal(103)


func test_hash_slot_nine_is_deterministic() -> void:
	var a: int = SimHash.hash_range(_cfg.rng_seed, 5, 1024 + 3, _cfg.visit_jitter_slot, 150)
	assert_int(a).is_equal(SimHash.hash_range(_cfg.rng_seed, 5, 1024 + 3, 9, 150))
	assert_int(a).is_between(0, 149)


func test_upkeep_growth_examples() -> void:
	assert_float(VisitModel.upkeep_mult(5000.0, 0, _cfg)).is_equal_approx(1.19, 0.0001)
	assert_float(VisitModel.upkeep_mult(5000.0, 1, _cfg)).is_equal_approx(1.114, 0.0001)
	assert_float(VisitModel.upkeep_mult(1200.0, 0, _cfg)).is_equal_approx(1.0, 0.0001)
	assert_float(VisitModel.upkeep_mult(800.0, 1, _cfg)).is_equal_approx(1.0, 0.0001)


func test_real_data_has_the_six_visit_facilities_and_services() -> void:
	var cat: FacilityCatalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	for id: String in ["bistro", "boutique", "event_hall", "cinema", "clinic"]:
		var def: FacilityDef = cat.get_def(id)
		assert_int(def.tier).is_equal(3)
		assert_bool(FacilitySim.from_def(def).is_visit_facility()).is_true()
	assert_int(cat.get_def("cinema").floors_tall).is_equal(2)
	assert_int(cat.get_def("bistro").width).is_equal(20)
	assert_bool(FacilitySim.from_def(cat.get_def("car_park")).is_visit_facility()).is_false()
	assert_int(FacilitySim.from_def(cat.get_def("car_park")).spaces).is_equal(12)
	var ev: FacilitySim = FacilitySim.from_def(cat.get_def("event_hall"))
	assert_int(ev.windows_for(true).size()).is_equal(2)
	assert_int(ev.windows_for(false).size()).is_equal(1)
