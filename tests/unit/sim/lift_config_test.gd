extends GdUnitTestSuite
## LiftConfig loading, time blocks, step conversion. Story type: Logic (BLOCKING).


func test_defaults_load_and_validate() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	assert_array(cfg.validate()).is_empty()
	assert_bool(cfg.lifts.loaded).is_true()
	assert_int(cfg.lifts.car_capacity).is_equal(10)
	assert_int(cfg.lifts.steps_per_minute()).is_equal(12)
	assert_int(cfg.lifts.lift_giveup_minutes).is_equal(30)
	assert_int(cfg.lifts.blocks.size()).is_equal(5)


func test_shipping_data_loads_and_validates() -> void:
	var cfg: SimConfig = SimConfig.load_from_file("res://assets/data/simulation.json")
	assert_array(cfg.validate()).is_empty()
	assert_int(cfg.lifts.car_capacity).is_equal(13)
	var cat: FacilityCatalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var def: FacilityDef = cat.get_def("lift")
	assert_bool(def.is_shaft()).is_true()
	assert_int(def.width).is_equal(4)
	assert_int(def.floors_min).is_equal(2)
	assert_int(def.floors_max).is_equal(30)
	assert_int(FacilitySim.from_def(def).car_cost).is_equal(8000)


func test_config_without_lifts_section_is_still_valid() -> void:
	var d: Dictionary = SimFixtures.config_dict()
	d.erase("lifts")
	var cfg: SimConfig = SimConfig.from_dict(d)
	assert_array(cfg.validate()).is_empty()
	assert_bool(cfg.lifts.loaded).is_false()


func test_blocks_cover_every_minute_of_both_day_types_once() -> void:
	var cfg: LiftConfig = SimFixtures.make_config().lifts
	for weekend: bool in [false, true]:
		for m: int in range(1440):
			assert_object(cfg.block_for(m, weekend)).is_not_null()
	assert_array(cfg.validate(1440)).is_empty()


func test_gap_or_overlap_is_reported() -> void:
	var d: Dictionary = SimFixtures.config_dict()
	((d["lifts"] as Dictionary)["blocks"] as Array)[1]["from"] = 700
	assert_array(SimFixtures.make_config().lifts.validate(1440)).is_empty()
	assert_array(SimConfig.from_dict(d).validate()).is_not_empty()
	var d2: Dictionary = SimFixtures.config_dict()
	((d2["lifts"] as Dictionary)["blocks"] as Array)[1]["from"] = 500
	assert_array(SimConfig.from_dict(d2).validate()).is_not_empty()


func test_mode_lookup_with_midnight_wrap_and_weekend() -> void:
	var cfg: LiftConfig = SimFixtures.make_config().lifts
	assert_str(cfg.mode_for(360, false)).is_equal("up_peak")
	assert_str(cfg.mode_for(359, false)).is_equal("normal")
	assert_str(cfg.mode_for(0, false)).is_equal("normal")
	assert_str(cfg.mode_for(1139, false)).is_equal("down_peak")
	assert_str(cfg.mode_for(1140, false)).is_equal("normal")
	assert_str(cfg.mode_for(1439, false)).is_equal("normal")
	assert_str(cfg.mode_for(400, true)).is_equal("normal")
	assert_str(cfg.block_for(100, false).id).is_equal("weekday_night")
	assert_str(cfg.block_for(100, true).id).is_equal("weekend")


func test_seconds_to_steps_rounds_up() -> void:
	var cfg: LiftConfig = SimFixtures.make_config().lifts
	assert_int(cfg.seconds_to_steps(0)).is_equal(0)
	assert_int(cfg.seconds_to_steps(5)).is_equal(1)
	assert_int(cfg.seconds_to_steps(10)).is_equal(2)
	assert_int(cfg.seconds_to_steps(11)).is_equal(3)
	assert_int(cfg.seconds_to_steps(60)).is_equal(12)
