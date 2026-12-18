extends GdUnitTestSuite
## AR-024 home zones: activities happen at their zone x, an absent zone is never used, the wake and bed chains are ordered.

const ORIGIN := 640.0
const WIDTH := 896.0
const MPD := 1440.0
const KITCHEN := 700.0
const SHOWER := 400.0
const SINK := 450.0
const UIDS: Array[int] = [1, 7, 42, 99, 1234]
var ZONES := PackedFloat32Array([KITCHEN, SHOWER, SINK])
var NO_ZONES := PackedFloat32Array([-1.0, -1.0, -1.0])
var RHYTHM := PackedFloat32Array([MPD, 1380.0, 390.0, 45.0])
var COUCH := PackedFloat32Array([200.0])
var NO_COUCH := PackedFloat32Array()


func _pose(uid: int, t: float, zones: PackedFloat32Array, couch: PackedFloat32Array, bath: bool = true) -> Dictionary:
	return PeopleView.home_pose(uid, t, ORIGIN, WIDTH, true, true, PeopleView.HOME_WALK_PX_PER_MIN, couch,
			PackedInt32Array(), true, true, zones, RHYTHM, bath)


func _wake_segment(uid: int, day: int) -> int:
	return PeopleView._home_first_segment_at(uid, float(day) * MPD + PeopleView.sleep_wake_minute(uid, 390.0, 45.0))


func test_activities_only_at_their_zone_x() -> void:
	for uid in UIDS:
		for i in 3000:
			var p := _pose(uid, 400.0 + float(i) * 0.31, ZONES, COUCH)
			var f: int = p["frame"]
			if p["cell_kind"] == PeopleView.HomeKind.BATH_SHEET:
				var act := PeopleView.HomeAct.SHOWER + f / PeopleView.BATH_CELL_STEP
				assert_float(p["x"]).is_equal(ORIGIN + (SHOWER if act == PeopleView.HomeAct.SHOWER else SINK))
			elif p["cell_kind"] == PeopleView.HomeKind.HOME2_SHEET:
				var act := PeopleView.HomeAct.COOK + f / PeopleView.HOME2_CELL_STEP
				if act == PeopleView.HomeAct.COOK or act == PeopleView.HomeAct.DISHES:
					assert_float(p["x"]).is_equal(ORIGIN + KITCHEN)
				elif act == PeopleView.HomeAct.TV or act == PeopleView.HomeAct.LAPTOP or act == PeopleView.HomeAct.PHONE:
					assert_float(p["x"]).is_equal(ORIGIN + 200.0)


func test_absent_zone_is_never_chosen() -> void:
	for uid in UIDS:
		for i in 4000:
			var p := _pose(uid, float(i) * 0.37, NO_ZONES, NO_COUCH)
			assert_int(p["cell_kind"]).is_not_equal(PeopleView.HomeKind.BATH_SHEET)
			if p["cell_kind"] == PeopleView.HomeKind.HOME2_SHEET:
				var act := PeopleView.HomeAct.COOK + int(p["frame"]) / PeopleView.HOME2_CELL_STEP
				assert_bool(act in [PeopleView.HomeAct.COOK, PeopleView.HomeAct.DISHES, PeopleView.HomeAct.TV,
						PeopleView.HomeAct.LAPTOP, PeopleView.HomeAct.PHONE]).is_false()


func test_wake_chain_order() -> void:
	var want: Array[int] = [PeopleView.HomeAct.SHOWER, PeopleView.HomeAct.TOWEL, PeopleView.HomeAct.TEETH,
			PeopleView.HomeAct.FACE, PeopleView.HomeAct.COOK]
	for uid in UIDS:
		for day in 3:
			var k0 := _wake_segment(uid, day)
			for i in want.size():
				assert_int(PeopleView.home_rhythm_act(uid, k0 + i, ZONES, RHYTHM, true)).is_equal(want[i])
			assert_int(PeopleView.home_rhythm_act(uid, k0 - 1, ZONES, RHYTHM, true)).is_equal(-1)


func test_chain_skips_absent_zones() -> void:
	var no_kitchen := PackedFloat32Array([-1.0, SHOWER, SINK])
	for uid in UIDS:
		var k0 := _wake_segment(uid, 1)
		assert_int(PeopleView.home_rhythm_act(uid, k0 + 3, no_kitchen, RHYTHM, true)).is_equal(PeopleView.HomeAct.FACE)
		assert_int(PeopleView.home_rhythm_act(uid, k0 + 4, no_kitchen, RHYTHM, true)).is_equal(-1)
		assert_int(PeopleView.home_rhythm_act(uid, k0, NO_ZONES, RHYTHM, true)).is_equal(-1)


func test_evening_chain_ends_with_teeth_before_bed() -> void:
	for uid in UIDS:
		var kb := PeopleView._home_first_segment_at(uid, MPD + PeopleView.sleep_bed_minute(uid, 1380.0, 45.0))
		assert_int(PeopleView.home_rhythm_act(uid, kb - 1, ZONES, RHYTHM, true)).is_equal(PeopleView.HomeAct.TEETH)
		assert_int(PeopleView.home_rhythm_act(uid, kb - 2, ZONES, RHYTHM, true)).is_equal(PeopleView.HomeAct.DISHES)
		assert_int(PeopleView.home_rhythm_act(uid, kb - 3, ZONES, RHYTHM, true)).is_equal(PeopleView.HomeAct.READ)
		assert_int(PeopleView.home_rhythm_act(uid, kb - 5, ZONES, RHYTHM, true)).is_equal(PeopleView.HomeAct.COOK)
		assert_int(PeopleView.home_rhythm_act(uid, kb - 6, ZONES, RHYTHM, true)).is_equal(-1)


func test_missing_bath_sheet_idles_at_the_zone_spot() -> void:
	for uid in UIDS:
		var k0 := _wake_segment(uid, 1)
		var t := PeopleView.home_segment_start(uid, k0 + 2) + 2.9  # TEETH segment, past the walk
		var p := _pose(uid, t, ZONES, COUCH, false)
		assert_int(p["cell_kind"]).is_not_equal(PeopleView.HomeKind.BATH_SHEET)
		assert_bool(p["cell_kind"] == PeopleView.HomeKind.ANIM_SHEET).is_true()


func test_continuous_and_deterministic() -> void:
	var step := 0.05
	var max_dx := PeopleView.HOME_WALK_PX_PER_MIN * step + 0.01
	for uid in UIDS:
		var prev: float = _pose(uid, 300.0, ZONES, COUCH)["x"]
		for i in range(1, 6000):
			var t := 300.0 + float(i) * step
			var x: float = _pose(uid, t, ZONES, COUCH)["x"]
			assert_float(absf(x - prev)).is_less_equal(max_dx)
			prev = x
		assert_dict(_pose(uid, 777.7, ZONES, COUCH)).is_equal(_pose(uid, 777.7, ZONES, COUCH))


func test_zones_loaded_from_json() -> void:
	var rv := RoomVariants.load_from_file("res://assets/data/room_variants.json")
	assert_int(rv.zone_pack("apartment", 0).size()).is_equal(3)
	assert_float(rv.bed_anchor("apartment", 2)).is_equal(307.0)
	assert_int(rv.zone_couch("apartment", 2).size()).is_equal(1)
	for id: String in ["apartment", "condo"]:
		for v in rv.count(id):
			assert_int(rv.zone_pack(id, v).size()).is_equal(3)  # bed, kitchen and shower all present
	assert_int(rv.zone_pack("office", 0).size()).is_equal(0)
