extends GdUnitTestSuite
## EdgePan.velocity: band and ramp behaviour.

const VP := Rect2(0, 0, 1000, 600)


func test_centre_is_still() -> void:
	assert_vector(EdgePan.velocity(Vector2(500, 300), VP, 48.0, 600.0)).is_equal(Vector2.ZERO)


func test_left_edge_full_speed() -> void:
	assert_vector(EdgePan.velocity(Vector2(0, 300), VP, 48.0, 600.0)).is_equal(Vector2(-600, 0))


func test_right_edge_half_band() -> void:
	assert_vector(EdgePan.velocity(Vector2(1000 - 24, 300), VP, 48.0, 600.0)).is_equal(Vector2(300, 0))


func test_corner_and_outside_clamped() -> void:
	assert_vector(EdgePan.velocity(Vector2(-50, 700), VP, 48.0, 600.0)).is_equal(Vector2(-600, 600))


func test_band_boundary_is_zero() -> void:
	assert_vector(EdgePan.velocity(Vector2(48, 300), VP, 48.0, 600.0)).is_equal(Vector2.ZERO)


func test_zero_band_or_speed_disables() -> void:
	assert_vector(EdgePan.velocity(Vector2(0, 0), VP, 0.0, 600.0)).is_equal(Vector2.ZERO)
	assert_vector(EdgePan.velocity(Vector2(0, 0), VP, 48.0, 0.0)).is_equal(Vector2.ZERO)
