extends GdUnitTestSuite
## AR-021 home-life: PeopleView.home_pose is a pure, continuous, deterministic schedule of a resident at home.

const ORIGIN := 640.0
const WIDTH := 896.0  ## an apartment, 14 cells
const MARGIN := PeopleView.HOME_MARGIN_PX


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
	assert_int(seen.size()).is_equal(PeopleView.HomeAct.size())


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
			var p := PeopleView.home_pose(uid, float(i) * 0.5, ORIGIN, WIDTH, true, false)
			kinds[p["cell_kind"]] = true
			frames[Vector2i(p["cell_kind"], p["frame"])] = true
	assert_bool(kinds.has(PeopleView.HomeKind.HOME_SHEET)).is_false()
	assert_bool(kinds.has(PeopleView.HomeKind.OLD_SHEET)).is_true()  # sit pose
	assert_bool(kinds.has(PeopleView.HomeKind.ANIM_SHEET)).is_true()  # idle / walk poses
	assert_int(frames.size()).is_greater(2)


func test_walk_frames_in_range_and_not_residential_is_plain_sit() -> void:
	for i in 2000:
		var p := PeopleView.home_pose(6, float(i) * 0.31, ORIGIN, WIDTH, true)
		if p["cell_kind"] == PeopleView.HomeKind.HOME_SHEET:
			assert_int(p["frame"]).is_between(0, 11)
		elif p["cell_kind"] == PeopleView.HomeKind.ANIM_SHEET:
			assert_int(p["frame"]).is_between(0, 9)
	var q := PeopleView.home_pose(6, 5.0, ORIGIN, WIDTH, false)
	assert_int(q["cell_kind"]).is_equal(PeopleView.HomeKind.OLD_SHEET)
	assert_int(q["frame"]).is_equal(PeopleView.F_SIT)


func test_residential_ids() -> void:
	for id in ["apartment", "condo", "hotel_single", "hotel_double", "hotel_penthouse", "penthouse_critic"]:
		assert_bool(PeopleView.is_home_room(id)).is_true()
	for id in ["cinema", "office", "snack_bar"]:
		assert_bool(PeopleView.is_home_room(id)).is_false()
