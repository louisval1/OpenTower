extends GdUnitTestSuite
## Regression (lunch reach): the planning round trip charges only the expected stops per one-way trip,
## K = min(S-1, 1 + wait_stop_frac*(S-2)), not every served floor. Spec: design/quick-specs/m3-lifts.md FL1.
## Fixture: 10 stops (0..9), floor_s 5, door_s 5, depart wait 10 -> t_stop = 20 s, H = 9.
## Story type: Logic (BLOCKING).


func _shaft(frac: float, cars: int = 1) -> LiftShaft:
	return LiftFixtures.world(10, cars, {"wait_stop_frac": frac})["shaft"] as LiftShaft


func test_legacy_frac_one_charges_every_stop() -> void:
	var sh: LiftShaft = _shaft(1.0)
	assert_float(sh.expected_stops_per_leg()).is_equal_approx(9.0, 0.0001)
	assert_float(sh.round_trip_s()).is_equal_approx(2.0 * 9 * 5 + 2.0 * 9 * 20, 0.001)  # 450


func test_frac_default_is_legacy_when_key_absent() -> void:
	var sh: LiftShaft = LiftFixtures.world(10, 1)["shaft"] as LiftShaft
	assert_float(sh.expected_stops_per_leg()).is_equal_approx(9.0, 0.0001)


func test_shipping_frac_charges_expected_stops() -> void:
	var sh: LiftShaft = _shaft(0.22)
	assert_float(sh.expected_stops_per_leg()).is_equal_approx(1.0 + 0.22 * 8.0, 0.0001)  # 2.76
	assert_float(sh.round_trip_s()).is_equal_approx(90.0 + 2.0 * 2.76 * 20.0, 0.001)  # 200.4


func test_frac_zero_is_terminal_stop_only_and_two_stop_shaft_is_clamped() -> void:
	assert_float(_shaft(0.0).expected_stops_per_leg()).is_equal_approx(1.0, 0.0001)
	var two: LiftShaft = LiftFixtures.world(2, 1, {"wait_stop_frac": 0.22})["shaft"] as LiftShaft
	assert_float(two.expected_stops_per_leg()).is_equal_approx(1.0, 0.0001)


func test_wait_estimate_divides_by_cars_and_planner_leg_uses_it() -> void:
	# frac 0 keeps RT/(2N) under the idle cap (9*5/3/(1+0.1(N-1)) + 5 s), so the car division shows
	var one: LiftShaft = _shaft(0.0, 1)
	var four: LiftShaft = _shaft(0.0, 4)
	assert_float(one.w_est_s()).is_equal_approx(20.0, 0.001)  # RT/2 = 65 s, capped at 9*5/3 + 5
	assert_float(four.w_est_s()).is_equal_approx(minf((90.0 + 2.0 * 20.0) / 8.0, 15.0 / 1.3 + 5.0), 0.001)
	assert_float(four.w_est_s()).is_less(one.w_est_s())
	var sh: LiftShaft = _shaft(0.22, 2)
	var rt: float = 90.0 + 2.0 * 2.76 * 20.0
	var cap: float = 15.0 / 1.1 + 5.0
	assert_float(sh.w_est_s()).is_equal_approx(minf(rt / 4.0, cap), 0.001)  # RT/4 = 50.1 s, capped
	var expect_min: float = (minf(rt / 4.0, cap) + sh.r_est_s(0, 9)) / 60.0
	assert_float(expect_min).is_greater(0.0)
	assert_float((sh.w_est_s() + sh.r_est_s(0, 9)) / 60.0).is_equal_approx(expect_min, 0.0001)


## QA tower shape (playtest 6, BUG-6.1): 20 stops (19 floors above the lobby), shipping timings in game seconds
## (floor 72, door 115, depart dwell 288 -> t_stop 518). One car: RT 7879 s, RT/(2N) 3939 s, i.e. 65 min for a
## one-floor hop; the sim measured 531 s mean wait at midday. The idle cap keeps the planned wait realistic.
func _qa_shaft(cars: int) -> LiftShaft:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	m.funds = 100000000
	for f: int in range(1, 20):
		m.place_many("floor", TowerFixtures.row(30, f, 80))
	assert_int(m.place_shaft("lift", Vector2i(40, 0), 20)).is_equal(TowerModel.Result.OK)
	m.set_shaft_cars(m.placement_at(Vector2i(40, 0)).uid, cars)
	var sim: Simulation = UtilityOff.apply(Simulation.new(m, SimConfig.load_from_file("res://assets/data/simulation.json")))
	return sim.lifts.shaft(sim.lifts.shaft_uids()[0])


func test_qa_tower_wait_is_capped_by_idle_lift_wait() -> void:
	for cars: int in [1, 2, 4]:
		var sh: LiftShaft = _qa_shaft(cars)
		var idle: float = 19.0 * sh.floor_s() / 3.0 / (1.0 + 0.1 * (cars - 1)) + 115.2
		assert_float(sh.w_est_s()).is_equal_approx(minf(sh.round_trip_s() / (2.0 * cars), idle), 0.01)
	assert_float(_qa_shaft(1).w_est_s()).is_less(1200.0)  # was 3939 s (65 min)
	assert_float(_qa_shaft(1).w_est_s()).is_greater(500.0)  # at the measured 531 s mean wait
	assert_float(_qa_shaft(4).w_est_s()).is_less(_qa_shaft(2).w_est_s())  # more cars still wait less
	assert_float(_qa_shaft(2).w_est_s()).is_less(_qa_shaft(1).w_est_s())


## A taller shaft waits longer (the estimate is not a constant): H*floor_s/3 grows with the stop span.
## 30 stops is the lift floors_max, the tallest shaft the model accepts.
func test_wait_grows_with_shaft_height() -> void:
	var short: LiftShaft = LiftFixtures.world(10, 1, {"wait_stop_frac": 0.22})["shaft"] as LiftShaft
	var tall: LiftShaft = LiftFixtures.world(30, 1, {"wait_stop_frac": 0.22})["shaft"] as LiftShaft
	assert_float(tall.w_est_s()).is_greater(short.w_est_s())


func test_qa_tower_one_floor_hop_fits_the_lunch_limit() -> void:
	var sh: LiftShaft = _qa_shaft(1)
	var minutes: float = (sh.w_est_s() + sh.r_est_s(2, 1)) / 60.0
	assert_float(minutes).is_less(20.0)  # leaves room for the walks inside lunch_trip_max_minutes 40
