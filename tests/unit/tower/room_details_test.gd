extends GdUnitTestSuite
## RoomDetails loader and clock / monitor math. Story type: Logic (BLOCKING).
## Spec: design/quick-specs/room-detail-animation.md sections 3-4. Only reads the two data JSON files.

const VARIANTS_PATH := "res://assets/data/room_variants.json"
const OFFICE_W_PX := 576


func test_loader_covers_all_office_variants() -> void:
	var rd := RoomDetails.load_file()
	var variants: Array = (JSON.parse_string(FileAccess.get_file_as_string(VARIANTS_PATH)) as Dictionary)["variants"]["office"]
	assert_int(variants.size()).is_equal(14)
	for v in variants.size():
		assert_bool(rd.has_details("office", v)).is_true()
		assert_int(rd.clocks("office", v).size()).is_equal(1)
		assert_int(rd.monitors("office", v).size()).is_greater(0)


func test_anchors_inside_room_and_seats_exist() -> void:
	var rd := RoomDetails.load_file()
	var seats: Array = (JSON.parse_string(FileAccess.get_file_as_string(VARIANTS_PATH)) as Dictionary)["seat_anchors"]["office"]
	for v in 14:
		assert_array(rd.validate("office", v, OFFICE_W_PX)).is_empty()
		for m: Dictionary in rd.monitors("office", v):
			assert_int(int(m["seat"])).is_less((seats[v] as Array).size())


func test_missing_entries_mean_no_details() -> void:
	var rd := RoomDetails.load_file()
	assert_bool(rd.has_details("office", 14)).is_false()
	assert_bool(rd.has_details("office", -1)).is_false()
	assert_bool(rd.has_details("cinema", 0)).is_false()
	assert_array(rd.clocks("cinema", 0)).is_empty()
	assert_array(RoomDetails.load_file("res://nope.json").facility_ids()).is_empty()


func test_validate_flags_out_of_range() -> void:
	var rd := RoomDetails.from_dict({"office": [{"clock": [{"x": 5, "y": 40, "r": 14}], "monitor": [{"x": 570, "y": 100, "w": 22, "h": 14, "seat": 0}]}]})
	assert_int(rd.validate("office", 0, OFFICE_W_PX).size()).is_equal(2)


func test_hand_angles() -> void:
	var a := RoomDetails.hand_angles(0.0)
	assert_float(a.x).is_equal_approx(0.0, 0.0001)
	assert_float(a.y).is_equal_approx(0.0, 0.0001)
	a = RoomDetails.hand_angles(3.0 * 60.0)  # 03:00
	assert_float(a.x).is_equal_approx(PI / 2.0, 0.0001)
	assert_float(a.y).is_equal_approx(0.0, 0.0001)
	a = RoomDetails.hand_angles(10.0 * 60.0 + 10.0)  # 10:10
	assert_float(a.y).is_equal_approx(TAU / 6.0, 0.0001)
	assert_float(a.x).is_equal_approx((10.0 + 10.0 / 60.0) / 12.0 * TAU, 0.0001)
	a = RoomDetails.hand_angles(15.0 * 60.0 + 30.0)  # 15:30 wraps to 3:30
	assert_float(a.y).is_equal_approx(PI, 0.0001)
	assert_float(a.x).is_equal_approx(3.5 / 12.0 * TAU, 0.0001)
	assert_float(RoomDetails.hand_angles(1440.0 + 90.0).x).is_equal_approx(RoomDetails.hand_angles(90.0).x, 0.0001)


func test_hand_dir_is_clockwise_from_up() -> void:
	assert_vector(RoomDetails.hand_dir(0.0)).is_equal_approx(Vector2(0, -1), Vector2(0.001, 0.001))
	assert_vector(RoomDetails.hand_dir(PI / 2.0)).is_equal_approx(Vector2(1, 0), Vector2(0.001, 0.001))
	assert_vector(RoomDetails.hand_dir(PI)).is_equal_approx(Vector2(0, 1), Vector2(0.001, 0.001))


func test_screen_off_when_empty_or_outside_work_hours() -> void:
	assert_int(RoomDetails.screen_mode(0, 10.0, 5.0, false, 600, 480, 1080)).is_equal(RoomDetails.Screen.OFF)
	assert_int(RoomDetails.screen_mode(0, 10.0, 5.0, true, 300, 480, 1080)).is_equal(RoomDetails.Screen.OFF)
	assert_int(RoomDetails.screen_mode(0, 10.0, 5.0, true, 1080, 480, 1080)).is_equal(RoomDetails.Screen.OFF)
	assert_int(RoomDetails.screen_mode(0, 10.0, 5.0, true, 480, 480, 1080)).is_not_equal(RoomDetails.Screen.OFF)


func test_screen_cycles_through_all_content_modes() -> void:
	var seen := {}
	for step in 8:
		seen[RoomDetails.screen_mode(0, step * 5.0 + 1.0, 5.0, true, 600, 480, 1080)] = true
	assert_int(seen.size()).is_equal(RoomDetails.CONTENT_MODES)
	assert_bool(seen.has(RoomDetails.Screen.OFF)).is_false()


