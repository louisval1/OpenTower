extends GdUnitTestSuite
## Regression (balance run 013): sky lobbies are structure cells with no Placement, so the tier V
## `build: sky_lobby` requirement and the Landmark sky_lobbies count must read the structure map.
## Built through the real TowerModel.place_sky_run path. Story type: Logic (BLOCKING).

const R := TowerModel.Result


func _sim(m: TowerModel) -> Simulation:
	return Simulation.new(m, SimFixtures.make_config(), PrestigeConfig.load_from_file())


func _met(sim: Simulation) -> Dictionary:
	return sim._build_met_map(sim.prestige.row_for(5))


func test_no_sky_lobby_means_zero_and_unmet() -> void:
	var m: TowerModel = SkyFixtures.tower(30)
	var sim: Simulation = _sim(m)
	assert_int(sim.sky_lobby_count()).is_equal(0)
	assert_bool(bool(_met(sim)["sky_lobby"])).is_false()


func test_one_real_run_meets_tier_v_requirement_and_counts_once() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	assert_int(m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15))).is_equal(R.OK)
	var sim: Simulation = _sim(m)
	assert_int(m.placements().size()).is_equal(0)  # no Placement: the bug's precondition
	assert_int(sim.sky_lobby_count()).is_equal(1)
	assert_bool(bool(_met(sim)["sky_lobby"])).is_true()


func test_runs_on_two_floors_count_two() -> void:
	var m: TowerModel = SkyFixtures.tower(30)
	SkyFixtures.add_sky_lobbies(m, 30)
	assert_int(_sim(m).sky_lobby_count()).is_equal(2)


func test_three_floors_reach_the_landmark_count() -> void:
	var m: TowerModel = SkyFixtures.tower(45)
	SkyFixtures.add_sky_lobbies(m, 45)
	var sim: Simulation = _sim(m)
	assert_int(sim.sky_lobby_count()).is_equal(3)
	assert_bool(sim.sky_lobby_count() >= sim.prestige.landmark_sky_lobbies).is_true()


func test_two_runs_on_one_floor_separated_by_a_gap_count_two() -> void:
	var m: TowerModel = SkyFixtures.tower(15)  # slab spans x 10..39
	assert_int(m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15, 10, 30))).is_equal(R.OK)
	assert_int(m.bulldoze_many([Vector2i(22, 15), Vector2i(23, 15)] as Array[Vector2i])).is_equal(2)
	assert_int(_sim(m).sky_lobby_count()).is_equal(2)


func test_adjacent_run_extends_instead_of_adding() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	assert_int(m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15, 10, 20))).is_equal(R.OK)
	assert_int(m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15, 20, 20))).is_equal(R.OK)  # overlaps, extends
	assert_int(_sim(m).sky_lobby_count()).is_equal(1)


func test_bulldozing_a_middle_cell_splits_the_run_into_two() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15))
	assert_int(m.bulldoze(Vector2i(20, 15))).is_equal(R.OK)
	assert_str(m.structure_at(Vector2i(20, 15))).is_not_equal("sky_lobby")
	assert_int(_sim(m).sky_lobby_count()).is_equal(2)


func test_demolishing_every_cell_returns_to_zero_and_unmet() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15))
	m.bulldoze_many(SkyFixtures.run_cells(15))
	var sim: Simulation = _sim(m)
	assert_int(sim.sky_lobby_count()).is_equal(0)
	assert_bool(bool(_met(sim)["sky_lobby"])).is_false()


func test_undo_of_the_run_removes_the_count() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15))
	assert_bool(m.undo()).is_true()
	assert_int(_sim(m).sky_lobby_count()).is_equal(0)


func test_save_load_round_trip_keeps_the_count() -> void:
	var m: TowerModel = SkyFixtures.tower(30)
	SkyFixtures.add_sky_lobbies(m, 30)
	var m2: TowerModel = SkyFixtures.tower(1)
	assert_bool(m2.load_dict(m.to_dict())).is_true()
	assert_int(m2.sky_lobby_run_count()).is_equal(2)
	assert_int(_sim(m2).sky_lobby_count()).is_equal(2)
