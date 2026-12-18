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
var RHYTHM := PackedFloat32Array([MPD, 1365.0, 345.0, 20.0, 720.0])
var COUCH := PackedFloat32Array([200.0])
var NO_COUCH := PackedFloat32Array()


func _pose(uid: int, t: float, zones: PackedFloat32Array, couch: PackedFloat32Array, bath: bool = true) -> Dictionary:
	return PeopleView.home_pose(uid, t, ORIGIN, WIDTH, true, true, PeopleView.HOME_WALK_PX_PER_MIN, couch,
			PackedInt32Array(), true, true, zones, RHYTHM, bath)


func _act(uid: int, t: float, zones: PackedFloat32Array = ZONES, couch: PackedFloat32Array = COUCH, household: bool = true,
		arrive: float = -1.0) -> int:
	var out := PackedFloat64Array()
	PeopleView.home_life(uid, t, ORIGIN, WIDTH, true, true, out, PeopleView.HOME_WALK_PX_PER_MIN, couch, PackedInt32Array(),
			household, true, zones, RHYTHM, true, arrive)
	return PeopleView.last_act


func _wake(uid: int) -> float:
	return MPD + PeopleView.sleep_wake_minute(uid, 345.0, 20.0)


func _bed(uid: int) -> float:
	return MPD + PeopleView.sleep_bed_minute(uid, 1365.0, 20.0)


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
				assert_bool(act in [PeopleView.HomeAct.COOK, PeopleView.HomeAct.DISHES,
						PeopleView.HomeAct.LAPTOP, PeopleView.HomeAct.PHONE]).is_false()  # the evening chain's TV is a standing TV with no couch, by design


func test_wake_chain_order_and_times() -> void:
	var want: Array[int] = [PeopleView.HomeAct.SHOWER, PeopleView.HomeAct.TOWEL, PeopleView.HomeAct.TEETH,
			PeopleView.HomeAct.FACE, PeopleView.HomeAct.COOK]
	var mins: Array[float] = [15.0, 10.0, 10.0, 10.0, 25.0]
	for uid in UIDS:
		var t := _wake(uid)
		for i in want.size():
			assert_int(_act(uid, t + 0.5)).is_equal(want[i])
			assert_int(_act(uid, t + mins[i] - 0.5)).is_equal(want[i])
			t += mins[i]
		assert_int(_act(uid, _wake(uid) - 0.5)).is_not_equal(PeopleView.HomeAct.SHOWER)
		var w := PeopleView.home_chain_window(uid, PeopleView.Chain.MORNING, ZONES, RHYTHM, true)
		assert_float(w.y - w.x).is_equal_approx(70.0, 0.01)


func test_chain_skips_absent_zones() -> void:
	var no_kitchen := PackedFloat32Array([-1.0, SHOWER, SINK])
	for uid in UIDS:
		var t := _wake(uid)
		assert_int(_act(uid, t + 46.0, no_kitchen)).is_not_equal(PeopleView.HomeAct.COOK)
		assert_int(_act(uid, t + 44.0, no_kitchen)).is_equal(PeopleView.HomeAct.FACE)
		var w := PeopleView.home_chain_window(uid, PeopleView.Chain.MORNING, no_kitchen, RHYTHM, true)
		assert_float(w.y - w.x).is_equal_approx(45.0, 0.01)
		var none := PeopleView.home_chain_window(uid, PeopleView.Chain.MORNING, NO_ZONES, RHYTHM, true)
		assert_float(none.y - none.x).is_equal(0.0)


func test_evening_chain_ends_at_bed_with_teeth() -> void:
	for uid in UIDS:
		var b := _bed(uid)
		assert_int(_act(uid, b - 0.5)).is_equal(PeopleView.HomeAct.TEETH)
		assert_int(_act(uid, b - 9.5)).is_equal(PeopleView.HomeAct.TEETH)
		assert_int(_act(uid, b - 12.0)).is_equal(PeopleView.HomeAct.DISHES)
		assert_int(_act(uid, b - 40.0)).is_equal(PeopleView.HomeAct.TV)
		assert_int(_act(uid, b - 99.0)).is_equal(PeopleView.HomeAct.TV)
		assert_int(_act(uid, b - 115.0)).is_equal(PeopleView.HomeAct.COOK)
		assert_int(_act(uid, b - 129.0)).is_equal(PeopleView.HomeAct.COOK)
		var w := PeopleView.home_chain_window(uid, PeopleView.Chain.EVENING, ZONES, RHYTHM, true)
		assert_float(w.y - w.x).is_equal_approx(130.0, 0.01)


func test_late_arrival_shrinks_the_evening() -> void:
	for uid in UIDS:
		var b := _bed(uid)
		# 60 min left: dishes dropped, TV at its 30 min floor, teeth stays
		var arrive := b - 60.0
		assert_int(_act(uid, b - 5.0, ZONES, COUCH, true, arrive)).is_equal(PeopleView.HomeAct.TEETH)
		assert_int(_act(uid, b - 15.0, ZONES, COUCH, true, arrive)).is_equal(PeopleView.HomeAct.TV)
		assert_int(_act(uid, b - 39.0, ZONES, COUCH, true, arrive)).is_equal(PeopleView.HomeAct.TV)
		assert_int(_act(uid, b - 55.0, ZONES, COUCH, true, arrive)).is_equal(PeopleView.HomeAct.COOK)
		for i in range(1, 60):
			assert_int(_act(uid, b - float(i) + 0.3, ZONES, COUCH, true, arrive)).is_not_equal(PeopleView.HomeAct.DISHES)
		# 100 min left: dishes stay, TV is the time left
		arrive = b - 100.0
		assert_int(_act(uid, b - 12.0, ZONES, COUCH, true, arrive)).is_equal(PeopleView.HomeAct.DISHES)
		var w := PeopleView.home_chain_window(uid, PeopleView.Chain.EVENING, ZONES, RHYTHM, true, true, arrive - MPD)
		assert_float(w.y - w.x).is_equal_approx(100.0, 0.01)
		# arrived before the chain would start: nominal
		var nominal := PeopleView.home_chain_window(uid, PeopleView.Chain.EVENING, ZONES, RHYTHM, true, true, b - 200.0 - MPD)
		assert_float(nominal.y - nominal.x).is_equal_approx(130.0, 0.01)


