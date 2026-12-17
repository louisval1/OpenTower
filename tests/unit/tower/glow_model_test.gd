extends GdUnitTestSuite
## GlowModel pure gates. Story type: Logic (BLOCKING). Spec: design/quick-specs/day-night-lighting.md section 2.

const C := Vector2i(3, 2)


func test_deterministic() -> void:
	for uid in 20:
		var a := GlowModel.glow_level(uid, C, "office", true, 1000, 0.8)
		assert_float(GlowModel.glow_level(uid, C, "office", true, 1000, 0.8)).is_equal(a)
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
		if GlowModel.glow_level(uid, C, "apartment", true, 1200, 0.45) > 0.0:
			lit += 1
	assert_int(lit).is_between(40, 190)
	for uid in 50:
		assert_float(GlowModel.glow_level(uid, C, "apartment", true, 1200, 0.1)).is_equal(0.0)
		assert_float(GlowModel.glow_level(uid, C, "apartment", true, 1200, 1.0)).is_equal(1.0)


func test_lobby_fixed_threshold_lights_first() -> void:
	assert_float(GlowModel.threshold(7, C, "lobby")).is_equal(0.15)
	assert_float(GlowModel.glow_level(7, C, "lobby", false, 1100, 0.2)).is_greater(0.0)
	assert_float(GlowModel.glow_level(7, C, "lobby", false, 1300, 1.0)).is_equal(1.0)


func test_never_lit_rooms() -> void:
	assert_float(GlowModel.glow_level(1, C, "emptyfloor", true, 1300, 1.0)).is_equal(0.0)
	assert_float(GlowModel.glow_level(1, C, "floor", true, 1300, 1.0)).is_equal(0.0)
	assert_float(GlowModel.glow_level(1, C, "office", false, 1000, 1.0)).is_equal(0.0)  # vacant
	assert_float(GlowModel.glow_level(1, C, "apartment", false, 1300, 1.0)).is_equal(0.0)
	assert_float(GlowModel.glow_level(1, C, "hotel_single", false, 1300, 1.0)).is_equal(0.0)


func test_always_rooms_levels() -> void:
	assert_float(GlowModel.glow_level(1, C, "stairs", false, 0, 1.0)).is_equal_approx(0.7, 0.0001)
	assert_float(GlowModel.glow_level(1, C, "security_post", false, 0, 1.0)).is_equal_approx(0.8, 0.0001)


func test_bedtime_apartment() -> void:
	for uid in 100:
		var h3 := GlowModel.hash01(3, uid, C)
		var bed := 1350.0 + 150.0 * h3
		var wake := 330.0 + 60.0 * h3
		assert_bool(GlowModel.is_asleep(h3, 1320)).is_false()  # 22:00 always awake
		assert_bool(GlowModel.is_asleep(h3, int(bed) % 1440 + 1)).is_true()
		assert_bool(GlowModel.is_asleep(h3, 180)).is_true()  # 03:00 always asleep
		assert_bool(GlowModel.is_asleep(h3, int(wake) + 1)).is_false()
		assert_float(GlowModel.glow_level(uid, C, "apartment", true, 180, 1.0)).is_equal(0.0)


func test_office_shift_and_stragglers() -> void:
	var stragglers := 0
	for uid in 300:
		var h3 := GlowModel.hash01(3, uid, C)
		assert_float(GlowModel.glow_level(uid, C, "office", true, 1000, 1.0)).is_equal(1.0)  # on shift
		assert_float(GlowModel.glow_level(uid, C, "office", true, 300, 1.0)).is_equal(0.0)  # before shift
		var late := GlowModel.glow_level(uid, C, "office", true, 1200, 1.0)  # 20:00
		if h3 < 0.15:
			assert_float(late).is_equal(1.0)
			stragglers += 1
		else:
			assert_float(late).is_equal(0.0)
		assert_float(GlowModel.glow_level(uid, C, "office", true, 1400, 1.0)).is_equal(0.0)  # after 23:00
	assert_int(stragglers).is_between(20, 70)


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
