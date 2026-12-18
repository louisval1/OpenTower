extends GdUnitTestSuite
## AR-029 couch seated poses: sheet suffix lookup, activity/cell mapping, per-room-type floor offset data, fallback.

const VARIANTS_PATH := "res://assets/data/room_variants.json"
const ORIGIN := 640.0
const WIDTH := 896.0
var ANCHORS := PackedFloat32Array([405.0])


func test_couch_suffix_lookup() -> void:
	assert_str(PeopleView.couch_path_for("res://assets/sprites/glossy/people/char_body1_cw1_sheet_96x128.png")) \
		.is_equal("res://assets/sprites/glossy/people/char_body1_cw1_couch_sheet_96x128.png")
	assert_bool(ResourceLoader.exists("res://assets/sprites/glossy/people/char_body1_cw1_couch_sheet_96x128.png")).is_true()


func test_activity_mapping() -> void:
	assert_int(PeopleView.couch_act_for(PeopleView.HomeAct.TV)).is_equal(PeopleView.HomeAct.COUCH_TV)
	assert_int(PeopleView.couch_act_for(PeopleView.HomeAct.REST_SIT)).is_equal(PeopleView.HomeAct.COUCH_LEAN_DRINK)
	assert_int(PeopleView.couch_act_for(PeopleView.HomeAct.READ)).is_equal(PeopleView.HomeAct.COUCH_READ)
	assert_int(PeopleView.couch_act_for(PeopleView.HomeAct.PHONE)).is_equal(PeopleView.HomeAct.COUCH_PHONE)
	assert_int(PeopleView.couch_act_for(PeopleView.HomeAct.COOK)).is_equal(-1)


func test_cells_stay_inside_their_activity_block() -> void:
	for act in [PeopleView.HomeAct.COUCH_TV, PeopleView.HomeAct.COUCH_LEAN_DRINK, PeopleView.HomeAct.COUCH_READ, PeopleView.HomeAct.COUCH_PHONE]:
		var lo: int = (act - PeopleView.HomeAct.COUCH_TV) * PeopleView.COUCH_CELL_STEP
		for i in 200:
			assert_int(PeopleView.couch_cell(act, float(i) * 0.4, 5)).is_between(lo, lo + 2)


func test_floor_offset_is_data_driven_per_room_type() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	assert_float(rv.couch_lift("apartment")).is_equal(31.0)  # 224 - 193
	assert_float(rv.couch_lift("condo")).is_equal(27.0)  # 224 - 197
	assert_bool(rv.has_couch_pose("hotel_single")).is_false()
	assert_float(rv.couch_lift("hotel_single")).is_equal(0.0)


func test_couch_pose_only_with_sheet_and_at_the_seat() -> void:
	var out := PackedFloat64Array()
	var facings := PackedInt32Array([-1])
	var saw_couch := false
	for i in 4000:
		var t := float(i) * 0.7
		PeopleView.home_life(11, t, ORIGIN, WIDTH, true, true, out, PeopleView.HOME_WALK_PX_PER_MIN, ANCHORS, facings,
				true, true, PackedFloat32Array([676.0, 840.0, 676.0]), PackedFloat32Array(), false, -1.0, true)
		if int(out[1]) == PeopleView.HomeKind.COUCH_SHEET:
			saw_couch = true
			assert_float(out[0]).is_equal_approx(ORIGIN + 405.0, 1.0)
			assert_float(out[3]).is_equal(1.0)  # mirrored for a left-facing couch
			assert_int(int(out[2])).is_between(0, 11)
		# fallback: no couch sheet -> never the couch kind, same schedule otherwise
		var out2 := PackedFloat64Array()
		PeopleView.home_life(11, t, ORIGIN, WIDTH, true, true, out2, PeopleView.HOME_WALK_PX_PER_MIN, ANCHORS, facings,
				true, true, PackedFloat32Array([676.0, 840.0, 676.0]), PackedFloat32Array(), false, -1.0, false)
		assert_int(int(out2[1])).is_not_equal(PeopleView.HomeKind.COUCH_SHEET)
	assert_bool(saw_couch).is_true()
