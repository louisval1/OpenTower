extends GdUnitTestSuite
## HudFormat lift helpers (M3 lift editor). Story type: Logic (BLOCKING).

const T: Array[float] = [30.0, 60.0, 120.0]


func test_mode_and_block_labels() -> void:
	assert_str(HudFormat.mode_label("normal")).is_equal("Normal")
	assert_str(HudFormat.mode_label("up_peak")).is_equal("Up-peak")
	assert_str(HudFormat.mode_label("down_peak")).is_equal("Down-peak")
	assert_str(HudFormat.block_label("weekday_morning")).is_equal("Weekday Morning")
	assert_str(HudFormat.block_label("")).is_equal("")


func test_wait_text() -> void:
	assert_str(HudFormat.wait_text(-1.0)).is_equal("no data")
	assert_str(HudFormat.wait_text(0.0)).is_equal("0 s")
	assert_str(HudFormat.wait_text(45.0)).is_equal("45 s")
	assert_str(HudFormat.wait_text(125.0)).is_equal("2 min 05 s")


func test_wait_level_bands() -> void:
	assert_int(HudFormat.wait_level(-1.0, T)).is_equal(0)
	assert_int(HudFormat.wait_level(29.9, T)).is_equal(1)
	assert_int(HudFormat.wait_level(30.0, T)).is_equal(2)
	assert_int(HudFormat.wait_level(119.0, T)).is_equal(3)
	assert_int(HudFormat.wait_level(120.0, T)).is_equal(4)


func test_wait_band_text() -> void:
	assert_str(HudFormat.wait_band_text(0, T)).is_equal("-  no boardings")
	assert_str(HudFormat.wait_band_text(1, T)).is_equal("G  < 30 s")
	assert_str(HudFormat.wait_band_text(2, T)).is_equal("Y  30-60 s")
	assert_str(HudFormat.wait_band_text(3, T)).is_equal("O  60-120 s")
	assert_str(HudFormat.wait_band_text(4, T)).is_equal("R  >= 120 s")


func test_stop_summary() -> void:
	var all: Array[int] = [0, 1, 2, 3]
	assert_str(HudFormat.stop_summary(all, 0, 3)).is_equal("All 4 floors")
	var some: Array[int] = [0, 2, 4, 5, 6, 10]
	assert_str(HudFormat.stop_summary(some, 0, 10)).is_equal("6 of 11 floors: 0, 2, 4-6, 10")
	var pair: Array[int] = [0, 1, 9]
	assert_str(HudFormat.stop_summary(pair, 0, 9)).is_equal("3 of 10 floors: 0, 1, 9")
	var many: Array[int] = [0, 2, 4, 6, 8, 10, 12, 14, 16, 18]
	assert_str(HudFormat.stop_summary(many, 0, 24)).ends_with(", ...")


func test_depart_text() -> void:
	assert_str(HudFormat.depart_text(0)).is_equal("0 s (leaves at once)")
	assert_str(HudFormat.depart_text(15)).is_equal("15 s")


func test_spec_worked_examples() -> void:
	# 25 floors, all stops, N=4: RT 1200 s, W_est 150 s. Even stops (13): RT 720, W 90.
	assert_float(HudFormat.round_trip_s(24, 25, 5.0, 5.0, 10.0)).is_equal(1200.0)
	assert_float(HudFormat.est_wait_s(1200.0, 4)).is_equal(150.0)
	assert_float(HudFormat.round_trip_s(24, 13, 5.0, 5.0, 10.0)).is_equal(720.0)
	assert_float(HudFormat.est_wait_s(720.0, 4)).is_equal(90.0)
	assert_float(HudFormat.throughput_per_min(4, 10, 0.7, 1200.0)).is_equal_approx(1.4, 0.001)
	assert_float(HudFormat.throughput_per_min(4, 10, 0.7, 720.0)).is_equal_approx(2.333, 0.001)
	assert_float(HudFormat.est_wait_s(100.0, 0)).is_equal(0.0)
	assert_float(HudFormat.throughput_per_min(4, 10, 0.7, 0.0)).is_equal(0.0)


func test_car_change_text() -> void:
	assert_str(HudFormat.car_change_text(2, 8000, 0.5)).is_equal("Added 2 cars for $16,000")
	assert_str(HudFormat.car_change_text(-1, 8000, 0.5)).is_equal("Removed 1 car, refund $4,000")
	assert_str(HudFormat.car_change_text(0, 8000, 0.5)).is_equal("")
