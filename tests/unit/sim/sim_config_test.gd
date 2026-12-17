extends GdUnitTestSuite
## SimConfig and FacilitySim loading and validation. Story type: Logic (BLOCKING).


func test_defaults_load_from_dictionary() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	assert_array(cfg.validate()).is_empty()
	assert_float(cfg.real_seconds_per_day).is_equal(1440.0)
	assert_int(cfg.days_per_quarter).is_equal(4)
	assert_int(cfg.stairs_max_floors).is_equal(4)
	assert_float(cfg.trip_comfort).is_equal(25.0)
	assert_int(cfg.red_quarters_to_leave).is_equal(2)
	assert_int(cfg.rng_seed).is_equal(20261217)
	assert_int(cfg.events_for("office_worker", false).size()).is_equal(3)


func test_facility_without_sim_has_no_people_and_zero_upkeep() -> void:
	var model: TowerModel = SimFixtures.make_model()
	var kiosk: FacilitySim = FacilitySim.from_def(model.catalog.get_def("kiosk"))
	assert_bool(kiosk.has_tenants()).is_false()
	assert_bool(kiosk.is_snack_bar()).is_false()
	assert_int(kiosk.upkeep_per_quarter).is_equal(0)
	assert_int(kiosk.rent_per_quarter).is_equal(0)
	assert_int(FacilitySim.from_dict({}).occupants).is_equal(0)
	assert_int(FacilitySim.from_def(null).seats).is_equal(0)


func test_facility_sim_reads_catalog_numbers() -> void:
	var model: TowerModel = SimFixtures.make_model()
	var office: FacilitySim = FacilitySim.from_def(model.catalog.get_def("office"))
	assert_bool(office.has_tenants()).is_true()
	assert_int(office.occupants).is_equal(6)
	assert_int(office.rent_per_quarter).is_equal(5000)
	assert_bool(FacilitySim.from_def(model.catalog.get_def("snack_bar")).is_snack_bar()).is_true()


func test_weights_not_summing_to_one_is_a_validation_error() -> void:
	var d: Dictionary = SimFixtures.config_dict()
	(d["evaluation"] as Dictionary)["w_service"] = 0.5
	var problems: Array[String] = SimConfig.from_dict(d).validate()
	assert_int(problems.size()).is_equal(1)
	assert_str(problems[0]).contains("w_stress + w_service")


func test_missing_key_is_a_validation_error() -> void:
	var d: Dictionary = SimFixtures.config_dict()
	(d["stress"] as Dictionary).erase("wait_rate")
	var problems: Array[String] = SimConfig.from_dict(d).validate()
	assert_array(problems).contains(["missing key 'stress.wait_rate'"])


func test_schedule_that_runs_past_midnight_is_a_validation_error() -> void:
	var d: Dictionary = SimFixtures.config_dict()
	var late: Array = [{"event": "leave", "base": 1400, "span": 60}]
	((d["schedules"] as Dictionary)["office_worker"] as Dictionary)["weekday"] = late
	assert_int(SimConfig.from_dict(d).validate().size()).is_equal(1)


func test_default_schedules_finish_before_midnight() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	for role: String in ["office_worker", "resident"]:
		for weekend: bool in [false, true]:
			for entry: SimConfig.ScheduleEntry in cfg.events_for(role, weekend):
				assert_bool(entry.base + entry.span <= cfg.minutes_per_day).is_true()
