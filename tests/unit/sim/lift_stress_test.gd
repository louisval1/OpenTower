extends GdUnitTestSuite
## FL2 lift terms of the stress model. Story type: Logic (BLOCKING).


func _model() -> StressModel:
	return StressModel.new(SimFixtures.make_config())


func test_spec_example_load_06() -> void:
	var s: StressModel = _model()
	var ride: float = s.ride_part(2.83, 0.6)
	assert_float(ride).is_equal_approx(0.3 * 2.83, 0.0001)
	assert_float(s.trip_stress(0.0, 18.83, 0.0, false, 2.5, ride)).is_equal_approx(5.85, 0.01)


func test_spec_example_full_car_doubles_the_ride_term() -> void:
	var s: StressModel = _model()
	assert_float(s.ride_part(2.83, 1.0)).is_equal_approx(2.0 * 0.3 * 2.83, 0.0001)
	assert_float(s.trip_stress(0.0, 18.83, 0.0, false, 2.5, s.ride_part(2.83, 1.0))).is_equal_approx(6.70, 0.01)


func test_lift_wait_costs_more_than_other_waits() -> void:
	var s: StressModel = _model()
	assert_float(s.lift_wait_part(1.0)).is_equal(2.0)
	assert_float(s.wait_part(1.0)).is_equal(1.5)
	assert_float(s.trip_stress(1.0, 0.0, 0.0, false, 1.0, 0.0)).is_equal(3.5)


func test_long_trip_term_uses_total_time() -> void:
	var s: StressModel = _model()
	assert_float(s.trip_stress(0.0, 35.0, 0.0, false, 0.0, 0.0)).is_equal_approx(0.4 * 10.0, 0.0001)


func test_load_below_comfort_has_no_surcharge() -> void:
	var s: StressModel = _model()
	assert_float(s.ride_part(2.0, 0.75)).is_equal_approx(0.6, 0.0001)
	assert_float(s.ride_part(2.0, 0.0)).is_equal_approx(0.6, 0.0001)


func test_failed_trip_keeps_lift_wait_and_flat_penalty() -> void:
	var s: StressModel = _model()
	assert_float(s.trip_stress(0.0, 99.0, 9.0, true, 30.0, 5.0)).is_equal(60.0 + 2.0 * 30.0)
	assert_float(s.clamp_stress(130.0)).is_equal(100.0)
