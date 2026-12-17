extends GdUnitTestSuite
## PeopleView placement maths (walking band, lanes) and tint colours.


func test_foot_position_x_follows_cell() -> void:
	var p := PeopleView.foot_position(10.5, 2.0, 0, 0.30, 3)
	assert_float(p.x).is_equal(10.5 * TowerGrid.CELL_W)


func test_foot_position_inside_band_above_slab() -> void:
	var slab_top := -2.0 * TowerGrid.FLOOR_H - TowerGrid.SLAB_H
	var band_h := 0.30 * TowerGrid.FLOOR_H
	for lane in 3:
		var p := PeopleView.foot_position(0.0, 2.0, lane, 0.30, 3)
		assert_float(p.y).is_less(slab_top)
		assert_float(p.y).is_greater(slab_top - band_h)


func test_lane_zero_is_nearest_viewer() -> void:
	var near := PeopleView.foot_position(0.0, 1.0, 0, 0.30, 3)
	var far := PeopleView.foot_position(0.0, 1.0, 2, 0.30, 3)
	assert_float(near.y).is_greater(far.y)


func test_fractional_floor_pos_climbs_upwards() -> void:
	var a := PeopleView.foot_position(0.0, 1.0, 0, 0.30, 3)
	var b := PeopleView.foot_position(0.0, 1.5, 0, 0.30, 3)
	assert_float(b.y).is_less(a.y)


func test_tint_colors_distinct() -> void:
	assert_bool(PeopleView.tint_color(StressModel.Tint.CALM) != PeopleView.tint_color(StressModel.Tint.ANGRY)).is_true()
	assert_bool(PeopleView.tint_color(StressModel.Tint.UNEASY) != PeopleView.tint_color(StressModel.Tint.ANGRY)).is_true()


func test_sheet_index_is_deterministic_and_in_range() -> void:
	for uid in 240:
		var i := PeopleView.sheet_index(uid)
		assert_int(i).is_between(0, PeopleView.SHEET_COUNT - 1)
		assert_int(PeopleView.sheet_index(uid)).is_equal(i)


func test_sheet_index_covers_all_24_sheets_over_240_uids() -> void:
	var seen := {}
	for uid in 240:
		seen[PeopleView.sheet_index(uid)] = true
	assert_int(PeopleView.SHEET_COUNT).is_equal(24)
	assert_int(seen.size()).is_equal(24)


func test_sheet_index_consecutive_uids_differ() -> void:
	for uid in 240:
		assert_bool(PeopleView.sheet_index(uid) != PeopleView.sheet_index(uid + 1)).is_true()


func test_sheet_path_matches_asset_naming() -> void:
	assert_str(PeopleView.sheet_path(0)).is_equal("res://assets/sprites/glossy/people/char_body1_cw1_sheet_96x128.png")
	assert_str(PeopleView.sheet_path_for_index(5)).is_equal("res://assets/sprites/glossy/people/char_body2_cw3_sheet_96x128.png")
	assert_str(PeopleView.sheet_path_for_index(12)).is_equal("res://assets/sprites/glossy/people/char_var01_sheet_96x128.png")
	assert_str(PeopleView.sheet_path_for_index(23)).is_equal("res://assets/sprites/glossy/people/char_var12_sheet_96x128.png")


func test_all_24_sheet_paths_exist() -> void:
	for i in PeopleView.SHEET_COUNT:
		assert_bool(ResourceLoader.exists(PeopleView.sheet_path_for_index(i))).is_true()


func test_stress_level_maps_tints() -> void:
	assert_int(PeopleView.stress_level(StressModel.Tint.CALM)).is_equal(0)
	assert_int(PeopleView.stress_level(StressModel.Tint.UNEASY)).is_equal(3)
	assert_int(PeopleView.stress_level(StressModel.Tint.ANGRY)).is_equal(4)


func test_frame_index_sits_while_using() -> void:
	assert_int(PeopleView.frame_index(Person.State.USING, 0, 0.0)).is_equal(PeopleView.F_SIT)
	assert_int(PeopleView.frame_index(Person.State.USING, 3, 0.0)).is_equal(PeopleView.F_SIT_SLUMP)


func test_frame_index_stands_when_queuing_and_slumps_when_stressed() -> void:
	assert_int(PeopleView.frame_index(Person.State.QUEUING, 0, 0.0)).is_equal(PeopleView.F_STAND)
	assert_int(PeopleView.frame_index(Person.State.QUEUING, 4, 0.0)).is_equal(PeopleView.F_STAND_SLUMP)


func test_walk_frames_cycle_with_distance() -> void:
	var quarter := PeopleView.WALK_CYCLE_PX / 4.0
	for k in 4:
		var f := PeopleView.frame_index(Person.State.WALKING, 0, quarter * (float(k) + 0.5))
		assert_int(f).is_equal(PeopleView.F_WALK_FIRST + k)
	assert_int(PeopleView.walk_phase(PeopleView.WALK_CYCLE_PX + 1.0)).is_equal(0)
	assert_int(PeopleView.walk_phase(-1.0)).is_equal(3)
