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
	var sh: LiftShaft = _shaft(0.22, 2)
	var rt: float = 90.0 + 2.0 * 2.76 * 20.0
	assert_float(sh.w_est_s()).is_equal_approx(rt / 4.0, 0.001)  # 50.1 s
	var expect_min: float = (rt / 4.0 + sh.r_est_s(0, 9)) / 60.0
	assert_float(expect_min).is_greater(0.0)
	assert_float((sh.w_est_s() + sh.r_est_s(0, 9)) / 60.0).is_equal_approx(expect_min, 0.0001)
