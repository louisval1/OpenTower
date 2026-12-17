extends GdUnitTestSuite
## Wait statistics and overlay colours. Story type: Logic (BLOCKING).


func test_bins_expire_after_sixty_minutes() -> void:
	var w: Dictionary = LiftFixtures.world(6)
	var sys: LiftSystem = w["sys"] as LiftSystem
	sys.request_ride(1, w["uid"] as int, 0, 5)
	LiftFixtures.run(sys, 20)
	assert_float(sys.floor_avg_wait_s(0, 59)).is_equal(10.0)
	assert_float(sys.floor_avg_wait_s(0, 60)).is_equal(-1.0)
	assert_int(sys.overlay_level(0, 60)).is_equal(LiftSystem.Level.GREY)


func test_mean_is_count_weighted_across_shafts() -> void:
	var w: Dictionary = LiftFixtures.world(6)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var m: TowerModel = w["model"] as TowerModel
	var uid_b: int = LiftFixtures.place(m, 20, 6)
	sys.sync()
	sys.request_ride(1, w["uid"] as int, 0, 5)
	for p: int in [2, 3, 4]:
		sys.request_ride(p, uid_b, 0, 5)
	LiftFixtures.run(sys, 20)
	# waits in steps: 2 | 2, 2, 3 -> 9 steps * 5 s / 4 boardings
	assert_float(sys.floor_avg_wait_s(0, 5)).is_equal(11.25)
	assert_float(sys.floor_avg_wait_s(3, 5)).is_equal(-1.0)


func test_threshold_colours_from_data() -> void:
	var expected: Array = [
		[[11, 12, 13], LiftSystem.Level.GREEN],
		[[5, 11, 12], LiftSystem.Level.YELLOW],
		[[5, 8, 11], LiftSystem.Level.ORANGE],
		[[2, 4, 8], LiftSystem.Level.RED],
	]
	for row: Array in expected:
		var w: Dictionary = LiftFixtures.world(6, 1, {"overlay": {"bin_minutes": 5, "bins": 12,
				"wait_s": row[0], "queue_draw_max": 12}})
		var sys: LiftSystem = w["sys"] as LiftSystem
		sys.request_ride(1, w["uid"] as int, 0, 5)
		LiftFixtures.run(sys, 10)
		assert_int(sys.overlay_level(0, 1)).is_equal(row[1])
		assert_int(sys.overlay_level(2, 1)).is_equal(LiftSystem.Level.GREY)


func test_peak_average_counts_only_peak_blocks() -> void:
	var w: Dictionary = LiftFixtures.world(6)
	var sys: LiftSystem = w["sys"] as LiftSystem
	assert_float(sys.lift_wait_peak_avg_s()).is_equal(-1.0)
	sys.peak_windows = [Vector2i(360, 600)]
	sys.seek_minute(365)
	sys.request_ride(1, w["uid"] as int, 0, 5)
	LiftFixtures.run(sys, 20)
	sys.seek_minute(700)
	for p: int in [2, 3, 4]:
		sys.request_ride(p, w["uid"] as int, 5, 0)
	LiftFixtures.run(sys, 30)
	assert_int((w["shaft"] as LiftShaft).boardings).is_equal(4)
	assert_float(sys.lift_wait_peak_avg_s()).is_equal(10.0)
	sys.reset_quarter_stats()
	assert_float(sys.lift_wait_peak_avg_s()).is_equal(-1.0)
