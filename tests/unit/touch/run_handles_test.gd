extends GdUnitTestSuite
## RunHandles: handle hit-test and run resize.

const L := Vector2(100, 200)  # left edge screen point
const R := Vector2(300, 200)  # right edge screen point


func test_hit_left_handle() -> void:
	assert_int(RunHandles.hit_test(Vector2(80, 200), L, R)).is_equal(RunHandles.Handle.LEFT)


func test_hit_right_handle() -> void:
	assert_int(RunHandles.hit_test(Vector2(320, 210), L, R)).is_equal(RunHandles.Handle.RIGHT)


func test_miss_inside_run_and_far() -> void:
	assert_int(RunHandles.hit_test(Vector2(200, 200), L, R)).is_equal(RunHandles.Handle.NONE)
	assert_int(RunHandles.hit_test(Vector2(80, 260), L, R)).is_equal(RunHandles.Handle.NONE)


func test_handle_is_48_square() -> void:
	assert_int(RunHandles.hit_test(Vector2(100 - 47, 200 + 23), L, R)).is_equal(RunHandles.Handle.LEFT)
	assert_int(RunHandles.hit_test(Vector2(100 - 49, 200), L, R)).is_equal(RunHandles.Handle.NONE)


func test_overlapping_picks_nearer() -> void:
	var l := Vector2(100, 0)  # left handle centre 76
	var r := Vector2(40, 0)  # right handle centre 64 (squares overlap on x 52..88)
	assert_int(RunHandles.hit_test(Vector2(60, 0), l, r)).is_equal(RunHandles.Handle.RIGHT)
	assert_int(RunHandles.hit_test(Vector2(80, 0), l, r)).is_equal(RunHandles.Handle.LEFT)


func test_extend_left_and_right() -> void:
	assert_vector(Vector2(RunHandles.resize(5, 8, RunHandles.Handle.LEFT, 2, 0, 20))).is_equal(Vector2(2, 8))
	assert_vector(Vector2(RunHandles.resize(5, 8, RunHandles.Handle.RIGHT, 12, 0, 20))).is_equal(Vector2(5, 12))


func test_shrink_stops_at_one_cell() -> void:
	assert_vector(Vector2(RunHandles.resize(5, 8, RunHandles.Handle.LEFT, 30, 0, 20))).is_equal(Vector2(8, 8))
	assert_vector(Vector2(RunHandles.resize(5, 8, RunHandles.Handle.RIGHT, -3, 0, 20))).is_equal(Vector2(5, 5))


func test_clamped_to_bounds() -> void:
	assert_vector(Vector2(RunHandles.resize(5, 8, RunHandles.Handle.LEFT, -9, 0, 20))).is_equal(Vector2(0, 8))
	assert_vector(Vector2(RunHandles.resize(5, 8, RunHandles.Handle.RIGHT, 99, 0, 20))).is_equal(Vector2(5, 20))


func test_cells_run() -> void:
	var c := RunHandles.cells(3, 5, -1)
	assert_int(c.size()).is_equal(3)
	assert_object(c[0]).is_equal(Vector2i(3, -1))
	assert_object(c[2]).is_equal(Vector2i(5, -1))
