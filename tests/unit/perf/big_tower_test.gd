extends GdUnitTestSuite
## BigTower launch-option parsing and occupant scaling; PerfOverlay stats (pure helpers).


func test_parse_defaults_disabled() -> void:
	var o := BigTower.parse_options(PackedStringArray(), "")
	assert_bool(o["enabled"]).is_false()
	assert_int(o["speed"]).is_equal(BigTower.DEFAULT_SPEED)


func test_parse_command_line() -> void:
	var o := BigTower.parse_options(PackedStringArray(["--evidence-bigtower", "--evidence-speed=3"]), "")
	assert_bool(o["enabled"]).is_true()
	assert_int(o["speed"]).is_equal(3)


func test_parse_web_query() -> void:
	var o := BigTower.parse_options(PackedStringArray(), "?perf=bigtower&speed=10")
	assert_bool(o["enabled"]).is_true()
	assert_int(o["speed"]).is_equal(10)


func test_parse_ignores_junk() -> void:
	var o := BigTower.parse_options(PackedStringArray(["--evidence-speed=x"]), "?perf=other&speed=-2&foo")
	assert_bool(o["enabled"]).is_false()
	assert_int(o["speed"]).is_equal(BigTower.DEFAULT_SPEED)


func test_scaled_occupants_reach_target() -> void:
	var occ := BigTower.scaled_occupants(348, 68, 11000)
	var total := occ.x * 348 + occ.y * 68
	assert_int(absi(total - 11000)).is_less(300)


func test_scaled_occupants_minimum_one() -> void:
	var occ := BigTower.scaled_occupants(1000, 1000, 1)
	assert_int(occ.x).is_equal(1)
	assert_int(occ.y).is_equal(1)


func test_summarize() -> void:
	var s := PerfOverlay.summarize(PackedFloat64Array([1.0, 2.0, 3.0, 4.0]))
	assert_float(s["mean"]).is_equal(2.5)
	assert_float(s["max"]).is_equal(4.0)
	assert_int(s["n"]).is_equal(4)


func test_summarize_empty() -> void:
	assert_int(PerfOverlay.summarize(PackedFloat64Array())["n"]).is_equal(0)
