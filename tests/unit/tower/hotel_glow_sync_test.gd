extends GdUnitTestSuite
## Hotel room lights follow the in-room guests' PeopleView sleep window (same helper as homes); TV standby follows
## resident/guest sleep. Story type: Logic (BLOCKING).

const MPD: float = 1440.0
const DARK: float = 1.0
const CELL := Vector2i(5, 2)
const HOTELS: Array[String] = ["hotel_single", "hotel_double", "hotel_penthouse"]
const SETS: Array[PackedInt32Array] = [[11], [12], [345], [2048], [7, 9], [21, 22, 23]]


func _asleep(uids: PackedInt32Array, t: float) -> int:
	return 1 if PeopleView.all_asleep_time(uids, t, MPD) else 0


func test_hotel_rules_follow_residents() -> void:
	for d in HOTELS:
		assert_bool(GlowModel.follows_residents(d)).is_true()
		assert_bool(GlowModel.legacy_when_empty(d)).is_true()
	assert_bool(GlowModel.legacy_when_empty("apartment")).is_false()


func test_hotel_lights_off_minute_equals_guest_sleep_start() -> void:
	for d in HOTELS:
		for uids in SETS:
			var start := PeopleView.all_asleep_start_minute(uids)
			var first_off := -1
			for m in range(1200, 1440):
				var lvl := GlowModel.glow_level(900, CELL, d, 1, m, DARK, true, 1.0e9, _asleep(uids, float(m)))
				if lvl < 0.5:
					first_off = m
					break
			assert_int(first_off).is_equal(int(ceilf(start)))


func test_awake_guest_keeps_lights() -> void:
	for d in HOTELS:
		for m in [1100, 1250, 1300]:
			assert_float(GlowModel.glow_level(900, CELL, d, 1, m, DARK, true, 1.0e9, 0)).is_greater(0.9)


func test_vacant_room_stays_dark() -> void:
	for d in HOTELS:
		for m in range(0, 1440, 30):
			assert_float(GlowModel.glow_level(900, CELL, d, 0, m, DARK, false, 1.0e9, 0)).is_equal(0.0)
			assert_float(GlowModel.glow_level(900, CELL, d, 0, m, DARK, false, 1.0e9, 1)).is_equal(0.0)


func test_sleeping_guest_main_lights_off_unless_lamp() -> void:
	for d in HOTELS:
		for uids in SETS:
			for m in range(0, 1440, 10):
				var a := _asleep(uids, float(m))
				var lvl := GlowModel.glow_level(900, CELL, d, 1, m, DARK, true, 1.0e9, a)
				if a == 1 and not GlowModel.night_lamp_active(900, CELL, d, m, DARK, a):
					assert_float(lvl).is_equal(0.0)


func test_tv_standby_follows_resident_sleep() -> void:
	var uids := PackedInt32Array([3, 8])
	var start := PeopleView.all_asleep_start_minute(uids)
	assert_bool(DetailLayer.tv_residents_asleep(uids, 900, start + 1.0, 1380.0, 420.0, 45.0)).is_equal(PeopleView.all_asleep_time(uids, start + 1.0, MPD, 1380.0, 420.0, 45.0))
	assert_bool(DetailLayer.tv_residents_asleep(uids, 900, start - 30.0, 1380.0, 420.0, 45.0)).is_false()
	# No residents: the placement uid's own window (evidence towers).
	assert_bool(DetailLayer.tv_residents_asleep(PackedInt32Array(), 900, 1400.0, 1380.0, 420.0, 45.0)) \
			.is_equal(PeopleView.is_asleep_time(900, 1400.0, MPD, 1380.0, 420.0, 45.0))
