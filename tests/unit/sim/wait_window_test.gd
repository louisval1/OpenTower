extends GdUnitTestSuite
## Fixed peak windows for the tier Wait figure (decision 7). Story type: Logic (BLOCKING).


func _world() -> Dictionary:
	var w: Dictionary = LiftFixtures.world(6)
	var sys: LiftSystem = w["sys"] as LiftSystem
	sys.peak_windows = [Vector2i(420, 570), Vector2i(990, 1110)]
	return w


func _ride(w: Dictionary, minute: int, people: Array[int]) -> void:
	var sys: LiftSystem = w["sys"] as LiftSystem
	sys.seek_minute(minute)
	for p: int in people:
		sys.request_ride(p, w["uid"] as int, 0, 5)
	LiftFixtures.run(sys, 30)


func test_zero_boardings_gives_na() -> void:
	var sys: LiftSystem = (_world())["sys"] as LiftSystem
	assert_float(sys.lift_wait_peak_avg_s()).is_equal(-1.0)


func test_only_boardings_inside_windows_count() -> void:
	var w: Dictionary = _world()
	var sys: LiftSystem = w["sys"] as LiftSystem
	_ride(w, 365, [1])  # before the morning window: 06:05
	assert_float(sys.lift_wait_peak_avg_s()).is_equal(-1.0)
	_ride(w, 440, [2])  # 07:20 weekday
	var shaft: LiftShaft = w["shaft"] as LiftShaft
	assert_int(shaft.peak_boardings).is_equal(1)
	var avg: float = sys.lift_wait_peak_avg_s()
	assert_float(avg).is_equal(float(shaft.peak_wait_steps * 5))
	_ride(w, 700, [3])  # midday
	assert_float(sys.lift_wait_peak_avg_s()).is_equal(avg)
	assert_int(shaft.boardings).is_equal(3)


func test_weekend_does_not_count() -> void:
	var w: Dictionary = _world()
	var sys: LiftSystem = w["sys"] as LiftSystem
	_ride(w, 3 * 1440 + 440, [1])  # day 3 is the weekend
	assert_float(sys.lift_wait_peak_avg_s()).is_equal(-1.0)


func test_mean_seconds_and_reset() -> void:
	var w: Dictionary = _world()
	var sys: LiftSystem = w["sys"] as LiftSystem
	var shaft: LiftShaft = w["shaft"] as LiftShaft
	shaft.peak_wait_steps = 20000 / 5
	shaft.peak_boardings = 2000 / 5
	assert_float(sys.lift_wait_peak_avg_s()).is_equal(50.0)  # 5 * 20000 / 2000
	sys.reset_quarter_stats()
	assert_float(sys.lift_wait_peak_avg_s()).is_equal(-1.0)
