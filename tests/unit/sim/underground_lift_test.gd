extends GdUnitTestSuite
## Lifts, stairs and the route planner below ground (spec m7-endgame 3.1, A1). Story type: Logic (BLOCKING).

const R := TowerModel.Result
const X: int = SimFixtures.LOBBY_X


## Tower with floors 1..top and basements -1..-depth slabbed under the lobby width.
func _tower(top: int, depth: int) -> TowerModel:
	var m: TowerModel = SimFixtures.make_model(100000000)
	for f: int in range(-1, -depth - 1, -1):
		m.place_many("floor", TowerFixtures.row(X, f, SimFixtures.LOBBY_W))
	for f: int in range(1, top + 1):
		m.place_many("floor", TowerFixtures.row(X, f, SimFixtures.LOBBY_W))
	return m


func _cfg() -> SimConfig:
	return SimFixtures.make_config()


func test_a_shaft_can_run_through_the_basement() -> void:
	var m: TowerModel = _tower(10, 3)
	assert_int(m.place_shaft("lift", Vector2i(LiftFixtures.SHAFT_X, -3), 14)).is_equal(R.OK)
	var p: TowerModel.Placement = m.shaft_at(Vector2i(LiftFixtures.SHAFT_X, -3))
	assert_int(p.cell.y).is_equal(-3)
	assert_int(p.floors_tall).is_equal(14)
	var stops: Array = p.config["stops"] as Array
	assert_int(int(stops.min())).is_equal(-3)
	assert_int(int(stops.max())).is_equal(10)


func test_the_30_floor_cap_counts_basement_floors() -> void:
	var m: TowerModel = _tower(30, 4)
	assert_int(m.place_shaft("lift", Vector2i(LiftFixtures.SHAFT_X, -4), 30)).is_equal(R.OK)
	assert_int(m.check_place("lift", Vector2i(LiftFixtures.SHAFT_X, 26))).is_equal(R.TOO_TALL)
	assert_int(m.check_place("lift", Vector2i(LiftFixtures.SHAFT_X, -5))).is_equal(R.TOO_TALL)


func test_shaft_edits_work_with_negative_floors() -> void:
	var m: TowerModel = _tower(6, 3)
	m.place_shaft("lift", Vector2i(LiftFixtures.SHAFT_X, -3), 10)
	var uid: int = m.shaft_at(Vector2i(LiftFixtures.SHAFT_X, -3)).uid
	assert_int(m.set_shaft_stops(uid, [-2, 3] as Array[int])).is_equal(R.OK)
	assert_array(m.shaft_config(uid)["stops"] as Array).contains_exactly([-3, -2, 3, 6])
	assert_int(m.set_shaft_stops(uid, [-4] as Array[int])).is_equal(R.INVALID_VALUE)
	assert_int(m.bulldoze(Vector2i(LiftFixtures.SHAFT_X, -3))).is_equal(R.OK)
	assert_int(m.shaft_at(Vector2i(LiftFixtures.SHAFT_X, -2)).cell.y).is_equal(-2)


func test_stairs_and_escalators_work_underground() -> void:
	var m: TowerModel = _tower(2, 3)
	assert_int(m.place("stairs", Vector2i(SimFixtures.STAIRS_EVEN_X, -1))).is_equal(R.OK)  # joins -1 and 0
	assert_int(m.place("escalator", Vector2i(SimFixtures.STAIRS_ODD_X, -4))).is_equal(R.NO_FLOOR)  # no slab at -4
	assert_int(m.place("escalator", Vector2i(SimFixtures.STAIRS_ODD_X, -2))).is_equal(R.OK)  # joins -2 and -1
	assert_int(m.place("stairs", Vector2i(SimFixtures.STAIRS_EVEN_X, -3))).is_equal(R.OK)  # joins -3 and -2
	assert_int(m.place("snack_bar", Vector2i(X + 14, -3))).is_equal(R.OK)
	var bar: TowerModel.Placement = m.placement_at(Vector2i(X + 14, -3))
	var r: RoutePlanner.Route = RoutePlanner.new(m, _cfg()).plan_from_street(bar)
	assert_bool(r.ok).is_true()
	# The two stairs touch in one column (-3..-2 and -1..0), so they merge into one 4-floor stack: 3 stair hops.
	# The escalator is then only an alternative to the middle hop; either way the climb is 3 floors.
	assert_int(r.stair_floors + r.escalator_floors).is_equal(3)


func test_the_planner_reaches_a_basement_by_lift() -> void:
	var m: TowerModel = _tower(10, 2)
	m.place_shaft("lift", Vector2i(LiftFixtures.SHAFT_X, -2), 13)
	m.place("snack_bar", Vector2i(X + 14, -2))
	var bar: TowerModel.Placement = m.placement_at(Vector2i(X + 14, -2))
	var r: RoutePlanner.Route = RoutePlanner.new(m, _cfg()).plan_from_street(bar)
	assert_bool(r.ok).is_true()
	assert_int(r.lift_legs).is_equal(1)


func test_path_from_minus_one_to_floor_40_takes_at_most_three_legs() -> void:
	var m: TowerModel = _tower(40, 1)
	m.place_shaft("lift", Vector2i(LiftFixtures.SHAFT_X, -1), 28)  # -1..26
	m.place_shaft("lift", Vector2i(LiftFixtures.SHAFT_X + 6, 14), 27)  # 14..40
	m.place("snack_bar", Vector2i(X + 14, -1))
	m.place("office", Vector2i(X + 14, 40))
	var planner := RoutePlanner.new(m, _cfg())
	var down: TowerModel.Placement = m.placement_at(Vector2i(X + 14, -1))
	var up: TowerModel.Placement = m.placement_at(Vector2i(X + 14, 40))
	var r_down: RoutePlanner.Route = planner.plan_from_street(down)
	var r_up: RoutePlanner.Route = planner.plan_from_street(up)
	assert_bool(r_down.ok).is_true()
	assert_bool(r_up.ok).is_true()
	assert_int(r_up.lift_legs).is_less_equal(3)
	assert_int(r_down.lift_legs).is_less_equal(3)
