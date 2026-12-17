extends GdUnitTestSuite
## SimClock: speeds, days, quarters, frame cap and step-slicing independence. Story type: Logic (BLOCKING).


func _clock() -> SimClock:
	return SimClock.new(SimFixtures.make_config())


func test_speeds_give_expected_minutes_per_real_second() -> void:
	var clock: SimClock = _clock()
	var expected: Dictionary = {0: 0.0, 1: 1.0, 3: 3.0, 10: 10.0, 30: 30.0}
	for speed: int in expected:
		assert_bool(clock.set_speed(speed)).is_true()
		assert_float(clock.minutes_per_real_second()).is_equal(expected[speed])


func test_unknown_speed_is_rejected() -> void:
	var clock: SimClock = _clock()
	assert_bool(clock.set_speed(7)).is_false()
	assert_int(clock.speed).is_equal(1)


func test_1440_real_seconds_at_1x_is_one_day() -> void:
	var clock: SimClock = _clock()
	var steps: int = 0
	for i: int in range(1440):
		steps += clock.advance(1.0)
	assert_int(steps).is_equal(1440)


func test_pause_never_steps() -> void:
	var clock: SimClock = _clock()
	clock.set_speed(0)
	assert_int(clock.advance(10.0)).is_equal(0)


func test_game_starts_at_0600_day_0() -> void:
	var clock: SimClock = _clock()
	assert_int(clock.day()).is_equal(0)
	assert_int(clock.minute_of_day()).is_equal(360)
	assert_str(clock.time_text()).is_equal("Day 0  06:00")


func test_day_3_is_the_weekend_day() -> void:
	var clock: SimClock = _clock()
	var weekend_days: Array[int] = []
	for d: int in range(8):
		clock.minute = d * 1440
		if clock.is_weekend():
			weekend_days.append(d)
	assert_array(weekend_days).is_equal([3, 7])


func test_quarter_boundary_fires_exactly_once_at_day_4_and_8() -> void:
	var clock: SimClock = _clock()
	var boundaries: Array[int] = []
	while clock.minute < 9 * 1440:
		if clock.step():
			boundaries.append(clock.minute)
	assert_array(boundaries).is_equal([4 * 1440, 8 * 1440])


func test_first_quarter_is_three_and_three_quarter_days() -> void:
	var clock: SimClock = _clock()
	var steps: int = 0
	while not clock.step():
		steps += 1
	assert_int(steps + 1).is_equal(5400)  # 3.75 days


func test_frame_spike_is_capped_and_surplus_discarded() -> void:
	var clock: SimClock = _clock()
	clock.set_speed(10)
	assert_int(clock.advance(100.0)).is_equal(240)
	assert_int(clock.advance(0.0)).is_equal(0)


func test_same_state_after_three_days_at_1x_and_in_10x_slices() -> void:
	var slow: Simulation = _tower_sim()
	var fast: Simulation = _tower_sim()
	fast.set_speed(10)
	while slow.clock.minute < 3 * 1440 + 360:
		slow.advance(0.1)
	while fast.clock.minute < 3 * 1440 + 360:
		fast.advance(0.12)
	while slow.clock.minute < fast.clock.minute:
		slow.step_minute()
	while fast.clock.minute < slow.clock.minute:
		fast.step_minute()
	assert_str(_signature(fast)).is_equal(_signature(slow))


func _tower_sim() -> Simulation:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	m.place("office", Vector2i(20, 2))
	m.place("apartment", Vector2i(26, 1))
	m.place("snack_bar", Vector2i(30, 0))
	return SimFixtures.make_sim(m)


func _signature(sim: Simulation) -> String:
	var stress_sum: float = 0.0
	for uid: int in sim.person_ids():
		stress_sum += sim.person(uid).stress
	return "%d|%d|%d|%.4f" % [sim.clock.minute, sim.model.funds, sim.population(), stress_sum]


func test_speed_table_is_data_driven_with_30x() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	assert_array(cfg.speeds).is_equal([0, 1, 3, 10, 30])
	assert_float(cfg.real_seconds_per_day).is_equal(1440.0)


func test_1x_is_one_game_minute_per_real_second() -> void:
	var clock: SimClock = _clock()
	assert_float(clock.minutes_per_real_second()).is_equal(1.0)
	assert_int(clock.advance(1.0)).is_equal(1)


func test_30x_frame_step_cap_is_not_hit_at_60fps() -> void:
	var clock: SimClock = _clock()
	clock.set_speed(30)
	assert_float(clock.minutes_per_real_second()).is_equal(30.0)
	assert_int(clock.advance(1.0 / 60.0)).is_less_equal(1)