func test_midday_chain_cooks_then_tv() -> void:
	for uid in UIDS:
		var w := PeopleView.home_chain_window(uid, PeopleView.Chain.MIDDAY, ZONES, RHYTHM, true)
		assert_float(absf(w.x - 720.0)).is_less_equal(20.0 + 0.01)
		assert_int(_act(uid, MPD + w.x + 1.0)).is_equal(PeopleView.HomeAct.COOK)
		assert_int(_act(uid, MPD + w.x + 31.0)).is_equal(PeopleView.HomeAct.TV)
		assert_float(w.y - w.x).is_equal_approx(75.0, 0.01)


func test_every_resident_sees_shower_cook_tv_and_bed_in_a_day() -> void:
	for uid in range(1, 201):
		var seen := {}
		var t := _wake(uid)
		var end := t + MPD
		while t < end:
			if PeopleView.is_asleep_time(uid, t, MPD, 1365.0, 345.0, 20.0):
				seen["bed"] = true
			else:
				seen[_act(uid, t)] = true
			t += 5.0
		assert_bool(seen.has(PeopleView.HomeAct.SHOWER)).is_true()
		assert_bool(seen.has(PeopleView.HomeAct.COOK)).is_true()
		assert_bool(seen.has(PeopleView.HomeAct.TV)).is_true()
		assert_bool(seen.has("bed")).is_true()


func test_hotel_guests_wash_and_sit_but_never_cook() -> void:
	var hotel_zones := PackedFloat32Array([-1.0, SHOWER, SINK])
	for uid in range(1, 201):
		var seen := {}
		var t := _wake(uid)
		while t < _wake(uid) + MPD:
			if not PeopleView.is_asleep_time(uid, t, MPD, 1365.0, 345.0, 20.0):
				seen[_act(uid, t, hotel_zones, COUCH, false)] = true
			t += 5.0
		assert_bool(seen.has(PeopleView.HomeAct.COOK)).is_false()
		assert_bool(seen.has(PeopleView.HomeAct.DISHES)).is_false()
		assert_bool(seen.has(PeopleView.HomeAct.TV)).is_false()
		assert_bool(seen.has(PeopleView.HomeAct.SHOWER)).is_true()
		assert_bool(seen.has(PeopleView.HomeAct.REST_SIT)).is_true()
		var m := PeopleView.home_chain_window(uid, PeopleView.Chain.MORNING, hotel_zones, RHYTHM, true, false)
		assert_float(m.y - m.x).is_equal_approx(45.0, 0.01)  # wash steps only


func test_chain_acts_never_leak_into_free_time() -> void:
	for uid in UIDS:
		var wins: Array[Vector2] = []
		for kind in 3:
			wins.append(PeopleView.home_chain_window(uid, kind, ZONES, RHYTHM, true))
		var t := MPD
		while t < 2.0 * MPD:
			var m := t - MPD
			var inside := false
			for w in wins:
				if m >= w.x and m < w.y:
					inside = true
			var act := _act(uid, t)
			if not inside:
				assert_bool(act >= PeopleView.HomeAct.SHOWER).is_false()  # wash acts only exist inside the morning/evening chains
				assert_bool(act == PeopleView.HomeAct.TEETH).is_false()
			t += 1.7


func test_missing_bath_sheet_idles_at_the_zone_spot() -> void:
	for uid in UIDS:
		var t := _wake(uid) + 25.0 + 8.0  # TEETH step, past the walk
		var p := _pose(uid, t, ZONES, COUCH, false)
		assert_int(p["cell_kind"]).is_not_equal(PeopleView.HomeKind.BATH_SHEET)
		assert_bool(p["cell_kind"] == PeopleView.HomeKind.ANIM_SHEET).is_true()


func test_continuous_and_deterministic() -> void:
	var step := 0.05
	var max_dx := PeopleView.HOME_WALK_PX_PER_MIN * step + 0.01
	for uid in UIDS:
		var base := MPD + 330.0
		var prev: float = _pose(uid, base, ZONES, COUCH)["x"]
		for i in range(1, 40000):
			var t := base + float(i) * step
			var x: float = _pose(uid, t, ZONES, COUCH)["x"]
			assert_float(absf(x - prev)).is_less_equal(max_dx)
			prev = x
		assert_dict(_pose(uid, 777.7, ZONES, COUCH)).is_equal(_pose(uid, 777.7, ZONES, COUCH))


func test_zones_loaded_from_json() -> void:
	var rv := RoomVariants.load_from_file("res://assets/data/room_variants.json")
	assert_int(rv.zone_pack("apartment", 0).size()).is_equal(3)
	assert_float(rv.bed_anchor("apartment", 6)).is_equal(717.0)
	assert_int(rv.zone_couch("apartment", 2).size()).is_equal(1)
	for id: String in ["apartment", "condo"]:
		for v in rv.count(id):
			assert_int(rv.zone_pack(id, v).size()).is_equal(3)  # bed, kitchen and shower all present
	assert_int(rv.zone_pack("office", 0).size()).is_equal(0)
