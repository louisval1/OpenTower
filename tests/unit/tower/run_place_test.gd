extends GdUnitTestSuite
## TowerModel.place_run / check_place_run / preview_run for stairs and lifts, stairs stacking, save migration,
## and routing over a 3-floor stairs stack. Story type: Logic (BLOCKING).

const R := TowerModel.Result
const X: int = SimFixtures.STAIRS_EVEN_X
const LIFT_X: int = 20


func _tower(top: int = 8, funds: int = SimFixtures.START_FUNDS) -> TowerModel:
	return SimFixtures.make_tower(top, funds)


func test_stairs_run_builds_one_continuous_stack() -> void:
	var m: TowerModel = _tower()
	assert_int(m.place_run("stairs", Vector2i(X, 0), 4)).is_equal(R.OK)
	assert_int(m.placements().size()).is_equal(1)
	var p: TowerModel.Placement = m.placement_at(Vector2i(X, 2))
	assert_int(p.cell.y).is_equal(0)
	assert_int(p.floors_tall).is_equal(5)


func test_stairs_run_cost_is_per_floor() -> void:
	var m: TowerModel = _tower()
	var before: int = m.funds
	assert_int(m.run_cost("stairs", Vector2i(X, 0), 4)).is_equal(5 * 2500)
	m.place_run("stairs", Vector2i(X, 0), 4)
	assert_int(before - m.funds).is_equal(5 * 2500)


func test_run_is_one_undo_entry() -> void:
	var m: TowerModel = _tower()
	var before: int = m.funds
	m.place_run("stairs", Vector2i(X, 0), 3)
	assert_bool(m.undo()).is_true()
	assert_int(m.placements().size()).is_equal(0)
	assert_int(m.funds).is_equal(before)


func test_extend_one_floor_at_a_time_without_staggering() -> void:
	var m: TowerModel = _tower()
	assert_int(m.place("stairs", Vector2i(X, 0))).is_equal(R.OK)
	assert_int(m.place("stairs", Vector2i(X, 2))).is_equal(R.OK)  # touches the top: merges
	assert_int(m.placements().size()).is_equal(1)
	assert_int(m.placement_at(Vector2i(X, 0)).floors_tall).is_equal(4)
	assert_int(m.place_run("stairs", Vector2i(X, 3), 5)).is_equal(R.OK)  # overlaps the top floor, adds 2
	assert_int(m.placements().size()).is_equal(1)
	assert_int(m.placement_at(Vector2i(X, 0)).floors_tall).is_equal(6)


func test_existing_floors_are_skipped_not_charged() -> void:
	var m: TowerModel = _tower()
	m.place_run("stairs", Vector2i(X, 0), 2)
	var before: int = m.funds
	assert_int(m.run_cost("stairs", Vector2i(X, 0), 4)).is_equal(2 * 2500)
	var pv: Dictionary = m.preview_run("stairs", Vector2i(X, 0), 4)
	assert_int(pv["skipped_floors"]).is_equal(3)
	assert_int(pv["new_floors"]).is_equal(2)
	assert_int(m.place_run("stairs", Vector2i(X, 0), 4)).is_equal(R.OK)
	assert_int(before - m.funds).is_equal(2 * 2500)
	assert_int(m.check_place_run("stairs", Vector2i(X, 0), 4)).is_equal(R.ALREADY_BUILT)


func test_run_is_all_or_nothing() -> void:
	var m: TowerModel = _tower()
	assert_int(m.place("office", Vector2i(X, 3))).is_equal(R.OK)  # blocks the middle
	var funds: int = m.funds
	assert_int(m.check_place_run("stairs", Vector2i(X, 0), 5)).is_equal(R.OCCUPIED)
	assert_int(m.place_run("stairs", Vector2i(X, 0), 5)).is_equal(R.OCCUPIED)
	assert_int(m.funds).is_equal(funds)
	assert_int(m.placements().size()).is_equal(1)


func test_run_needs_funds_for_whole_run() -> void:
	var m: TowerModel = _tower()
	m.funds = 12000
	assert_int(m.check_place_run("stairs", Vector2i(X, 0), 4)).is_equal(R.NO_FUNDS)
	assert_int(m.place_run("stairs", Vector2i(X, 0), 4)).is_equal(R.NO_FUNDS)
	assert_int(m.funds).is_equal(12000)
	assert_int(m.run_cost("stairs", Vector2i(X, 0), 4)).is_equal(5 * 2500)


func test_run_either_direction_and_limits() -> void:
	var m: TowerModel = _tower()
	assert_int(m.place_run("stairs", Vector2i(X, 4), 1)).is_equal(R.OK)
	assert_int(m.placement_at(Vector2i(X, 1)).floors_tall).is_equal(4)
	assert_int(m.check_place_run("stairs", Vector2i(X, 0), 30)).is_not_equal(R.OK)
	assert_int(m.check_place_run("office", Vector2i(30, 0), 3)).is_equal(R.INVALID_VALUE)
	assert_int(m.check_place_run("nope", Vector2i(30, 0), 3)).is_equal(R.UNKNOWN_ITEM)


