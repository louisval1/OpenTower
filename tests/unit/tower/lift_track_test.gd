extends GdUnitTestSuite
## LiftTrack.interpolate: pure smooth-travel helper. Story type: Logic.


func _s(a: Array) -> Array[float]:
	var out: Array[float] = []
	for v: Variant in a:
		out.append(float(v))
	return out


func test_endpoints_and_empty() -> void:
	var s := _s([1, 2, 3, 4])
	assert_float(LiftTrack.interpolate(0.0, s, 0.0)).is_equal(0.0)
	assert_float(LiftTrack.interpolate(0.0, s, 1.0)).is_equal(4.0)
	assert_float(LiftTrack.interpolate(5.0, _s([]), 0.5)).is_equal(5.0)


func test_linear_between_knots() -> void:
	var s := _s([1, 2, 3, 4])
	assert_float(LiftTrack.interpolate(0.0, s, 0.125)).is_equal_approx(0.5, 0.0001)
	assert_float(LiftTrack.interpolate(0.0, s, 0.5)).is_equal_approx(2.0, 0.0001)
	assert_float(LiftTrack.interpolate(0.0, s, 0.9)).is_equal_approx(3.6, 0.0001)


func test_clamps_frac() -> void:
	var s := _s([1, 2])
	assert_float(LiftTrack.interpolate(0.0, s, -1.0)).is_equal(0.0)
	assert_float(LiftTrack.interpolate(0.0, s, 3.0)).is_equal(2.0)


func test_rest_stays_integer() -> void:
	var s := _s([3, 3, 3])
	for f: float in [0.0, 0.3, 0.7, 1.0]:
		assert_float(LiftTrack.interpolate(3.0, s, f)).is_equal(3.0)
