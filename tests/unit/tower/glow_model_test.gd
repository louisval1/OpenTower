extends GdUnitTestSuite
## GlowModel pure gates. Story type: Logic (BLOCKING). Spec: design/quick-specs/day-night-lighting.md section 2.

const C := Vector2i(3, 2)


func test_deterministic() -> void:
	for uid in 20:
		var a := GlowModel.glow_level(uid, C, "office", 1, 1000, 0.8)
		assert_float(GlowModel.glow_level(uid, C, "office", 1, 1000, 0.8)).is_equal(a)
		assert_float(GlowModel.hash01(1, uid, C)).is_equal(GlowModel.hash01(1, uid, C))


func test_hashes_in_range_and_spread() -> void:
	var buckets := [0, 0, 0, 0]
	for uid in 400:
		var h := GlowModel.hash01(1, uid, Vector2i(uid % 7, uid % 5))
		assert_bool(h >= 0.0 and h < 1.0).is_true()
		buckets[mini(3, int(h * 4.0))] += 1
	for b: int in buckets:
		assert_int(b).is_between(60, 140)


func test_hashes_differ_per_index() -> void:
	assert_bool(GlowModel.hash01(1, 5, C) != GlowModel.hash01(2, 5, C)).is_true()
	assert_bool(GlowModel.hash01(2, 5, C) != GlowModel.hash01(3, 5, C)).is_true()


func test_thresholds_spread_windows_light_one_by_one() -> void:
	var lit := 0
	for uid in 200:
		if GlowModel.glow_level(uid, C, "apartment", 1, 1200, 0.6) > 0.0:
			lit += 1
	assert_int(lit).is_between(40, 190)
	for uid in 50:
		assert_float(GlowModel.glow_level(uid, C, "apartment", 1, 1200, 0.1)).is_equal(0.0)
		assert_float(GlowModel.glow_level(uid, C, "apartment", 1, 1200, 1.0)).is_equal(1.0)


func test_lobby_fixed_threshold_lights_first() -> void:
	assert_float(GlowModel.threshold(7, C, "lobby")).is_equal(0.35)
	assert_float(GlowModel.glow_level(7, C, "lobby", 0, 1100, 0.4)).is_greater(0.0)
	assert_float(GlowModel.glow_level(7, C, "lobby", 0, 1300, 1.0)).is_equal(1.0)


func test_never_lit_rooms() -> void:
	assert_float(GlowModel.glow_level(1, C, "emptyfloor", 1, 1300, 1.0)).is_equal(0.0)
	assert_float(GlowModel.glow_level(1, C, "office", 0, 1000, 1.0)).is_equal(0.0)  # vacant
	assert_float(GlowModel.glow_level(1, C, "apartment", 0, 1300, 1.0)).is_equal(0.0)
	assert_float(GlowModel.glow_level(1, C, "hotel_single", 0, 1300, 1.0)).is_equal(0.0)


func test_floor_escalator_hub_garden_rules() -> void:
	for id in ["floor", "escalator", "transit_hub", "sky_garden"]:
		assert_bool(GlowModel.has_glow(id)).is_true()
		assert_float(GlowModel.glow_level(1, C, id, 0, 600, 0.0)).is_equal(0.0)  # day: off
		assert_float(GlowModel.glow_level(1, C, id, 0, 0, 1.0)).is_greater(0.0)  # night: on even when empty
	assert_float(GlowModel.glow_level(1, C, "floor", 0, 0, 1.0)).is_equal_approx(0.3, 0.0001)  # subtle
	assert_float(GlowModel.glow_level(1, C, "escalator", 0, 0, 1.0)).is_equal_approx(0.8, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "transit_hub", 0, 0, 1.0)).is_equal_approx(0.9, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "sky_garden", 0, 0, 1.0)).is_equal_approx(0.9, 0.0001)


func test_always_rooms_levels() -> void:
	assert_float(GlowModel.glow_level(1, C, "stairs", 0, 0, 1.0)).is_equal_approx(0.7, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "security_post", 0, 0, 1.0)).is_equal_approx(0.8, 0.0001)


