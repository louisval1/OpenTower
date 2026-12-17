extends GdUnitTestSuite
## StressModel (F1-F3), ServerPool and CrowdMap. Story type: Logic (BLOCKING).


func _model() -> StressModel:
	return StressModel.new(SimFixtures.make_config())


func test_f2_wait_term_alone() -> void:
	assert_float(_model().trip_stress(6.0, 0.0, 0.0, false)).is_equal_approx(9.0, 0.0001)


func test_f2_long_trip_term_alone() -> void:
	assert_float(_model().trip_stress(0.0, 54.0, 0.0, false)).is_equal_approx(0.4 * 29.0, 0.0001)


func test_f2_crowd_term_alone() -> void:
	assert_float(_model().trip_stress(0.0, 10.0, 2.0, false)).is_equal_approx(1.6, 0.0001)


func test_f2_combined_worked_example_is_22_point_2() -> void:
	assert_float(_model().trip_stress(6.0, 54.0, 2.0, false)).is_equal_approx(22.2, 0.0001)


func test_trip_within_comfort_adds_nothing() -> void:
	assert_float(_model().trip_stress(0.0, 25.0, 0.0, false)).is_equal(0.0)


func test_failed_trip_adds_flat_60_plus_wait_only() -> void:
	assert_float(_model().trip_stress(0.0, 99.0, 9.0, true)).is_equal_approx(60.0, 0.0001)
	assert_float(_model().trip_stress(30.0, 99.0, 9.0, true)).is_equal_approx(105.0, 0.0001)


func test_stress_is_clamped_to_0_100() -> void:
	var model: StressModel = _model()
	assert_float(model.clamp_stress(130.0)).is_equal(100.0)
	assert_float(model.clamp_stress(-4.0)).is_equal(0.0)
	assert_float(model.recover(5.0, 3.0, 600.0)).is_equal(0.0)


func test_recovery_is_lazy_over_elapsed_minutes() -> void:
	# 3 per hour for 4.5 hours
	assert_float(_model().recover(40.0, 3.0, 270.0)).is_equal_approx(26.5, 0.0001)
	assert_float(_model().recover(40.0, 0.5, 120.0)).is_equal_approx(39.0, 0.0001)


func test_tint_buckets() -> void:
	var model: StressModel = _model()
	assert_int(model.tint(29.9)).is_equal(StressModel.Tint.CALM)
	assert_int(model.tint(30.0)).is_equal(StressModel.Tint.UNEASY)
	assert_int(model.tint(59.9)).is_equal(StressModel.Tint.UNEASY)
	assert_int(model.tint(60.0)).is_equal(StressModel.Tint.ANGRY)


func test_stairs_server_seventh_person_waits_one_slot() -> void:
	var pool := ServerPool.new(6)
	for i: int in range(6):
		assert_float(pool.reserve(0.0, 3.0)).is_equal(0.0)
	assert_float(pool.peek_wait(0.0, 3.0)).is_equal(3.0)
	assert_float(pool.reserve(0.0, 3.0)).is_equal(3.0)


func test_server_wait_shrinks_as_time_passes() -> void:
	var pool := ServerPool.new(1)
	pool.reserve(0.0, 10.0)
	assert_float(pool.peek_wait(4.0, 2.0)).is_equal(6.0)
	assert_float(pool.peek_wait(12.0, 2.0)).is_equal(0.0)


func test_queue_beyond_giveup_is_longer_than_30_minutes() -> void:
	var pool := ServerPool.new(6)
	for i: int in range(6 * 11):  # 11 rounds of 3 minutes
		pool.reserve(0.0, 3.0)
	assert_bool(pool.peek_wait(0.0, 3.0) > SimFixtures.make_config().queue_giveup_minutes).is_true()


func test_future_booking_does_not_block_an_earlier_arrival() -> void:
	var pool := ServerPool.new(1)
	pool.reserve(100.0, 3.0)  # someone planned far ahead
	assert_float(pool.peek_wait(10.0, 3.0)).is_equal(0.0)
	assert_float(pool.peek_wait(99.0, 3.0)).is_equal(4.0)  # would overlap the booking at 100-103
	assert_float(pool.peek_wait(98.0, 2.0)).is_equal(0.0)  # fits exactly before it


func test_simulation_gives_up_on_a_stairs_queue_over_30_minutes() -> void:
	var m: TowerModel = SimFixtures.make_tower(1)
	SimFixtures.add_stairs_chain(m, 1)
	m.place("office", Vector2i(30, 1))
	var sim: Simulation = SimFixtures.make_sim(m)
	sim.step_minute()  # apply the edit
	var stairs: TowerModel.Placement = m.placements()[0]
	var pool: ServerPool = sim._stairs_pool(stairs.uid)
	for i: int in range(6 * 20):  # an hour of other people on the stairs from day 1, 08:00
		pool.reserve(1440.0 + 480.0, 3.0)
	SimFixtures.run_to(sim, 1, 1000)
	var fs: FacilityState = sim.facility_state(m.placements()[1].uid)
	assert_int(fs.failed_trips).is_greater_equal(1)
	assert_float(fs.wait_minutes).is_greater_equal(30.0)


func test_crowd_buckets_count_up_and_down_on_leg_events() -> void:
	var crowd := CrowdMap.new(8)
	assert_int(crowd.enter(2, 3.0)).is_equal(1)
	assert_int(crowd.enter(2, 7.9)).is_equal(2)  # same bucket 0
	assert_int(crowd.enter(2, 8.0)).is_equal(1)  # bucket 1
	assert_int(crowd.enter(3, 3.0)).is_equal(1)  # other floor
	assert_int(crowd.count_at(2, 5.0)).is_equal(2)
	assert_int(crowd.leave(2, 3.0)).is_equal(1)
	assert_int(crowd.leave(2, 3.0)).is_equal(0)
	assert_int(crowd.total()).is_equal(2)
	assert_int(crowd.leave(9, 1.0)).is_equal(0)  # never below zero


func test_crowd_excess_counts_only_above_comfort() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	var crowd := CrowdMap.new(cfg.crowd_bucket_cells)
	var excess: Array[int] = []
	for i: int in range(8):
		excess.append(maxi(0, crowd.enter(1, 2.0) - cfg.crowd_comfort))
	assert_array(excess).is_equal([0, 0, 0, 0, 0, 0, 1, 2])
