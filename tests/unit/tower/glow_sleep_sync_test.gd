extends GdUnitTestSuite
## Home main lights follow the residents' PeopleView sleep window (shared helper PeopleView.all_asleep_time).
## Story type: Logic (BLOCKING).

const MPD: float = 1440.0
const DARK: float = 1.0
const CELL := Vector2i(3, 4)
const SETS: Array[PackedInt32Array] = [[1], [2], [7], [19], [64], [555], [1234], [99999], [3, 8], [5, 6, 77]]


func _asleep(uids: PackedInt32Array, t: float) -> int:
	return 1 if PeopleView.all_asleep_time(uids, t, MPD) else 0


func test_lights_off_minute_equals_resident_sleep_start() -> void:
	for uids in SETS:
		var start := PeopleView.all_asleep_start_minute(uids)
		var first_off := -1
		for m in range(1200, 1440):
			var lvl := GlowModel.glow_level(900, CELL, "apartment", 1, m, DARK, true, 1.0e9, _asleep(uids, float(m)))
			if lvl < 0.5:
				first_off = m
				break
		# Lights are on just before the last resident lies down, and below main-light level from the first whole minute after.
		assert_int(first_off).is_equal(int(ceilf(start)))


func test_main_lights_zero_whenever_residents_asleep() -> void:
	for uids in SETS:
		for m in range(0, 1440):
			var asleep := _asleep(uids, float(m))
			var lvl := GlowModel.glow_level(900, CELL, "apartment", 1, m, DARK, true, 1.0e9, asleep)
			if asleep == 1:
				var lamp := GlowModel.night_lamp_active(900, CELL, "apartment", m, DARK, asleep)
				if not lamp:
					assert_float(lvl).is_equal(0.0)
				else:
					assert_float(lvl).is_less(0.95)  # bedside / TV only, never the main-lights level 1.0
			else:
				assert_bool(GlowModel.night_lamp_active(900, CELL, "apartment", m, DARK, asleep)).is_false()


func test_unknown_residents_keep_legacy_hash() -> void:
	var a := GlowModel.glow_level(900, CELL, "apartment", 1, 1400, DARK)
	var b := GlowModel.glow_level(900, CELL, "apartment", 1, 1400, DARK, true, 1.0e9, -1)
	assert_float(a).is_equal(b)


func test_hotel_unknown_guest_keeps_legacy_hash() -> void:
	var legacy := GlowModel.glow_level(900, CELL, "hotel_single", 1, 1400, DARK)
	assert_float(GlowModel.glow_level(900, CELL, "hotel_single", 1, 1400, DARK, true, 1.0e9, -1)).is_equal(legacy)


func test_all_residents_must_sleep() -> void:
	var uids := PackedInt32Array([3, 8])
	var one := PeopleView.sleep_bed_minute(3)
	var other := PeopleView.sleep_bed_minute(8)
	var mid := (minf(one, other) + maxf(one, other)) * 0.5
	if absf(one - other) > 1.0:
		assert_bool(PeopleView.all_asleep_time(uids, mid, MPD)).is_false()
	assert_bool(PeopleView.all_asleep_time(PackedInt32Array(), 1430.0, MPD)).is_false()