func test_bedtime_apartment() -> void:
	for uid in 100:
		var h3 := GlowModel.hash01(3, uid, C)
		var bed := 1350.0 + 150.0 * h3
		var wake := 330.0 + 60.0 * h3
		assert_bool(GlowModel.is_asleep(h3, 1320)).is_false()  # 22:00 always awake
		assert_bool(GlowModel.is_asleep(h3, int(bed) % 1440 + 1)).is_true()
		assert_bool(GlowModel.is_asleep(h3, 180)).is_true()  # 03:00 always asleep
		assert_bool(GlowModel.is_asleep(h3, int(wake) + 1)).is_false()
		if GlowModel.hash01(4, uid, C) >= 0.35:  # outside the TV / bedside-lamp subset: lights out
			assert_float(GlowModel.glow_level(uid, C, "apartment", 1, 180, 1.0)).is_equal(0.0)


func test_office_lit_while_worker_inside_dark_when_last_leaves() -> void:
	var lamps := 0
	for uid in 300:
		assert_float(GlowModel.glow_level(uid, C, "office", 3, 1000, 1.0)).is_equal(1.0)  # workers in
		assert_float(GlowModel.glow_level(uid, C, "office", 1, 1000, 1.0)).is_equal(1.0)  # last worker
		var empty := GlowModel.glow_level(uid, C, "office", 0, 1000, 1.0)  # 16:40, gone for lunch/early
		assert_float(empty).is_equal(0.0)
		var h4 := GlowModel.hash01(4, uid, C)
		var after := GlowModel.glow_level(uid, C, "office", 0, 1200, 1.0)  # 20:00 empty
		if h4 < GlowModel.LAMP_FRACTION:
			assert_float(after).is_equal(GlowModel.LAMP_LEVEL)
			lamps += 1
		elif h4 < GlowModel.LAMP_FRACTION + GlowModel.CLEANER_FRACTION:
			assert_float(after).is_equal(GlowModel.CLEANER_LEVEL)  # cleaner light, 19:00-21:00
		else:
			assert_float(after).is_equal(0.0)
	assert_int(lamps).is_between(10, 55)


func test_late_worker_keeps_office_lit() -> void:
	for uid in 100:
		assert_float(GlowModel.glow_level(uid, C, "office", 1, 1320, 1.0)).is_equal(1.0)  # 22:00
		assert_float(GlowModel.glow_level(uid, C, "office", 1, 120, 1.0)).is_equal(1.0)  # 02:00, someone is in


func test_desk_lamp_needs_lease_and_hours() -> void:
	var uid := _first_uid_with_h4(0.0, GlowModel.LAMP_FRACTION)
	assert_float(GlowModel.glow_level(uid, C, "office", 0, 1200, 1.0, true)).is_equal(GlowModel.LAMP_LEVEL)
	assert_float(GlowModel.glow_level(uid, C, "office", 0, 1200, 1.0, false)).is_equal(0.0)  # vacant
	assert_float(GlowModel.glow_level(uid, C, "office", 0, 1400, 1.0, true)).is_equal(0.0)  # after 23:00
	assert_float(GlowModel.glow_level(uid, C, "office", 0, 600, 1.0, true)).is_equal(0.0)  # in daytime


func test_cleaner_light_only_19_to_21() -> void:
	var uid := _first_uid_with_h4(GlowModel.LAMP_FRACTION, GlowModel.LAMP_FRACTION + GlowModel.CLEANER_FRACTION)
	assert_float(GlowModel.glow_level(uid, C, "office", 0, 1200, 1.0, false)).is_equal(GlowModel.CLEANER_LEVEL)
	assert_float(GlowModel.glow_level(uid, C, "office", 0, 1100, 1.0)).is_equal(0.0)  # 18:20
	assert_float(GlowModel.glow_level(uid, C, "office", 0, 1270, 1.0)).is_equal(0.0)  # 21:10


func test_snack_bar_follows_present_count() -> void:
	assert_float(GlowModel.glow_level(1, C, "snack_bar", 2, 1000, 1.0)).is_equal(1.0)
	assert_float(GlowModel.glow_level(1, C, "snack_bar", 0, 1000, 1.0)).is_equal(0.0)



