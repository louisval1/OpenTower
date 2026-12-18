extends GdUnitTestSuite
## AR-021 home-life: PeopleView.home_pose is a pure, continuous, deterministic schedule of a resident at home.

const ORIGIN := 640.0
const WIDTH := 896.0  ## an apartment, 14 cells
const MARGIN := PeopleView.HOME_MARGIN_PX
const VARIANTS_PATH := "res://assets/data/room_variants.json"
const HOME_WIDTH_PX := {"apartment": 896, "condo": 512, "hotel_single": 256, "hotel_double": 384, "hotel_penthouse": 640, "penthouse_critic": 768}
var SIT_ANCHORS := PackedFloat32Array([200.0, 600.0])
var SIT_FACINGS := PackedInt32Array([1, -1])


func test_deterministic() -> void:
	for t in [0.0, 13.7, 500.25, 1234.5]:
		assert_dict(PeopleView.home_pose(7, t, ORIGIN, WIDTH, true)).is_equal(PeopleView.home_pose(7, t, ORIGIN, WIDTH, true))


func test_x_stays_inside_margins() -> void:
	for uid in [1, 2, 99, 12345]:
		for i in 2000:
			var x: float = PeopleView.home_pose(uid, float(i) * 0.37, ORIGIN, WIDTH, true)["x"]
			assert_float(x).is_between(ORIGIN + MARGIN - 0.001, ORIGIN + WIDTH - MARGIN + 0.001)


func test_segments_last_two_to_five_minutes() -> void:
	for uid in [3, 4, 5]:
		for k in 300:
			var d := PeopleView.home_segment_start(uid, k + 1) - PeopleView.home_segment_start(uid, k)
			assert_float(d).is_between(2.0 - 0.0001, 5.0 + 0.0001)


func test_continuous_across_segment_boundaries() -> void:
	var eps := 0.001
	var max_step := PeopleView.HOME_WALK_PX_PER_MIN * eps + 0.01
	for uid in [1, 8, 21]:
		for k in range(1, 120):
			var tb := PeopleView.home_segment_start(uid, k)
			for dt in [-0.5, 0.0, 0.2]:
				var a: float = PeopleView.home_pose(uid, tb + dt, ORIGIN, WIDTH, true)["x"]
				var b: float = PeopleView.home_pose(uid, tb + dt + eps, ORIGIN, WIDTH, true)["x"]
				assert_float(absf(b - a)).is_less_equal(max_step)


func test_different_uids_desync() -> void:
	var differing := 0
	for t in range(0, 600, 7):
		var a := PeopleView.home_pose(10, float(t), ORIGIN, WIDTH, true)
		var b := PeopleView.home_pose(11, float(t), ORIGIN, WIDTH, true)
		if a["x"] != b["x"] or a["frame"] != b["frame"]:
			differing += 1
	assert_int(differing).is_greater(60)


func test_segment_mix_covers_every_activity() -> void:
	var seen := {}
	for uid in range(1, 6):
		for k in 200:
			seen[PeopleView.home_segment_act(uid, k)] = true
	assert_int(seen.size()).is_equal(PeopleView.HomeAct.LAPTOP + 1)  # SHOWER..FACE come only from the zone rhythm


func test_rest_share_is_about_fifteen_percent() -> void:
	var rest := 0
	for k in 4000:
		if PeopleView.home_segment_act(5, k) == PeopleView.HomeAct.REST_SIT:
			rest += 1
	assert_float(float(rest) / 4000.0).is_between(0.11, 0.19)


func test_home_sheet_used_when_present() -> void:
	var kinds := {}
	for i in 3000:
		kinds[PeopleView.home_pose(2, float(i) * 0.5, ORIGIN, WIDTH, true, true)["cell_kind"]] = true
	assert_bool(kinds.has(PeopleView.HomeKind.HOME_SHEET)).is_true()


