extends GdUnitTestSuite
## RoutePlanner with lifts: reachability, stairs vs lift choice, non-stop floors, transfers, cache.
## Story type: Logic (BLOCKING).

const R := TowerModel.Result


func _office(m: TowerModel, floor_index: int, x: int = 30) -> TowerModel.Placement:
	assert_int(m.place("office", Vector2i(x, floor_index))).is_equal(R.OK)
	return m.placement_at(Vector2i(x, floor_index))


func _lift_legs(r: RoutePlanner.Route) -> Array[RoutePlanner.Leg]:
	var out: Array[RoutePlanner.Leg] = []
	for leg: RoutePlanner.Leg in r.legs:
		if leg.kind == RoutePlanner.Leg.Kind.LIFT:
			out.append(leg)
	return out


func test_floor_8_is_reachable_through_a_lift_only() -> void:
	var w: Dictionary = LiftFixtures.world(10, 2)
	var m: TowerModel = w["model"] as TowerModel
	var office: TowerModel.Placement = _office(m, 8)
	var r: RoutePlanner.Route = RoutePlanner.new(m, SimFixtures.make_config()).plan_from_street(office)
	assert_bool(r.ok).is_true()
	assert_int(r.stair_floors).is_equal(0)
	assert_int(r.lift_legs).is_equal(1)
	var leg: RoutePlanner.Leg = _lift_legs(r)[0]
	assert_int(leg.floor_index).is_equal(0)
	assert_int(leg.floor_to).is_equal(8)
	assert_int(leg.shaft_uid).is_equal(w["uid"] as int)
	assert_float(leg.x0).is_equal(LiftFixtures.SHAFT_X + 2.0)
	var sh: LiftShaft = w["shaft"] as LiftShaft
	assert_float(leg.minutes).is_equal_approx((sh.w_est_s() + sh.r_est_s(0, 8)) / 60.0, 0.0001)


func test_without_lifts_floor_8_is_unreachable() -> void:
	var m: TowerModel = SimFixtures.make_tower(9)
	var office: TowerModel.Placement = _office(m, 8)
	assert_bool(RoutePlanner.new(m, SimFixtures.make_config()).is_reachable_from_street(office)).is_false()


func test_max_lift_legs_zero_disables_lifts() -> void:
	var w: Dictionary = LiftFixtures.world(10, 2, {"max_lift_legs": 0})
	var m: TowerModel = w["model"] as TowerModel
	var office: TowerModel.Placement = _office(m, 8)
	var cfg: SimConfig = (w["sys"] as LiftSystem).config
	assert_bool(RoutePlanner.new(m, cfg).is_reachable_from_street(office)).is_false()


func test_stairs_beat_the_lift_for_one_floor_and_the_lift_wins_for_eight() -> void:
	var w: Dictionary = LiftFixtures.world(10, 1)
	var m: TowerModel = w["model"] as TowerModel
	assert_int(m.place("stairs", Vector2i(18, 0))).is_equal(R.OK)
	var near: TowerModel.Placement = _office(m, 1)
	var far: TowerModel.Placement = _office(m, 8, 25)
	var planner := RoutePlanner.new(m, SimFixtures.make_config())
	assert_int(planner.plan_from_street(near).lift_legs).is_equal(0)
	assert_int(planner.plan_from_street(near).stair_floors).is_equal(1)
	assert_int(planner.plan_from_street(far).lift_legs).is_equal(1)


func test_non_stop_floor_uses_a_nearby_stop_plus_stairs() -> void:
	var w: Dictionary = LiftFixtures.world(10, 2)
	var m: TowerModel = w["model"] as TowerModel
	var even: Array[int] = [0, 2, 4, 6, 8, 9]
	assert_int(m.set_shaft_stops(w["uid"] as int, even)).is_equal(R.OK)
	assert_int(m.place("stairs", Vector2i(18, 4))).is_equal(R.OK)
	var office: TowerModel.Placement = _office(m, 5)
	var r: RoutePlanner.Route = RoutePlanner.new(m, SimFixtures.make_config()).plan_from_street(office)
	assert_bool(r.ok).is_true()
	assert_int(r.stair_floors).is_equal(1)
	assert_int(_lift_legs(r)[0].floor_to).is_equal(4)


func test_two_shaft_transfer_needs_two_lift_legs() -> void:
	var m: TowerModel = SimFixtures.make_tower(10)
	var a: int = LiftFixtures.place(m, 12, 6)  # floors 0-5
	assert_int(m.place_shaft("lift", Vector2i(20, 5), 6)).is_equal(R.OK)  # floors 5-10
	var office: TowerModel.Placement = _office(m, 10, 30)
	assert_int(m.shaft_config(a)["cars"] as int).is_equal(1)
	var r: RoutePlanner.Route = RoutePlanner.new(m, SimFixtures.make_config()).plan_from_street(office)
	assert_bool(r.ok).is_true()
	assert_int(r.lift_legs).is_equal(2)
	var one: SimConfig = SimFixtures.make_sim(m, {"lifts": {"max_lift_legs": 1}}).config
	assert_bool(RoutePlanner.new(m, one).plan_from_street(office).ok).is_false()


func test_cache_is_invalidated_by_a_tower_edit() -> void:
	var w: Dictionary = LiftFixtures.world(10, 1)
	var m: TowerModel = w["model"] as TowerModel
	var office: TowerModel.Placement = _office(m, 8)
	var planner := RoutePlanner.new(m, SimFixtures.make_config())
	var first: RoutePlanner.Route = planner.plan_from_street(office)
	assert_object(planner.plan_from_street(office)).is_same(first)
	assert_int(m.set_shaft_cars(w["uid"] as int, 3)).is_equal(R.OK)
	var second: RoutePlanner.Route = planner.plan_from_street(office)
	assert_object(second).is_not_same(first)
	assert_float(second.minutes).is_less(first.minutes)  # more cars, shorter estimated wait