func test_rules_cover_every_room_family() -> void:
	for id in ["office", "apartment", "hotel_single", "hotel_double", "hotel_penthouse", "snack_bar", "bistro",
			"boutique", "event_hall", "cinema", "clinic", "recycling_plant", "car_park", "cleaning_crew",
			"security_post", "sky_lobby", "lobby", "stairs"]:
		assert_bool(GlowModel.has_glow(id)).is_true()
	assert_bool(GlowModel.has_glow("slab_unknown")).is_false()


func test_presence_lights_empty_goes_dark_for_occupied_families() -> void:
	for id in ["snack_bar", "bistro", "boutique", "event_hall", "cinema", "cleaning_crew", "clinic"]:
		assert_float(GlowModel.glow_level(1, C, id, 2, 1200, 1.0)).is_equal(1.0)
		var empty := GlowModel.glow_level(1, C, id, 0, 600 if id == "cinema" else 1200, 1.0)
		assert_float(empty).is_less(0.35 + 0.0001)
	for id in ["snack_bar", "bistro", "boutique", "event_hall", "cleaning_crew"]:
		assert_float(GlowModel.glow_level(1, C, id, 0, 1200, 1.0)).is_equal(0.0)


func test_closing_up_window() -> void:
	assert_float(GlowModel.glow_level(1, C, "snack_bar", 0, 1200, 1.0, true, 5.0)).is_equal_approx(0.35, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "snack_bar", 0, 1200, 1.0, true, 29.0)).is_equal_approx(0.35, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "snack_bar", 0, 1200, 1.0, true, 31.0)).is_equal(0.0)
	assert_float(GlowModel.glow_level(1, C, "boutique", 0, 1200, 1.0, true, 10.0)).is_equal_approx(0.3, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "snack_bar", 3, 1200, 1.0, true, 5.0)).is_equal(1.0)  # someone in again
	assert_float(GlowModel.glow_level(1, C, "snack_bar", 0, 600, 0.0, true, 5.0)).is_equal(0.0)  # daylight


func test_cinema_marquee_and_clinic_night_light() -> void:
	assert_float(GlowModel.glow_level(1, C, "cinema", 0, 1200, 1.0)).is_equal_approx(0.25, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "cinema", 0, 1400, 1.0)).is_equal(0.0)
	assert_float(GlowModel.glow_level(1, C, "clinic", 0, 180, 1.0)).is_equal_approx(0.2, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "clinic", 0, 180, 0.0)).is_equal(0.0)


func test_steady_lamps() -> void:
	for id in ["car_park", "recycling_plant"]:
		assert_float(GlowModel.glow_level(1, C, id, 0, 0, 1.0)).is_equal_approx(0.6, 0.0001)
		assert_float(GlowModel.glow_level(1, C, id, 0, 0, 0.0)).is_equal(0.0)
	assert_float(GlowModel.glow_level(1, C, "sky_lobby", 0, 0, 1.0)).is_equal_approx(0.9, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "lobby", 0, 0, 1.0)).is_equal(1.0)


func test_apartment_tv_flicker_subset_after_bedtime() -> void:
	var tv := 0
	var seen := {}
	for uid in 400:
		var asleep := GlowModel.glow_level(uid, C, "apartment", 2, 180, 1.0)  # 03:00, residents home asleep
		if asleep > 0.0:
			tv += 1
			assert_float(asleep).is_between(0.9 - 0.1, 0.9 + 0.1)  # night_lamp level 0.9, flicker 0.2 => +-0.1
			assert_bool(GlowModel.hash01(4, uid, C) < 0.35).is_true()
			seen[snappedf(asleep, 0.001)] = true
		assert_float(GlowModel.glow_level(uid, C, "apartment", 0, 180, 1.0)).is_equal(0.0)  # out
	assert_int(tv).is_between(100, 180)
	assert_int(seen.size()).is_greater(5)


