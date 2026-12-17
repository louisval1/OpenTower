extends GdUnitTestSuite
## Sky lobby crowd and concourse walking (FS1, spec 3.1). Story type: Logic (BLOCKING).


func _sim() -> Simulation:
	var m: TowerModel = SkyFixtures.tower(30)
	SkyFixtures.add_sky_lobbies(m, 30)
	return Simulation.new(m, SkyFixtures.config())


func test_queued_persons_count_only_on_sky_lobby_cells_of_sky_floors() -> void:
	var sim: Simulation = _sim()
	assert_bool(sim.queue_counts_in_crowd(15, 14.0)).is_true()
	assert_bool(sim.queue_counts_in_crowd(30, 20.5)).is_true()
	assert_bool(sim.queue_counts_in_crowd(15, 35.0)).is_false()  # slab beside the lobby run
	assert_bool(sim.queue_counts_in_crowd(14, 14.0)).is_false()
	assert_bool(sim.queue_counts_in_crowd(0, 14.0)).is_false()


func test_excess_example_40_persons_in_one_bucket() -> void:
	var sim: Simulation = _sim()
	var n: int = 0
	for i: int in range(40):
		n = sim.crowd.enter(15, 14.0)
	assert_int(n - sim.config.crowd_comfort).is_equal(34)


func test_comfort_capacity_scales_with_cells() -> void:
	var sim: Simulation = _sim()
	assert_float(sim.sky_comfort_capacity(34)).is_equal_approx(25.5, 0.0001)
	assert_float(sim.sky_comfort_capacity(40)).is_equal_approx(30.0, 0.0001)


func test_concourse_speed_is_3x_between_sky_lobby_cells_only() -> void:
	var sim: Simulation = _sim()
	assert_float(sim.planner.walk_speed_between(15, 13.5, 25.5)).is_equal_approx(3.0, 0.0001)
	assert_float(sim.planner.walk_speed_between(15, 13.5, 40.5)).is_equal_approx(1.0, 0.0001)
	assert_float(sim.planner.walk_speed_between(14, 13.5, 25.5)).is_equal_approx(1.0, 0.0001)
	assert_float(sim.planner.walk_speed_between(0, 13.5, 25.5)).is_equal_approx(1.0, 0.0001)
