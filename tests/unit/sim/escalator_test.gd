extends GdUnitTestSuite
## Escalator (spec m5-tier3-facilities 3.4, FE1, section 5 edge 6). Story type: Logic (BLOCKING).

const R := TowerModel.Result


## Escalators on floors y = first .. last (zigzag x 12 / 18, 6 wide so neighbours never overlap).
func _escalators(m: TowerModel, first: int, last: int) -> void:
	for y: int in range(first, last + 1):
		assert_int(m.place("escalator", Vector2i(12 if y % 2 == 0 else 18, y))).is_equal(R.OK)


func _stairs(m: TowerModel, first: int, last: int) -> void:
	for y: int in range(first, last + 1):
		assert_int(m.place("stairs", Vector2i(12 if y % 2 == 0 else 15, y))).is_equal(R.OK)


func _plan(m: TowerModel, to_floor: int) -> RoutePlanner.Route:
	return RoutePlanner.new(m, SimFixtures.make_config()).plan(0, 14.0, to_floor, 14.0)


func test_six_floors_reachable_seven_not() -> void:
	var m: TowerModel = SimFixtures.make_tower(10)
	_escalators(m, 0, 6)
	assert_bool(_plan(m, 6).ok).is_true()
	assert_bool(_plan(m, 7).ok).is_false()


func test_escalator_floors_counted_apart_from_stairs() -> void:
	var m: TowerModel = SimFixtures.make_tower(10)
	_escalators(m, 0, 5)
	_stairs(m, 6, 9)
	var r: RoutePlanner.Route = _plan(m, 10)
	assert_bool(r.ok).is_true()
	assert_int(r.escalator_floors).is_equal(6)
	assert_int(r.stair_floors).is_equal(4)


func test_stairs_alone_still_stop_at_four_floors() -> void:
	var m: TowerModel = SimFixtures.make_tower(10)
	_stairs(m, 0, 4)
	assert_bool(_plan(m, 4).ok).is_true()
	assert_bool(_plan(m, 5).ok).is_false()


func test_flow_per_minute_is_ten_versus_one() -> void:
	var c: SimConfig = SimFixtures.make_config()
	assert_float(c.escalator_flow_per_min()).is_equal_approx(10.0, 0.0001)
	assert_float(c.stairs_flow_per_min()).is_equal_approx(1.0, 0.0001)


func test_climb_of_six_floors_takes_six_minutes_and_holds_a_slot_two() -> void:
	var m: TowerModel = SimFixtures.make_tower(10)
	_escalators(m, 0, 5)
	var r: RoutePlanner.Route = _plan(m, 6)
	var climb: float = 0.0
	for leg: RoutePlanner.Leg in r.legs:
		if leg.escalator:
			climb += leg.minutes
			assert_float(leg.hold_minutes).is_equal_approx(2.0, 0.0001)
	assert_float(climb).is_equal_approx(6.0, 0.0001)


func test_twenty_first_person_waits_one_slot() -> void:
	var c: SimConfig = SimFixtures.make_config()
	var pool := ServerPool.new(c.escalator_capacity)
	for i: int in range(20):
		assert_float(pool.peek_wait(0.0, 2.0)).is_equal(0.0)
		pool.reserve(0.0, 2.0)
	assert_float(pool.peek_wait(0.0, 2.0)).is_equal_approx(2.0, 0.0001)


func test_bulldozed_escalator_makes_the_floor_unreachable() -> void:
	var m: TowerModel = SimFixtures.make_tower(10)
	_escalators(m, 0, 2)
	var planner := RoutePlanner.new(m, SimFixtures.make_config())
	assert_bool(planner.plan(0, 14.0, 3, 14.0).ok).is_true()
	assert_int(m.bulldoze(Vector2i(18, 1))).is_equal(R.OK)
	assert_bool(planner.plan(0, 14.0, 3, 14.0).ok).is_false()
