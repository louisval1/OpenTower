extends GdUnitTestSuite
## RoutePlanner: reachability, stairs limit, gaps, cheapest route, cache. Story type: Logic (BLOCKING).

const STREET := RoutePlanner.STREET


func _planner(m: TowerModel) -> RoutePlanner:
	return RoutePlanner.new(m, SimFixtures.make_config())


## Tower with floors up to `top` and a zigzag stairs chain linking floors 0..chain.
func _chain(top: int, chain: int) -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(top)
	SimFixtures.add_stairs_chain(m, chain)
	return m


func _office_on(m: TowerModel, floor_index: int, x: int = 30) -> TowerModel.Placement:
	assert_int(m.place("office", Vector2i(x, floor_index))).is_equal(TowerModel.Result.OK)
	return m.placement_at(Vector2i(x, floor_index))


func test_floor_4_is_reachable_and_floor_5_is_not() -> void:
	var m: TowerModel = _chain(8, 7)
	var f4: TowerModel.Placement = _office_on(m, 4)
	var f5: TowerModel.Placement = _office_on(m, 5)
	var planner: RoutePlanner = _planner(m)
	assert_bool(planner.is_reachable_from_street(f4)).is_true()
	assert_int(planner.plan_from_street(f4).stair_floors).is_equal(4)
	assert_bool(planner.is_reachable_from_street(f5)).is_false()


func test_ground_floor_destination_needs_no_stairs() -> void:
	var m: TowerModel = SimFixtures.make_tower(0)
	m.place("snack_bar", Vector2i(30, 0))
	var r: RoutePlanner.Route = _planner(m).plan_from_street(m.placements()[0])
	assert_bool(r.ok).is_true()
	assert_int(r.stair_floors).is_equal(0)
	assert_float(r.minutes).is_equal(0.0)


func test_chained_stairs_sum_floors_and_minutes() -> void:
	var m: TowerModel = _chain(3, 3)
	var office: TowerModel.Placement = _office_on(m, 3)
	var r: RoutePlanner.Route = _planner(m).plan_from_street(office)
	assert_bool(r.ok).is_true()
	assert_int(r.stair_floors).is_equal(3)
	var climbs: int = 0
	for leg: RoutePlanner.Leg in r.legs:
		if leg.kind == RoutePlanner.Leg.Kind.CLIMB:
			climbs += 1
	assert_int(climbs).is_equal(3)
	# walking: floor 1 and 3 hops of 3 cells, then floor 3 from 13.5 to the office anchor 32.0
	assert_float(r.minutes).is_equal_approx(3 * 3.0 + r.distance_cells, 0.0001)


func test_stairs_limit_counts_floors_per_trip() -> void:
	var m: TowerModel = _chain(8, 7)
	var office: TowerModel.Placement = _office_on(m, 3)
	assert_int(m.place("snack_bar", Vector2i(30, 7))).is_equal(TowerModel.Result.OK)
	var bar: TowerModel.Placement = m.placement_at(Vector2i(30, 7))
	var planner: RoutePlanner = _planner(m)
	var r: RoutePlanner.Route = planner.plan(3, RoutePlanner.anchor_x(office), 7, RoutePlanner.anchor_x(bar))
	assert_bool(r.ok).is_true()
	assert_int(r.stair_floors).is_equal(4)
	# one more floor than the limit allows
	assert_bool(planner.plan(2, 20.0, 7, RoutePlanner.anchor_x(bar)).ok).is_false()


func test_gap_in_a_floor_breaks_the_walk() -> void:
	var m: TowerModel = _chain(1, 1)
	var office: TowerModel.Placement = _office_on(m, 1)
	var planner: RoutePlanner = _planner(m)
	assert_bool(planner.is_reachable_from_street(office)).is_true()
	# Bulldoze a floor cell between the stairs and the office (nothing is built on it).
	assert_int(m.bulldoze(Vector2i(22, 1))).is_equal(TowerModel.Result.OK)
	assert_bool(planner.is_reachable_from_street(office)).is_false()


func test_picks_the_cheaper_of_two_stairs() -> void:
	var m: TowerModel = SimFixtures.make_tower(1)
	m.place("stairs", Vector2i(12, 0))  # anchor 13.5, far from the office
	m.place("stairs", Vector2i(26, 0))  # anchor 27.5, close
	var office: TowerModel.Placement = _office_on(m, 1, 30)  # anchor 32.0
	var r: RoutePlanner.Route = _planner(m).plan_from_street(office)
	assert_bool(r.ok).is_true()
	assert_float(r.minutes).is_equal_approx(3.0 + 4.5, 0.0001)
	assert_float(r.legs[0].x0).is_equal_approx(27.5, 0.0001)


func test_cache_returns_same_route_until_version_changes() -> void:
	var m: TowerModel = _chain(1, 1)
	var office: TowerModel.Placement = _office_on(m, 1)
	var planner: RoutePlanner = _planner(m)
	var first: RoutePlanner.Route = planner.plan_from_street(office)
	assert_object(planner.plan_from_street(office)).is_same(first)
	assert_int(planner.cache_size()).is_equal(1)
	var v: int = m.version
	m.place("kiosk", Vector2i(36, 1))
	assert_int(m.version).is_not_equal(v)
	var second: RoutePlanner.Route = planner.plan_from_street(office)
	assert_object(second).is_not_same(first)
	assert_int(planner.cache_size()).is_equal(1)


func test_bulldozed_stairs_make_the_route_fail() -> void:
	var m: TowerModel = _chain(1, 1)
	var office: TowerModel.Placement = _office_on(m, 1)
	var planner: RoutePlanner = _planner(m)
	assert_bool(planner.is_reachable_from_street(office)).is_true()
	m.bulldoze(Vector2i(12, 0))
	assert_bool(planner.is_reachable_from_street(office)).is_false()


func test_f1_worked_example_is_13_and_a_half_minutes() -> void:
	var model := StressModel.new(SimFixtures.make_config())
	# ground walk 0, three floors of stairs, 4.5 cells on floor 3, no wait
	assert_float(model.trip_minutes(4.5, 3, 0.0)).is_equal_approx(13.5, 0.0001)


func test_street_entry_uses_nearest_lobby_cell() -> void:
	var m: TowerModel = SimFixtures.make_tower(1)
	m.place("stairs", Vector2i(12, 0))
	var office: TowerModel.Placement = _office_on(m, 1)
	var r: RoutePlanner.Route = _planner(m).plan(STREET, 0.0, 1, RoutePlanner.anchor_x(office))
	assert_bool(r.ok).is_true()
	assert_int(r.start_floor).is_equal(0)
	assert_float(r.start_x).is_equal_approx(13.5, 0.0001)  # stairs anchor sits on a lobby cell: no lobby walk