func test_hotel_bedside_lamp_and_penthouse_stays_lit_longer() -> void:
	var lamp := 0
	for uid in 300:
		assert_float(GlowModel.glow_level(uid, C, "hotel_single", 1, 1300, 1.0)).is_equal(1.0)  # 21:40 awake
		assert_float(GlowModel.glow_level(uid, C, "hotel_single", 0, 1300, 1.0)).is_equal(0.0)  # vacant or dirty
		var late := GlowModel.glow_level(uid, C, "hotel_double", 1, 180, 1.0)
		if late > 0.0:
			assert_float(late).is_equal_approx(0.2, 0.0001)
			lamp += 1
	assert_int(lamp).is_between(50, 130)
	for uid in 100:  # penthouse: bedtime and wake-up are 90 min later than a single room
		var h3 := GlowModel.hash01(3, uid, C)
		var bed := int(1350.0 + 150.0 * h3)
		assert_bool(GlowModel.is_asleep(h3, (bed + 1) % 1440)).is_true()
		assert_bool(GlowModel.is_asleep(h3, 1380 + 1, 90.0) and 1381 < bed + 90).is_false()
		assert_bool(GlowModel.is_asleep(h3, (bed + 91) % 1440, 90.0)).is_true()
		assert_bool(GlowModel.is_asleep(h3, (bed + 30) % 1440, 90.0)).is_false() if bed + 30 < bed + 90 and bed + 30 < 1440 else null


func _first_uid_with_h4(lo: float, hi: float) -> int:
	for uid in 2000:
		var h := GlowModel.hash01(4, uid, C)
		if h >= lo and h < hi:
			return uid
	return -1


func test_tint_pick_buckets() -> void:
	var seen := {}
	for uid in 200:
		seen[GlowModel.tint(uid, C, "office")] = true
	assert_int(seen.size()).is_equal(3)
	assert_bool(GlowModel.tint(1, C, "lobby").is_equal_approx(GlowModel.TINT_BRASS)).is_true()


func test_placeholder_mask_is_black_with_warm_light() -> void:
	var img := GlowLayer.build_placeholder(576, 224).get_image()
	assert_int(img.get_width()).is_equal(576)
	assert_bool(img.get_pixel(2, 2).is_equal_approx(Color(0, 0, 0, 1))).is_true()
	assert_bool(img.get_pixel(72, 45).is_equal_approx(Color("#E0A860"))).is_true()  # first window pane


func test_office_lit_by_day_with_worker_dark_when_empty() -> void:
	for uid in 50:
		var lit := GlowModel.glow_level(uid, C, "office", 2, 720, 0.0)  # 12:00
		assert_float(lit).is_equal_approx(0.55, 0.0001)
		assert_float(GlowModel.glow_level(uid, C, "office", 0, 720, 0.0)).is_equal(0.0)
		if GlowModel.hash01(4, uid, C) >= 0.18:  # no desk lamp / cleaner light
			assert_float(GlowModel.glow_level(uid, C, "office", 0, 180, 1.0)).is_equal(0.0)  # 03:00 empty


func test_office_day_level_blends_into_night() -> void:
	var th := GlowModel.threshold(3, C, "office")
	var mid := GlowModel.glow_level(3, C, "office", 1, 1000, th + 0.1)
	assert_float(mid).is_between(0.55, 1.0)


func test_homes_dark_by_day_lit_when_home_at_dusk() -> void:
	for id in ["apartment", "hotel_single", "hotel_penthouse"]:
		for uid in 50:
			assert_float(GlowModel.glow_level(uid, C, id, 1, 720, 0.0)).is_equal(0.0)  # 12:00 home, lights off
			assert_float(GlowModel.glow_level(uid, C, id, 0, 1230, 1.0)).is_equal(0.0)  # away, 20:30
	for uid in 50:
		if not GlowModel.is_asleep(GlowModel.hash01(3, uid, C), 1230):
			assert_float(GlowModel.glow_level(uid, C, "apartment", 1, 1230, 1.0)).is_equal(1.0)