func test_fallback_without_home_sheet_never_uses_home_cells_and_still_varies() -> void:
	var kinds := {}
	var frames := {}
	for uid in range(1, 4):
		for i in 3000:
			var p := PeopleView.home_pose(uid, float(i) * 0.5, ORIGIN, WIDTH, true, false, PeopleView.HOME_WALK_PX_PER_MIN, SIT_ANCHORS, SIT_FACINGS)
			kinds[p["cell_kind"]] = true
			frames[Vector2i(p["cell_kind"], p["frame"])] = true
	assert_bool(kinds.has(PeopleView.HomeKind.HOME_SHEET)).is_false()
	assert_bool(kinds.has(PeopleView.HomeKind.OLD_SHEET)).is_true()  # sit pose
	assert_bool(kinds.has(PeopleView.HomeKind.ANIM_SHEET)).is_true()  # idle / walk poses
	assert_int(frames.size()).is_greater(2)


func test_walk_frames_in_range_and_not_residential_is_standing_idle() -> void:
	for i in 2000:
		var p := PeopleView.home_pose(6, float(i) * 0.31, ORIGIN, WIDTH, true)
		if p["cell_kind"] == PeopleView.HomeKind.HOME_SHEET:
			assert_int(p["frame"]).is_between(0, 11)
		elif p["cell_kind"] == PeopleView.HomeKind.ANIM_SHEET:
			assert_int(p["frame"]).is_between(0, 9)
	var q := PeopleView.home_pose(6, 5.0, ORIGIN, WIDTH, false)
	assert_int(q["cell_kind"]).is_equal(PeopleView.HomeKind.ANIM_SHEET)
	assert_int(q["frame"]).is_between(PeopleView.A_IDLE_FIRST, PeopleView.A_IDLE_FIRST + 1)


func test_residential_ids() -> void:
	for id in ["apartment", "condo", "hotel_single", "hotel_double", "hotel_penthouse", "penthouse_critic"]:
		assert_bool(PeopleView.is_home_room(id)).is_true()
	for id in ["cinema", "office", "snack_bar"]:
		assert_bool(PeopleView.is_home_room(id)).is_false()


## Every pose drawn on the old sheet (the only sit frame) must sit exactly on a seat anchor, facing the anchor's way.
func _assert_sits_only_on_anchors(uid: int, origin: float, width: float, anchors: PackedFloat32Array, facings: PackedInt32Array) -> int:
	var sits := 0
	for i in 1500:
		var p := PeopleView.home_pose(uid, float(i) * 0.41, origin, width, true, true, PeopleView.HOME_WALK_PX_PER_MIN, anchors, facings)
		if p["cell_kind"] != PeopleView.HomeKind.OLD_SHEET:
			continue
		sits += 1
		var found := -1
		for j in anchors.size():
			if absf(float(p["x"]) - (origin + anchors[j])) < 0.001:
				found = j
		assert_int(found).is_greater_equal(0)
		if found >= 0 and RoomVariants.has_seat_facing(facings, found):
			assert_bool(p["flip"]).is_equal(RoomVariants.seat_faces_left(facings, found))
	return sits


func test_no_sit_pose_off_an_anchor_for_every_home_variant() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	for id: String in HOME_WIDTH_PX:
		assert_int(rv.count(id)).is_greater(0)
		for v in rv.count(id):
			var anchors := rv.seat_anchors(id, v)
			var facings := rv.seat_facings(id, v)
			assert_int(facings.size()).is_equal(anchors.size())
			var width := float(HOME_WIDTH_PX[id])
			for a in anchors:
				assert_float(a).is_between(0.0, width)
			var sits := 0
			for uid in [1, 2, 3, 5, 8, 13]:
				sits += _assert_sits_only_on_anchors(uid, ORIGIN, width, anchors, facings)
			if not anchors.is_empty():
				assert_int(sits).is_greater(0)  # furniture exists, so residents do sit on it


