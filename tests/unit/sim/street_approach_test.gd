extends GdUnitTestSuite
## Street approach: arrivals start `street_approach_cells` outside the lot edge and walk to the lobby;
## departures walk out the same way. Story type: Logic (BLOCKING). Journey staging (move diag, c).


func _cfg(approach: int) -> SimConfig:
	var d: Dictionary = SimFixtures.config_dict()
	(d["movement"] as Dictionary)["street_approach_cells"] = approach
	return SimConfig.from_dict(d)


func _office(m: TowerModel) -> TowerModel.Placement:
	for p: TowerModel.Placement in m.placements():
		if p.def_id == "office":
			return p
	return null


func _tower() -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	m.place("office", Vector2i(20, 1))
	return m


func test_default_has_no_approach() -> void:
	assert_int(SimFixtures.make_config().street_approach_cells).is_equal(0)


func test_arrival_starts_outside_the_lot_edge() -> void:
	var m: TowerModel = _tower()
	var r: RoutePlanner.Route = RoutePlanner.new(m, _cfg(8)).plan_from_street(_office(m))
	assert_bool(r.ok).is_true()
	assert_float(r.start_x).is_equal(-8.0)
	assert_float(r.legs[0].x0).is_equal(-8.0)
	assert_float(r.legs[0].x1).is_equal_approx(13.5, 8.0)


func test_approach_adds_walking_minutes() -> void:
	var m: TowerModel = _tower()
	var base: RoutePlanner.Route = RoutePlanner.new(m, _cfg(0)).plan_from_street(_office(m))
	var far: RoutePlanner.Route = RoutePlanner.new(m, _cfg(8)).plan_from_street(_office(m))
	assert_float(far.minutes - base.minutes).is_greater(0.0)
	assert_float(far.distance_cells).is_greater(base.distance_cells)


func test_departure_walks_out_to_the_off_lot_point() -> void:
	var m: TowerModel = _tower()
	var o: TowerModel.Placement = _office(m)
	var r: RoutePlanner.Route = RoutePlanner.new(m, _cfg(8)).plan(o.cell.y, 21.0, RoutePlanner.STREET, 0.0)
	assert_bool(r.ok).is_true()
	assert_float(r.end_x).is_equal(-8.0)


func test_walk_ok_ignores_outside_cells_but_not_gaps_inside_the_lot() -> void:
	var planner := RoutePlanner.new(_tower(), _cfg(8))
	assert_bool(planner.walk_ok(0, -8.0, -1.0)).is_true()
	assert_bool(planner.walk_ok(0, 12.0, 20.0)).is_true()
	assert_bool(planner.walk_ok(0, -8.0, 12.0)).is_false()  # cells 0..9 are inside the lot, no lobby