func test_apartment_wake_window_lit_while_dark_then_off() -> void:
	for uid in 50:
		var wake := int(345.0 + 45.0 * GlowModel.hash01(3, uid, C)) + 1
		assert_int(wake).is_less(406)
		assert_float(GlowModel.glow_level(uid, C, "apartment", 1, wake, 1.0)).is_equal(1.0)  # still dark
		assert_float(GlowModel.glow_level(uid, C, "apartment", 1, 435, 0.35)).is_equal(0.0)  # 06:45 dawn d
		assert_float(GlowModel.glow_level(uid, C, "apartment", 1, 420, 0.3)).is_equal(0.0)  # 07:00


func test_staffed_workplaces_light_by_day_lobby_mild() -> void:
	for id in ["snack_bar", "bistro", "boutique", "cleaning_crew", "clinic", "event_hall", "cinema"]:
		assert_float(GlowModel.glow_level(1, C, id, 1, 720, 0.0)).is_greater(0.0)
		assert_float(GlowModel.glow_level(1, C, id, 0, 720, 0.0, true, 1.0e9)).is_equal(0.0)
	assert_float(GlowModel.glow_level(1, C, "lobby", 0, 720, 0.0)).is_equal_approx(0.25, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "stairs", 0, 720, 0.0)).is_equal(0.0)


func test_homes_dark_at_morning_and_noon_lit_evening_staggered() -> void:
	for id in ["apartment", "condo"]:
		assert_bool(GlowModel.has_glow(id)).is_true()
		var on_early := 0
		for uid in 100:
			assert_float(GlowModel.glow_level(uid, C, id, 1, 420, 0.3)).is_equal(0.0)  # 07:00
			assert_float(GlowModel.glow_level(uid, C, id, 1, 720, 0.0)).is_equal(0.0)  # 12:00
			assert_float(GlowModel.glow_level(uid, C, id, 1, 405, 0.35)).is_equal(0.0)  # 06:45
			assert_float(GlowModel.glow_level(uid, C, id, 1, 1260, 1.0)).is_equal(1.0)  # 21:00
			if GlowModel.glow_level(uid, C, id, 1, 1170, 0.55) > 0.0:  # 19:30
				on_early += 1
		assert_int(on_early).is_between(20, 80)


func test_wake_window_lit_at_0600_off_by_0645() -> void:
	for id in ["apartment", "condo"]:
		for uid in 100:
			var h3 := GlowModel.hash01(3, uid, C)
			var shift := 30.0 if id == "condo" else 0.0  # condo bed_shift moves bedtime and wake
			var lamp_fraction := 0.4 if id == "condo" else 0.35  # night_lamp.fraction per rule
			var wake := 345.0 + 45.0 * h3 + shift
			if wake > 361.0 and GlowModel.hash01(4, uid, C) >= lamp_fraction:  # still asleep at 06:00: lights out
				assert_float(GlowModel.glow_level(uid, C, id, 1, 360, 0.55)).is_equal(0.0)
			elif wake < 359.0:
				assert_float(GlowModel.glow_level(uid, C, id, 1, 360, 1.0)).is_equal(1.0)  # awake in the dark
			assert_float(GlowModel.glow_level(uid, C, id, 1, 405, 0.35)).is_equal(0.0)


func test_stairs_off_by_day_on_at_night() -> void:
	for uid in 50:
		assert_float(GlowModel.glow_level(uid, C, "stairs", 0, 420, 0.3)).is_equal(0.0)
		assert_float(GlowModel.glow_level(uid, C, "stairs", 0, 720, 0.0)).is_equal(0.0)
		assert_float(GlowModel.glow_level(uid, C, "stairs", 0, 1260, 1.0)).is_equal_approx(0.7, 0.0001)


func test_night_lamp_active_after_bedtime_subset_only() -> void:
	var on := 0
	for uid in 300:
		var in_subset := GlowModel.hash01(4, uid, C) < 0.35
		var active := GlowModel.night_lamp_active(uid, C, "apartment", 180, 1.0)
		assert_bool(active).is_equal(in_subset)
		on += 1 if active else 0
		assert_bool(GlowModel.night_lamp_active(uid, C, "apartment", 1200, 1.0)).is_false()  # evening
		assert_bool(GlowModel.night_lamp_active(uid, C, "office", 180, 1.0)).is_false()
	assert_int(on).is_between(80, 130)
