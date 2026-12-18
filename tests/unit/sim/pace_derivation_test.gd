extends GdUnitTestSuite
## Two-clock pace R1: the `pace` block (screen seconds at the default speed) derives the game-time motion
## fields via G. Story type: Logic (BLOCKING). Fixtures only; no production data except the legacy check.

const G: float = 288.0
const K: float = 19.2


func _paced_dict(active: bool = true) -> Dictionary:
	var d: Dictionary = SimFixtures.config_dict()
	var t: Dictionary = d["time"]
	t["real_seconds_per_day"] = 1200
	t["default_speed"] = 4
	d["pace"] = {"active": active, "walk_cells_per_s": 18.75, "climb_s": 1.0,
			"escalator_climb_s": 1.0 / 3.0, "lift_floor_s": 1.0 / 6.0, "lift_express_floor_s": 0.053333333333,
			"door_s": 0.26666666667, "board_s": 1.0 / 15.0, "depart_wait_s": 2.0 / 3.0,
			"depart_wait_peak_s": 4.0 / 3.0}
	return d


func test_g_is_288_for_five_minute_day_at_speed_four() -> void:
	assert_float(SimConfig.game_seconds_per_real_second(1200.0, 1440.0, 4)).is_equal_approx(G, 0.000001)
	assert_float(SimConfig.game_seconds_per_real_second(86400.0, 1440.0, 1)).is_equal(1.0)
	assert_float(SimConfig.game_seconds_per_real_second(0.0, 1440.0, 4)).is_equal(0.0)


func test_sim_config_derives_walk_and_climb() -> void:
	var cfg: SimConfig = SimConfig.from_dict(_paced_dict())
	assert_bool(cfg.pace_active).is_true()
	assert_float(cfg.pace_g).is_equal_approx(G, 0.000001)
	assert_float(cfg.walk_speed).is_equal_approx(3.90625, 0.0001)
	assert_float(cfg.climb_minutes_per_floor).is_equal_approx(4.8, 0.0001)
	assert_float(cfg.escalator_climb_min_floor).is_equal_approx(1.6, 0.0001)
	assert_float(cfg.climb_minutes_per_floor / 0.25).is_equal_approx(K, 0.0001)


func test_lift_config_derives_seconds() -> void:
	var lc: LiftConfig = SimConfig.from_dict(_paced_dict()).lifts
	assert_float(lc.floor_seconds).is_equal_approx(48.0, 0.0001)
	assert_float(lc.express_floor_seconds).is_equal_approx(15.36, 0.001)
	assert_float(lc.door_seconds).is_equal_approx(76.8, 0.001)
	assert_float(lc.board_seconds).is_equal_approx(19.2, 0.001)
	assert_int(lc.default_depart_wait_s).is_equal(192)
	assert_int(lc.peak_depart_wait_s).is_equal(384)
	assert_float(lc.floor_seconds / 2.5).is_equal_approx(K, 0.0001)


func test_inactive_pace_block_leaves_legacy_values() -> void:
	var legacy: SimConfig = SimConfig.from_dict(SimFixtures.config_dict())
	var cfg: SimConfig = SimConfig.from_dict(_paced_dict(false))
	assert_bool(cfg.pace_active).is_false()
	assert_float(cfg.walk_speed).is_equal(legacy.walk_speed)
	assert_float(cfg.climb_minutes_per_floor).is_equal(legacy.climb_minutes_per_floor)
	assert_float(cfg.escalator_climb_min_floor).is_equal(legacy.escalator_climb_min_floor)
	assert_float(cfg.lifts.floor_seconds).is_equal(legacy.lifts.floor_seconds)
	assert_int(cfg.lifts.default_depart_wait_s).is_equal(legacy.lifts.default_depart_wait_s)


func test_file_without_pace_yields_todays_values() -> void:
	var cfg: SimConfig = SimConfig.from_dict(SimFixtures.config_dict())
	assert_bool(cfg.pace_active).is_false()
	assert_float(cfg.walk_speed).is_equal(1.0)  # fixture's own movement.walk_speed, untouched
	assert_float(cfg.climb_minutes_per_floor).is_equal(3.0)


func test_shipping_data_pace_block_active_and_derives_spec_numbers() -> void:
	var cfg: SimConfig = SimConfig.load_from_file("res://assets/data/simulation.json")
	assert_bool(cfg.pace_active).is_true()
	assert_float(cfg.walk_speed).is_equal_approx(3.90625, 0.0001)
	assert_float(cfg.climb_minutes_per_floor).is_equal_approx(4.8, 0.0001)
	assert_float(cfg.lifts.floor_seconds).is_equal_approx(48.0, 0.001)
	assert_float(cfg.lifts.door_seconds).is_equal_approx(76.8, 0.001)
	assert_int(cfg.lifts.step_seconds).is_equal(5)
	assert_int(cfg.default_speed).is_equal(4)


func test_shipping_pace_block_targets_derive_spec_numbers_when_activated() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/simulation.json"))
	var d: Dictionary = parsed as Dictionary
	(d["time"] as Dictionary)["real_seconds_per_day"] = 1200
	(d["time"] as Dictionary)["default_speed"] = 4
	(d["pace"] as Dictionary)["active"] = true
	var cfg: SimConfig = SimConfig.from_dict(d)
	assert_float(cfg.walk_speed).is_equal_approx(3.90625, 0.0001)
	assert_float(cfg.climb_minutes_per_floor).is_equal_approx(4.8, 0.0001)
	assert_float(cfg.lifts.floor_seconds).is_equal_approx(48.0, 0.001)
	assert_float(cfg.lifts.door_seconds).is_equal_approx(76.8, 0.001)
