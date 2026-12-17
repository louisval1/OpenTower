extends GdUnitTestSuite
## FN2 effects: stress, rent factor, sale price, visit factor, clamps, tag, bulldoze (spec m5 3.8). Story type: Logic.


func test_fn2_worked_example() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var ids: Dictionary = NeighbourFixtures.worked_example(m)
	var sim: Simulation = NeighbourFixtures.sim(m)
	var apt: int = ids["apt"] as int
	var dl: Vector2 = sim.neighbour_dl(apt)
	assert_float(dl.x).is_equal_approx(2.5, 0.0001)
	assert_float(dl.y).is_equal_approx(0.5, 0.0001)
	assert_float(sim.neighbours.stress_day(dl.x, dl.y, 480)).is_equal_approx(16.1, 0.05)
	assert_float(sim.rent_mult_n(apt)).is_equal_approx(0.915, 0.0001)
	assert_int(roundi(42000.0 * sim.rent_mult_n(apt))).is_equal(38430)


func test_clamps_and_exposure_cap() -> void:
	var n: NeighbourModel = NeighbourModel.load_default()
	assert_float(n.rent_mult(3.0, 0.0)).is_equal(0.88)
	assert_float(n.rent_mult(0.0, 2.0)).is_equal(1.06)
	assert_float(n.visit_mult(3.0, 0.0)).is_equal(0.70)
	assert_float(n.visit_mult(0.0, 2.0)).is_equal(1.16)
	assert_float(n.stress_day(3.0, 0.0, 9999)).is_equal_approx(21.6, 0.0001)
	assert_float(n.stress_day(0.0, 2.0, 480)).is_equal_approx(-7.68, 0.0001)
	assert_float(n.stress_day(0.0, 2.0, 240)).is_equal_approx(-3.84, 0.0001)


func test_sale_price_uses_neighbour_factor_at_move_in() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var ids: Dictionary = NeighbourFixtures.worked_example(m)
	var sim: Simulation = NeighbourFixtures.sim(m)
	sim.tier_state.current = 3
	var before: int = m.funds
	SimFixtures.run_to(sim, 1, sim.config.tenant_check_minute + 1)
	assert_bool(sim.facility_state(ids["apt"] as int).sold).is_true()
	assert_int(m.funds - before).is_equal(38430)
	assert_int(sim.settlement.current.apartment_sales).is_equal(38430)


func test_sale_price_unchanged_before_tier_three() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var ids: Dictionary = NeighbourFixtures.worked_example(m)
	m.tier = 2
	var sim: Simulation = NeighbourFixtures.sim(m)
	var before: int = m.funds
	SimFixtures.run_to(sim, 1, sim.config.tenant_check_minute + 1)
	assert_int(m.funds - before).is_equal(42000)
	assert_int(sim.settlement.current.apartment_sales).is_equal(42000)
	assert_array(sim.neighbour_dislikes(ids["apt"] as int)).is_empty()


func test_stress_delta_tagged_neighbour_and_applied_daily() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var ids: Dictionary = NeighbourFixtures.worked_example(m)
	var sim: Simulation = NeighbourFixtures.sim(m)
	SimFixtures.run_to(sim, 1, sim.config.tenant_check_minute + 1)
	var resident: Person = sim.person(sim.facility_state(ids["apt"] as int).tenants[0])
	var before: float = sim.current_stress(resident, float(sim.clock.minute))
	SimFixtures.run_to(sim, 2, 1)  # midnight roll applies dS_day to residents
	assert_float(sim.person(resident.uid).stress).is_greater(before + 10.0)


func test_apply_stress_delta_clamps() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var ids: Dictionary = NeighbourFixtures.worked_example(m)
	var sim: Simulation = NeighbourFixtures.sim(m)
	SimFixtures.run_to(sim, 1, sim.config.tenant_check_minute + 1)
	var p: Person = sim.person(sim.facility_state(ids["office"] as int).tenants[0])
	sim.apply_stress_delta(p, -500.0, "rent")
	assert_float(p.stress).is_equal(0.0)
	sim.apply_stress_delta(p, 500.0, "neighbour")
	assert_float(p.stress).is_equal(100.0)


func test_bulldoze_updates_neighbours() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var ids: Dictionary = NeighbourFixtures.worked_example(m)
	var sim: Simulation = NeighbourFixtures.sim(m)
	var apt: int = ids["apt"] as int
	assert_float(sim.neighbour_dl(apt).x).is_equal_approx(2.5, 0.0001)
	m.bulldoze(Vector2i(30, 2))  # the bistro
	assert_float(sim.neighbour_dl(apt).x).is_equal_approx(1.0, 0.0001)
	assert_array(sim.neighbour_dislikes(apt)).is_equal([ids["office"] as int])


func test_cached_index_equals_fresh_rebuild() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var ids: Dictionary = NeighbourFixtures.worked_example(m)
	var a: Simulation = NeighbourFixtures.sim(m)
	m.bulldoze(Vector2i(64, 1))  # clinic
	var cached: Vector2 = a.neighbour_dl(ids["apt"] as int)
	var fresh: Vector2 = NeighbourFixtures.sim(m).neighbour_dl(ids["apt"] as int)
	assert_vector(cached).is_equal(fresh)


func test_visit_demand_uses_neighbour_factor() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var plant: int = NeighbourFixtures.put(m, "recycling_plant", 56, 1)
	var bistro: int = NeighbourFixtures.put(m, "bistro", 30, 1)
	var sim: Simulation = NeighbourFixtures.sim(m)
	assert_float(sim.neighbour_dl(bistro).x).is_equal(2.0)
	assert_float(sim.visit_mult_n(bistro)).is_equal_approx(0.8, 0.0001)
	assert_array(sim.neighbour_dislikes(bistro)).is_equal([plant])