func test_phase_deterministic_and_varied() -> void:
	assert_int(RoomDetails.seat_phase(7, 2, 3)).is_equal(RoomDetails.seat_phase(7, 2, 3))
	var seen := {}
	for seat in 12:
		seen[RoomDetails.seat_phase(11, seat, seat)] = true
	assert_int(seen.size()).is_greater(1)


func test_seat_occupancy_counts() -> void:
	var n := 0
	for s in 5:
		if RoomDetails.seat_occupied(4, s, 5, 3):
			n += 1
	assert_int(n).is_equal(3)
	for s in 5:
		assert_bool(RoomDetails.seat_occupied(4, s, 5, 0)).is_false()
		assert_bool(RoomDetails.seat_occupied(4, s, 5, 5)).is_true()


func test_steam_wisp_alpha_and_rise_bounded() -> void:
	for k in 3:
		for i in 20:
			var w: Vector3 = RoomDetails.steam_wisp(float(i) * 0.37, 5, 0, k, 3, 3.0, 22.0)
			assert_float(w.y).is_between(0.0, 22.0)
			assert_float(w.z).is_between(0.0, 0.56)


func test_led_blinks_and_is_deterministic() -> void:
	var on := 0
	for i in 400:
		var t: float = float(i) * 0.05
		assert_bool(RoomDetails.led_on(t, 3, 0, 1.5)).is_equal(RoomDetails.led_on(t, 3, 0, 1.5))
		if RoomDetails.led_on(t, 3, 0, 1.5):
			on += 1
	assert_int(on).is_between(100, 300)


func test_neon_dark_only_and_flickers_at_night() -> void:
	assert_float(RoomDetails.neon_level(10.0, 4, 0, 0.1, 0.35, 3.0, 0.75)).is_equal(0.0)
	var lows := 0
	for i in 600:
		var lv: float = RoomDetails.neon_level(float(i) * 0.25, 4, 0, 0.9, 0.35, 3.0, 0.75)
		assert_bool(lv == 1.0 or lv == 0.25).is_true()
		if lv < 1.0:
			lows += 1
	assert_int(lows).is_greater(0)
	assert_int(lows).is_less(300)


func test_wave2_anchors_valid_and_live_flags() -> void:
	var rd := RoomDetails.load_file()
	assert_bool(rd.has_live("snack_bar", 0)).is_true()
	assert_bool(rd.has_live("snack_bar", 2)).is_false()
	var neon := RoomDetails.from_dict({"boutique": [{"neon": [{"x": 10, "y": 10, "w": 60, "h": 20, "text": "OPEN"}]}]})
	assert_bool(neon.has_live("boutique", 0)).is_true()
	assert_array(neon.validate("boutique", 0, 400)).is_empty()
	assert_array(rd.validate("snack_bar", 0, 800)).is_empty()


func test_candle_flicker_is_deterministic_and_in_range() -> void:
	for i in 40:
		var a: Vector3 = RoomDetails.candle_flicker(float(i) * 0.37, 7, i % 4, 6.0)
		var b: Vector3 = RoomDetails.candle_flicker(float(i) * 0.37, 7, i % 4, 6.0)
		assert_that(a).is_equal(b)
		assert_bool(a.x >= -1.0 and a.x <= 1.0).is_true()
		assert_bool(a.y >= 0.8 and a.y <= 1.25).is_true()
		assert_bool(a.z >= 0.55 and a.z <= 1.0).is_true()


func test_candle_flicker_varies_over_time_and_between_candles() -> void:
	var seen: Dictionary = {}
	for i in 30:
		seen[RoomDetails.candle_flicker(float(i) / 6.0, 3, 0, 6.0)] = true
	assert_bool(seen.size() > 5).is_true()
	assert_bool(RoomDetails.candle_flicker(1.0, 3, 0, 6.0) != RoomDetails.candle_flicker(1.0, 3, 1, 6.0) or RoomDetails.candle_flicker(2.0, 3, 0, 6.0) != RoomDetails.candle_flicker(2.0, 3, 1, 6.0)).is_true()


func test_wave3_candles_and_clocks_load_and_validate() -> void:
	var rd := RoomDetails.load_file()
	assert_int(rd.candles("bistro", 0).size()).is_equal(4)
	assert_bool(rd.has_live("bistro", 2)).is_true()
	assert_bool(rd.has_live("bistro", 1)).is_false()
	assert_int(rd.clocks("hotel_double", 0).size()).is_equal(1)
	assert_array(rd.validate("bistro", 0, 1280)).is_empty()
	assert_array(rd.validate("bistro", 2, 1280)).is_empty()
	assert_array(rd.validate("boutique", 1, 768)).is_empty()
	assert_array(rd.validate("hotel_single", 0, 256)).is_empty()
	assert_array(rd.validate("hotel_double", 2, 384)).is_empty()