func test_empty_anchor_variant_never_sits() -> void:
	for uid in range(1, 12):
		for i in 1500:
			var p := PeopleView.home_pose(uid, float(i) * 0.41, ORIGIN, WIDTH, true)
			assert_int(p["cell_kind"]).is_not_equal(PeopleView.HomeKind.OLD_SHEET)
	assert_int(PeopleView.home_effective_act(4, 0, PackedFloat32Array())).is_not_equal(PeopleView.HomeAct.REST_SIT)


func test_walk_to_anchor_is_continuous() -> void:
	var eps := 0.001
	var max_step := PeopleView.HOME_WALK_PX_PER_MIN * eps + 0.01
	for uid in [1, 8, 21]:
		for k in range(1, 120):
			var tb := PeopleView.home_segment_start(uid, k)
			for dt in [-0.5, 0.0, 0.2]:
				var a: float = PeopleView.home_pose(uid, tb + dt, ORIGIN, WIDTH, true, true, PeopleView.HOME_WALK_PX_PER_MIN, SIT_ANCHORS, SIT_FACINGS)["x"]
				var b: float = PeopleView.home_pose(uid, tb + dt + eps, ORIGIN, WIDTH, true, true, PeopleView.HOME_WALK_PX_PER_MIN, SIT_ANCHORS, SIT_FACINGS)["x"]
				assert_float(absf(b - a)).is_less_equal(max_step)


func test_unseated_users_stand_instead_of_sitting() -> void:
	assert_int(PeopleView.frame_index(Person.State.USING, 0, 0.0, false)).is_equal(PeopleView.F_STAND)
	assert_int(PeopleView.frame_index(Person.State.USING, 3, 0.0, false)).is_equal(PeopleView.F_STAND_SLUMP)
	for act in [PeopleView.ACT_WORK, PeopleView.ACT_EAT, PeopleView.ACT_REST, PeopleView.ACT_UNKNOWN]:
		assert_int(PeopleView.anim_cell(Person.State.USING, act, 0.0, 0.0, 3, false)).is_between(PeopleView.A_IDLE_FIRST, PeopleView.A_IDLE_FIRST + 1)


## AR-022 wave 2 --------------------------------------------------------------

func _wave2_kinds(uid_count: int, household: bool, has_home2: bool, anchors: PackedFloat32Array = PackedFloat32Array()) -> Dictionary:
	var frames := {}  ## HomeAct-derived home2 frame -> true
	for uid in range(1, uid_count + 1):
		for i in 1500:
			var p := PeopleView.home_pose(uid, float(i) * 0.5, ORIGIN, WIDTH, true, true, PeopleView.HOME_WALK_PX_PER_MIN,
					anchors, PackedInt32Array(), household, has_home2)
			if p["cell_kind"] == PeopleView.HomeKind.HOME2_SHEET:
				frames[p["frame"]] = true
	return frames


func test_all_wave2_activities_appear_in_a_household_room() -> void:
	var frames := _wave2_kinds(6, true, true)
	for act in range(PeopleView.HomeAct.COOK, PeopleView.HomeAct.LAPTOP + 1):
		assert_bool(frames.has((act - PeopleView.HomeAct.COOK) * PeopleView.HOME2_CELL_STEP) or frames.has((act - PeopleView.HomeAct.COOK) * PeopleView.HOME2_CELL_STEP + 1)).is_true()
	for f in frames:
		assert_int(f).is_between(0, 19)


func test_hotel_rooms_get_only_the_open_wave2_activities() -> void:
	var allowed := {}
	for act in [PeopleView.HomeAct.PHONE, PeopleView.HomeAct.TV, PeopleView.HomeAct.YOGA, PeopleView.HomeAct.WINDOW_GAZE, PeopleView.HomeAct.LAPTOP]:
		allowed[(act - PeopleView.HomeAct.COOK) * 2] = true
		allowed[(act - PeopleView.HomeAct.COOK) * 2 + 1] = true
	var frames := _wave2_kinds(6, false, true)
	assert_int(frames.size()).is_greater(0)
	for f in frames:
		assert_bool(allowed.has(f)).is_true()


