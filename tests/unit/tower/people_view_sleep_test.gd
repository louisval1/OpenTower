extends GdUnitTestSuite
## AR-023: residents sleep at night. Window boundaries with per-resident offsets, determinism, bed anchors, no-bed variants.
## Story type: Logic (BLOCKING).

const MPD: float = 1440.0
const UIDS: Array[int] = [1, 2, 3, 7, 19, 64, 101, 555, 1234, 99999]


func _variants() -> RoomVariants:
	return RoomVariants.load_from_file("res://assets/data/room_variants.json")


func test_offsets_stay_within_20_minutes() -> void:
	for uid in UIDS:
		assert_float(absf(PeopleView.sleep_bed_minute(uid) - PeopleView.SLEEP_BED_MIN)).is_less_equal(PeopleView.SLEEP_OFFSET_MIN)
		assert_float(absf(PeopleView.sleep_wake_minute(uid) - PeopleView.SLEEP_WAKE_MIN)).is_less_equal(PeopleView.SLEEP_OFFSET_MIN)


func test_window_boundaries_per_resident() -> void:
	for uid in UIDS:
		var bed := PeopleView.sleep_bed_minute(uid)
		var wake := PeopleView.sleep_wake_minute(uid)
		assert_bool(PeopleView.is_asleep_time(uid, bed - 0.5, MPD)).is_false()
		assert_bool(PeopleView.is_asleep_time(uid, bed + 0.5, MPD)).is_true()
		assert_bool(PeopleView.is_asleep_time(uid, wake - 0.5, MPD)).is_true()
		assert_bool(PeopleView.is_asleep_time(uid, wake + 0.5, MPD)).is_false()
		assert_bool(PeopleView.is_asleep_time(uid, 0.0, MPD)).is_true()  # midnight


func test_not_everyone_flips_at_once() -> void:
	var beds := {}
	for uid in UIDS:
		beds[snappedf(PeopleView.sleep_bed_minute(uid), 1.0)] = true
	assert_int(beds.size()).is_greater(5)


func test_awake_by_half_past_six_and_by_day() -> void:
	for uid in range(1, 300):
		assert_bool(PeopleView.is_asleep_time(uid, 450.0, MPD)).is_false()
		assert_bool(PeopleView.is_asleep_time(uid, 720.0, MPD)).is_false()
		assert_bool(PeopleView.is_asleep_time(uid, 1300.0, MPD)).is_false()


func test_window_repeats_on_later_days_and_is_deterministic() -> void:
	for uid in UIDS:
		assert_bool(PeopleView.is_asleep_time(uid, 3.0 * MPD + 120.0, MPD)).is_true()
		assert_bool(PeopleView.is_asleep_time(uid, 3.0 * MPD + 720.0, MPD)).is_false()
		assert_bool(PeopleView.is_asleep_time(uid, 500.0, MPD)).is_equal(PeopleView.is_asleep_time(uid, 500.0, MPD))


func test_bed_variants_sleep_at_the_bed_anchor() -> void:
	var rv := _variants()
	var out := PackedFloat64Array()
	var origin := 640.0
	for id: String in ["apartment", "hotel_single", "hotel_double", "hotel_penthouse", "penthouse_critic"]:
		for v in rv.count(id):
			var bed := rv.bed_anchor(id, v)
			if bed < 0.0:
				continue
			for uid in UIDS:
				var mode := PeopleView.sleep_life(uid, 2.0 * MPD + 120.0, MPD, origin, 896.0, bed, rv.bed_head_dir(id, v), out)
				assert_int(mode).is_equal(PeopleView.SleepMode.IN_BED)
				assert_float(out[0]).is_equal(origin + bed)


func test_a_variant_without_a_bed_never_lies() -> void:
	# No home variant lacks a bed any more (AR-024); an absent bed (< 0) still means standing, never lying.
	var out := PackedFloat64Array()
	for uid in UIDS:
		var mode := PeopleView.sleep_life(uid, 120.0, MPD, 0.0, 896.0, -1.0, -1, out)
		assert_int(mode).is_equal(PeopleView.SleepMode.STANDING)
		assert_float(out[0]).is_equal(448.0)


func test_every_apartment_and_condo_variant_has_a_bed() -> void:
	var rv := _variants()
	for id: String in ["apartment", "condo"]:
		for v in rv.count(id):
			if id == "apartment" and v in [2, 3]:  ## art has no bed: -1 keeps the resident standing (QA-PLAYTEST5 B6)
				assert_float(rv.bed_anchor(id, v)).is_less(0.0)
			else:
				assert_float(rv.bed_anchor(id, v)).is_greater(0.0)


func test_outside_the_window_is_awake() -> void:
	var rv := _variants()
	var out := PackedFloat64Array()
	for uid in UIDS:
		assert_int(PeopleView.sleep_life(uid, 720.0, MPD, 0.0, 896.0, rv.bed_anchor("apartment", 0), -1, out)).is_equal(PeopleView.SleepMode.AWAKE)


func test_every_listed_variant_has_bed_data() -> void:
	var rv := _variants()
	for id: String in PeopleView.HOME_RESIDENTIAL:
		for v in rv.count(id):
			assert_float(rv.bed_anchor(id, v)).is_not_equal(-99.0)
			assert_int(absi(rv.bed_head_dir(id, v))).is_equal(1)
	assert_float(rv.sleep_value("wake_minute", 0.0)).is_equal(390.0)


func test_breathing_cells_alternate_in_real_time() -> void:
	assert_int(PeopleView.sleep_cell(0, 2)).is_not_equal(PeopleView.sleep_cell(1500, 2))
	assert_int(PeopleView.sleep_cell(0, 2)).is_equal(PeopleView.sleep_cell(1499, 2))
