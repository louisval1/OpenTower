extends GdUnitTestSuite
## EV1 daily chance and the hashed roll (spec m6 3.1, 4). Story type: Logic (BLOCKING).


func _dir() -> EventDirector:
	var cfg: EventConfig = EventConfig.load_default()
	return EventDirector.new(cfg, 20261217, EventDirector.configured_days_per_quarter(), ProblemFeed.new(), EventLog.new())


func test_data_file_is_valid() -> void:
	var cfg: EventConfig = EventConfig.load_default()
	assert_array(cfg.validate()).is_empty()
	assert_int(cfg.grace_quarters).is_equal(4)
	assert_int(cfg.funds_floor).is_equal(-50000)
	assert_int(cfg.ev_int("fire", "brigade_cost")).is_equal(20000)
	assert_array(cfg.rolled).is_equal(["fire", "security_scare", "power_cut"])


func test_ev1_worked_example_threshold_534() -> void:
	var d: EventDirector = _dir()
	var p: float = d.daily_chance("fire", 168.0, 3)
	# 0.026708 was the worked example at a 4-day quarter; the real quarter is 2 days, so the daily chance doubles.
	assert_int(d.days_per_quarter).is_equal(2)
	assert_float(p).is_equal_approx(0.053416, 0.00001)
	assert_int(d.threshold(p)).is_equal(534)


func test_same_hash_twice_and_days_differ() -> void:
	var d: EventDirector = _dir()
	var a: Array[bool] = []
	var b: Array[bool] = []
	for day: int in range(0, 400):
		a.append(d.roll_hit("fire", day, 0.3))
		b.append(d.roll_hit("fire", day, 0.3))
	assert_array(a).is_equal(b)
	assert_bool(a.has(true) and a.has(false)).is_true()


func test_scale_zero_gives_no_hits() -> void:
	var d: EventDirector = _dir()
	d.config.event_rate_scale = 0.0
	assert_float(d.daily_chance("fire", 5000.0, 9)).is_equal(0.0)
	for day: int in range(0, 200):
		assert_bool(d.roll_hit("fire", day, d.daily_chance("fire", 5000.0, 9))).is_false()


func test_chance_clamped_to_p_day_max() -> void:
	var d: EventDirector = _dir()
	d.config.event_rate_scale = 3.0
	(d.config.events["fire"] as Dictionary)["rate_q"] = 0.5
	assert_float(d.daily_chance("fire", 99999.0, 9)).is_equal(0.10)


func test_ramp_half_then_full() -> void:
	var d: EventDirector = _dir()
	var base: float = d.daily_chance("fire", 1200.0, 2)
	assert_float(d.daily_chance("fire", 1200.0, 0)).is_equal_approx(base * 0.5, 0.000001)
	assert_float(d.daily_chance("fire", 1200.0, 1)).is_equal_approx(base * 0.75, 0.000001)
	assert_float(d.daily_chance("fire", 1200.0, 5)).is_equal_approx(base, 0.000001)


func test_roll_uses_slot_11_and_type_index_only() -> void:
	var d: EventDirector = _dir()
	for day: int in range(0, 60):
		for t: String in d.config.rolled:
			var h: int = SimHash.hash_range(d.seed_value, d.type_index(t), day, 11, 10000)
			assert_bool(d.roll_hit(t, day, 0.5)).is_equal(h < 5000)


func test_director_source_uses_no_engine_rng() -> void:
	var src: String = FileAccess.get_file_as_string("res://src/sim/event_director.gd")
	for banned: String in ["randi", "randf", "RandomNumberGenerator", "Time."]:
		assert_bool(src.contains(banned)).is_false()
