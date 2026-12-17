extends GdUnitTestSuite
## Sky lobby placement: sky floors only, min run 20, slab conversion, cost per cell, tier lock, activity.
## Story type: Logic (BLOCKING).

const R := TowerModel.Result


func test_floors_15_and_30_accept_and_14_16_are_bad_floor() -> void:
	var m: TowerModel = SkyFixtures.tower(30)
	assert_int(m.check_place_sky_run("sky_lobby", SkyFixtures.run_cells(15))).is_equal(R.OK)
	assert_int(m.check_place_sky_run("sky_lobby", SkyFixtures.run_cells(30))).is_equal(R.OK)
	for f: int in [14, 16, 1, 29]:
		assert_int(m.check_place_sky_run("sky_lobby", SkyFixtures.run_cells(f))).is_equal(R.BAD_FLOOR)
	assert_int(m.check_place("sky_lobby", Vector2i(12, 14))).is_equal(R.BAD_FLOOR)


func test_width_19_is_too_narrow_and_20_is_ok() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	assert_int(m.check_place_sky_run("sky_lobby", SkyFixtures.run_cells(15, 12, 19))).is_equal(R.TOO_NARROW)
	assert_int(m.place_many("sky_lobby", SkyFixtures.run_cells(15, 12, 19))).is_equal(0)
	assert_int(m.check_place_sky_run("sky_lobby", SkyFixtures.run_cells(15, 12, 20))).is_equal(R.OK)


func test_slab_conversion_refunds_slab_in_full() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	var before: int = m.funds
	assert_int(m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15))).is_equal(R.OK)
	assert_int(before - m.funds).is_equal(20 * (400 - 150))
	assert_str(m.structure_at(Vector2i(12, 15))).is_equal("sky_lobby")


func test_cost_is_400_per_cell_on_empty_cells() -> void:
	var m: TowerModel = SkyFixtures.tower(14)
	var before: int = m.funds
	assert_int(m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15))).is_equal(R.OK)
	assert_int(before - m.funds).is_equal(20 * 400)


func test_undo_restores_the_slab_and_funds() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	var before: int = m.funds
	m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15))
	assert_bool(m.undo()).is_true()
	assert_int(m.funds).is_equal(before)
	assert_str(m.structure_at(Vector2i(12, 15))).is_equal("floor")


func test_no_support_no_funds_and_locked() -> void:
	var m: TowerModel = SkyFixtures.tower(13)
	assert_int(m.check_place_sky_run("sky_lobby", SkyFixtures.run_cells(15))).is_equal(R.NO_SUPPORT)
	var poor: TowerModel = SkyFixtures.tower(14)
	poor.funds = 7999
	assert_int(poor.check_place_sky_run("sky_lobby", SkyFixtures.run_cells(15))).is_equal(R.NO_FUNDS)
	var low: TowerModel = SkyFixtures.tower(15)
	low.tier = 2
	assert_int(low.check_place_sky_run("sky_lobby", SkyFixtures.run_cells(15))).is_equal(R.LOCKED)


func test_occupied_slab_cell_is_not_converted() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	assert_int(m.place("office", Vector2i(20, 15))).is_equal(R.OK)
	assert_int(m.check_place_sky_run("sky_lobby", SkyFixtures.run_cells(15))).is_equal(R.OCCUPIED)


func test_bulldoze_refunds_half() -> void:
	var m: TowerModel = SkyFixtures.tower(15)
	m.place_sky_run("sky_lobby", SkyFixtures.run_cells(15))
	var before: int = m.funds
	assert_int(m.bulldoze(Vector2i(31, 15))).is_equal(R.OK)
	assert_int(m.funds - before).is_equal(200)


func test_sky_lobby_active_needs_a_serving_shaft() -> void:
	var m: TowerModel = SkyFixtures.tower(30)
	SkyFixtures.add_sky_lobbies(m, 15)
	var planner := RoutePlanner.new(m, SkyFixtures.config())
	assert_bool(planner.sky_lobby_active()).is_false()
	SkyFixtures.add_zone_shaft(m, 0)
	assert_bool(planner.sky_lobby_active()).is_true()