func test_lift_run_matches_place_shaft_cost_and_merges() -> void:
	var m: TowerModel = _tower()
	assert_int(m.check_place_run("lift", Vector2i(LIFT_X, 0), 5)).is_equal(R.OK)
	var cost: int = m.run_cost("lift", Vector2i(LIFT_X, 0), 5)
	var before: int = m.funds
	assert_int(m.place_run("lift", Vector2i(LIFT_X, 0), 5)).is_equal(R.OK)
	assert_int(before - m.funds).is_equal(cost)
	var sh: TowerModel.Placement = m.placement_at(Vector2i(LIFT_X, 3))
	assert_int(sh.cell.y).is_equal(0)
	assert_int(sh.floors_tall).is_equal(6)
	assert_int(m.place_run("lift", Vector2i(LIFT_X, 5), 7)).is_equal(R.OK)  # extend over the top floor
	assert_int(m.placement_at(Vector2i(LIFT_X, 0)).floors_tall).is_equal(8)
	assert_bool(m.undo()).is_true()
	assert_int(m.placement_at(Vector2i(LIFT_X, 0)).floors_tall).is_equal(6)


func test_lift_run_single_floor_is_too_short() -> void:
	var m: TowerModel = _tower()
	assert_int(m.check_place_run("lift", Vector2i(LIFT_X, 2), 2)).is_equal(R.TOO_SHORT)


func test_save_roundtrip_keeps_stack_and_old_saves_load() -> void:
	var m: TowerModel = _tower()
	m.place_run("stairs", Vector2i(X, 0), 4)
	var d: Dictionary = m.to_dict()
	var m2: TowerModel = SimFixtures.make_model()
	assert_bool(m2.load_dict(d)).is_true()
	assert_int(m2.placement_at(Vector2i(X, 4)).floors_tall).is_equal(5)
	# an old save row has no "floors": default 2-floor piece
	for row: Dictionary in d["placements"]:
		row.erase("floors")
	var m3: TowerModel = SimFixtures.make_model()
	assert_bool(m3.load_dict(d)).is_true()
	assert_int(m3.placement_at(Vector2i(X, 0)).floors_tall).is_equal(2)


func test_bulldoze_middle_floor_splits_stack() -> void:
	var m: TowerModel = _tower()
	m.place_run("stairs", Vector2i(X, 0), 5)
	assert_int(m.bulldoze(Vector2i(X, 3))).is_equal(R.OK)
	assert_int(m.placement_at(Vector2i(X, 1)).floors_tall).is_equal(3)
	assert_int(m.placement_at(Vector2i(X, 4)).floors_tall).is_equal(2)
	assert_object(m.placement_at(Vector2i(X, 3))).is_null()


func test_route_climbs_through_a_three_floor_stack() -> void:
	var m: TowerModel = _tower()
	assert_int(m.place_run("stairs", Vector2i(X, 0), 3)).is_equal(R.OK)  # floors 0..3
	assert_int(m.place("office", Vector2i(30, 3))).is_equal(R.OK)
	var office: TowerModel.Placement = m.placement_at(Vector2i(30, 3))
	var planner: RoutePlanner = RoutePlanner.new(m, SimFixtures.make_config())
	var r: RoutePlanner.Route = planner.plan_from_street(office)
	assert_bool(r.ok).is_true()
	assert_int(r.stair_floors).is_equal(3)
	var climbs: int = 0
	for leg: RoutePlanner.Leg in r.legs:
		if leg.kind == RoutePlanner.Leg.Kind.CLIMB:
			climbs += 1
	assert_int(climbs).is_equal(3)


func test_route_leaves_stack_at_a_middle_floor() -> void:
	var m: TowerModel = _tower()
	m.place_run("stairs", Vector2i(X, 0), 4)
	m.place("office", Vector2i(30, 2))
	var office: TowerModel.Placement = m.placement_at(Vector2i(30, 2))
	var r: RoutePlanner.Route = RoutePlanner.new(m, SimFixtures.make_config()).plan_from_street(office)
	assert_bool(r.ok).is_true()
	assert_int(r.stair_floors).is_equal(2)


func test_route_through_a_lift_run() -> void:
	var m: TowerModel = _tower()
	assert_int(m.place_run("lift", Vector2i(LIFT_X, 0), 4)).is_equal(R.OK)
	assert_bool(m.placement_at(Vector2i(LIFT_X, 2)).config.is_empty()).is_false()
	assert_int(m.placement_at(Vector2i(LIFT_X, 0)).floors_tall).is_equal(5)
