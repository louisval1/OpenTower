extends GdUnitTestSuite
## Express lift (spec m5-tier3-facilities 3.2, FX1, section 5 edge 2). Story type: Logic (BLOCKING).

const R := TowerModel.Result
const X: int = 12


## 60-floor tier 3 tower with sky lobbies on 15/30/45/60 and an express shaft over floors 0..60.
func _world(cars: int = 1) -> Dictionary:
	var m: TowerModel = SkyFixtures.tower(60)
	SkyFixtures.add_sky_lobbies(m, 60)
	assert_int(m.place_shaft("express_lift", Vector2i(X, 0), 61)).is_equal(R.OK)
	var uid: int = m.placement_at(Vector2i(X, 0)).uid
	if cars > 1:
		assert_int(m.set_shaft_cars(uid, cars)).is_equal(R.OK)
	var sys := LiftSystem.new(m, SkyFixtures.config())
	return {"m": m, "sys": sys, "uid": uid, "shaft": sys.shaft(uid)}


func test_stop_valid_only_on_lobby_or_sky_lobby_cells() -> void:
	var w: Dictionary = _world()
	var m: TowerModel = w["m"] as TowerModel
	var p: TowerModel.Placement = m.shaft(w["uid"] as int)
	for f: int in [0, 15, 30, 45, 60]:
		assert_bool(m.stop_floor_valid(p, f)).is_true()
	for f: int in [1, 14, 16, 29, 59]:
		assert_bool(m.stop_floor_valid(p, f)).is_false()
	assert_int(m.set_shaft_stops(p.uid, [15, 16] as Array[int])).is_equal(R.INVALID_VALUE)
	assert_int(m.set_shaft_stops(p.uid, [30] as Array[int])).is_equal(R.OK)


func test_default_stops_are_the_valid_floors_only() -> void:
	var w: Dictionary = _world()
	var sh: LiftShaft = w["shaft"] as LiftShaft
	assert_object(sh).is_not_null()
	assert_array(sh.stops).is_equal([0, 15, 30, 45, 60])


func test_invalid_end_blocks_use_until_both_ends_valid() -> void:
	var m: TowerModel = SkyFixtures.tower(20)
	SkyFixtures.add_sky_lobbies(m, 20)
	assert_int(m.place_shaft("express_lift", Vector2i(X, 0), 17)).is_equal(R.OK)  # top floor 16 is plain slab
	var uid: int = m.placement_at(Vector2i(X, 0)).uid
	var sys := LiftSystem.new(m, SkyFixtures.config())
	assert_object(sys.shaft(uid)).is_null()
	assert_str(sys.unusable_reason_of(uid)).is_equal("no_stop_at_end")


func test_extending_to_a_sky_floor_makes_it_usable() -> void:
	var m: TowerModel = SkyFixtures.tower(30)
	SkyFixtures.add_sky_lobbies(m, 30)
	assert_int(m.place_shaft("express_lift", Vector2i(X, 0), 15)).is_equal(R.OK)  # floors 0..14
	var uid: int = m.placement_at(Vector2i(X, 0)).uid
	var sys := LiftSystem.new(m, SkyFixtures.config())
	assert_str(sys.unusable_reason_of(uid)).is_equal("no_stop_at_end")
	assert_int(m.place_shaft("express_lift", Vector2i(X, 15), 1)).is_equal(R.OK)
	sys.sync()
	assert_str(sys.unusable_reason_of(uid)).is_equal("")
	assert_array(sys.shaft(uid).stops).is_equal([0, 15])


func test_fx1_worked_numbers() -> void:
	var w: Dictionary = _world(6)
	var sh: LiftShaft = w["shaft"] as LiftShaft
	assert_int(sh.stops.size()).is_equal(5)
	assert_float(sh.round_trip_s()).is_equal_approx(360.0, 0.001)
	assert_float(sh.w_est_s()).is_equal_approx(27.2222, 0.001)  # RT/(2N) 30 s, capped by the idle wait
	assert_float(sh.r_est_s(0, 45)).is_equal_approx(105.0, 0.001)  # 95 s + one door open/close cycle (2 x 5 s)


func test_speed_and_capacity_come_from_the_type() -> void:
	var sh: LiftShaft = _world()["shaft"] as LiftShaft
	assert_float(sh.speed_mult).is_equal(3.0)
	assert_int(sh.car_capacity).is_equal(16)
	assert_int(sh.progress_per_tick()).is_equal(3000)  # 3 floors per 5 s step (legacy fixture, 1000 milli-floors each)
	assert_int(sh.depart_wait_s).is_equal(10)


func test_car_crosses_three_floors_per_step() -> void:
	var w: Dictionary = _world()
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	assert_bool(sys.request_ride(1, w["uid"] as int, 0, 60)).is_true()
	var car: LiftCar = sh.cars[0]
	var last: int = -1
	var max_jump: int = 0
	for i: int in range(40):
		sys.step_once()
		if car.state == LiftCar.State.MOVING and last >= 0:
			max_jump = maxi(max_jump, absi(car.floor - last))
		last = car.floor if car.state == LiftCar.State.MOVING else -1
	assert_int(max_jump).is_equal(3)


func test_car_never_stops_on_plain_floors() -> void:
	var w: Dictionary = _world()
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sys.request_ride(1, w["uid"] as int, 0, 45)
	var car: LiftCar = sh.cars[0]
	for i: int in range(80):
		sys.step_once()
		if car.state == LiftCar.State.LOADING:
			assert_bool(sh.stops.has(car.floor)).is_true()


func test_sixteen_riders_board_one_car() -> void:
	var w: Dictionary = _world()
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	for i: int in range(20):
		sys.request_ride(i + 1, w["uid"] as int, 0, 60)
	var most: int = 0
	for i: int in range(12):
		sys.step_once()
		most = maxi(most, sh.cars[0].riders.size())
	assert_int(most).is_equal(16)


func test_segments_merge_to_100_and_101_is_too_tall() -> void:
	var m: TowerModel = SkyFixtures.tower(100)
	assert_int(m.place_shaft("express_lift", Vector2i(X, 0), 100)).is_equal(R.OK)
	assert_int(m.shaft(m.placement_at(Vector2i(X, 0)).uid).floors_tall).is_equal(100)
	assert_int(m.check_place("express_lift", Vector2i(X, 100))).is_equal(R.TOO_TALL)


func test_cost_is_4000_per_segment_plus_14000_per_car() -> void:
	var m: TowerModel = SkyFixtures.tower(20)
	var before: int = m.funds
	assert_int(m.place_shaft("express_lift", Vector2i(X, 0), 15)).is_equal(R.OK)
	assert_int(before - m.funds).is_equal(15 * 4000 + 14000)
	var uid: int = m.placement_at(Vector2i(X, 0)).uid
	before = m.funds
	assert_int(m.set_shaft_cars(uid, 3)).is_equal(R.OK)
	assert_int(before - m.funds).is_equal(2 * 14000)


func test_planner_uses_express_edges() -> void:
	var w: Dictionary = _world(6)
	var planner := RoutePlanner.new(w["m"] as TowerModel, SkyFixtures.config(), w["sys"] as LiftSystem)
	var r: RoutePlanner.Route = planner.plan(0, 15.0, 45, 15.0)
	assert_bool(r.ok).is_true()
	assert_int(r.lift_legs).is_equal(1)