func test_household_room_ids() -> void:
	assert_bool(PeopleView.is_household_room("apartment")).is_true()
	assert_bool(PeopleView.is_household_room("condo")).is_true()
	assert_bool(PeopleView.is_household_room("hotel_single")).is_false()


func test_missing_home2_sheet_falls_back_to_wave1() -> void:
	assert_int(_wave2_kinds(6, true, false).size()).is_equal(0)
	for uid in range(1, 5):
		for k in 300:
			var act := PeopleView.home_effective_act(uid, k, SIT_ANCHORS, true, false)
			assert_bool(act < PeopleView.HomeAct.COOK).is_true()


func test_tv_and_laptop_never_over_a_seat_anchor() -> void:
	var checked := 0
	for uid in range(1, 12):
		for i in 3000:
			var p := PeopleView.home_pose(uid, float(i) * 0.37, ORIGIN, WIDTH, true, true, PeopleView.HOME_WALK_PX_PER_MIN, SIT_ANCHORS, SIT_FACINGS, true, true)
			if p["cell_kind"] == PeopleView.HomeKind.HOME2_SHEET and p["frame"] / 2 in [3, 9]:
				checked += 1
				for a in SIT_ANCHORS:
					assert_float(absf(float(p["x"]) - (ORIGIN + a))).is_greater_equal(PeopleView.HOME_SEAT_CLEAR_PX - 0.01)
	assert_int(checked).is_greater(0)


# --- People audit fixes 3 and 6 (design: production/polish/audit-people.md) ---

func test_hotel_guest_never_sweeps_or_waters_plants() -> void:
	for uid in range(1, 40):
		for k in 400:
			var act := PeopleView.home_effective_act(uid, k, SIT_ANCHORS, false, true)
			assert_bool(act != PeopleView.HomeAct.SWEEP and act != PeopleView.HomeAct.WATER_PLANTS).is_true()


func test_household_room_still_gets_sweep() -> void:
	var seen := false
	for uid in range(1, 40):
		for k in 400:
			if PeopleView.home_effective_act(uid, k, SIT_ANCHORS, true, true) == PeopleView.HomeAct.SWEEP:
				seen = true
	assert_bool(seen).is_true()


func test_staff_guard_critic_skip_home_life_and_staff_guard_skip_seats() -> void:
	for r in ["staff", "guard", "critic"]:
		assert_bool(PeopleView.role_skips_home_life(r)).is_true()
	for r in ["", "guest", "visitor", "worker", "resident"]:
		assert_bool(PeopleView.role_skips_home_life(r)).is_false()
		assert_bool(PeopleView.role_skips_seats(r)).is_false()
	assert_bool(PeopleView.role_skips_seats("staff")).is_true()
	assert_bool(PeopleView.role_skips_seats("guard")).is_true()
	assert_bool(PeopleView.role_skips_seats("critic")).is_false()


func test_walk_phase_offset_is_per_uid_and_in_one_cycle() -> void:
	var distinct := {}
	for uid in range(1, 30):
		var o := PeopleView.walk_phase_offset_px(uid)
		assert_float(o).is_between(0.0, PeopleView.anim_walk_cycle_px)
		assert_float(PeopleView.walk_phase_offset_px(uid)).is_equal(o)
		distinct[o] = true
	assert_int(distinct.size()).is_greater(10)


func test_walkers_at_same_x_do_not_all_share_a_frame() -> void:
	var frames := {}
	for uid in range(1, 30):
		frames[PeopleView.anim_cell(Person.State.WALKING, 0, 500.0, 0.0, uid)] = true
	assert_int(frames.size()).is_greater(3)


func test_office_variant_six_has_meeting_room_chairs_sorted() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	var a := rv.seat_anchors("office", 6)
	assert_int(a.size()).is_equal(5)
	for i in range(1, a.size()):
		assert_float(a[i]).is_greater(a[i - 1])


func before_test() -> void:
	PeopleView.apply_cadence(null)
