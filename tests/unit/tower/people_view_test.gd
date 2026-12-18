extends GdUnitTestSuite
## PeopleView placement maths (walking band, lanes) and tint colours.


func test_foot_position_x_follows_cell() -> void:
	var p := PeopleView.foot_position(10.5, 2.0, 0, 0.08, 3)
	assert_float(p.x).is_equal(10.5 * TowerGrid.CELL_W)


func test_foot_position_inside_band_above_slab() -> void:
	var slab_top := -2.0 * TowerGrid.FLOOR_H - TowerGrid.SLAB_H
	var band_h := 0.08 * TowerGrid.FLOOR_H
	for lane in 3:
		var p := PeopleView.foot_position(0.0, 2.0, lane, 0.08, 3)
		assert_float(p.y).is_less_equal(slab_top)
		assert_float(p.y).is_greater(slab_top - band_h)


func test_lane_zero_is_nearest_viewer() -> void:
	var near := PeopleView.foot_position(0.0, 1.0, 0, 0.08, 3)
	var far := PeopleView.foot_position(0.0, 1.0, 2, 0.08, 3)
	assert_float(near.y).is_greater(far.y)


func test_fractional_floor_pos_climbs_upwards() -> void:
	var a := PeopleView.foot_position(0.0, 1.0, 0, 0.08, 3)
	var b := PeopleView.foot_position(0.0, 1.5, 0, 0.08, 3)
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


func _sheet_image(tops: Array) -> Image:
	var img := Image.create(int(PeopleView.CELL_SIZE.x) * 8, int(PeopleView.CELL_SIZE.y), false, Image.FORMAT_RGBA8)
	for cell in 8:
		var t: int = tops[cell]
		if t < 0:
			continue
		img.set_pixel(cell * 96 + 40, t, Color(1, 1, 1, 1.0))
		img.set_pixel(cell * 96 + 41, t - 1 if t > 0 else t, Color(1, 1, 1, 0.1))  # faint pixel must be ignored
	return img


func test_head_top_rows_finds_first_opaque_row_per_cell() -> void:
	var rows := PeopleView.head_top_rows(_sheet_image([12, 33, 14, 17, 13, 11, 18, 39]))
	assert_int(rows.size()).is_equal(8)
	assert_int(rows[1]).is_equal(33)
	assert_int(rows[7]).is_equal(39)


func test_head_top_rows_measures_each_sheet_differently() -> void:
	var rows := PeopleView.head_top_rows(_sheet_image([5, 26, 7, 10, 6, 4, 11, 44]))
	assert_int(rows[1]).is_equal(26)
	assert_int(rows[7]).is_equal(44)


func test_head_top_rows_empty_cell_falls_back_to_constant() -> void:
	var rows := PeopleView.head_top_rows(_sheet_image([-1, 33, 14, 17, 13, 11, 18, 39]))
	assert_int(rows[0]).is_equal(PeopleView.HEAD_TOP[0])


func test_head_top_rows_match_real_sheets_within_cell() -> void:
	for i in PeopleView.SHEET_COUNT:
		var tex := load(PeopleView.sheet_path_for_index(i)) as Texture2D
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		var rows := PeopleView.head_top_rows(img)
		for f in 8:
			assert_int(rows[f]).is_between(0, 60)
		# Seated heads sit lower than standing ones.
		assert_int(rows[PeopleView.F_SIT]).is_greater(rows[PeopleView.F_STAND])
		assert_int(rows[PeopleView.F_SIT_SLUMP]).is_greater(rows[PeopleView.F_STAND_SLUMP])


func test_bottom_padding_counts_transparent_rows_under_ink() -> void:
	var img := Image.create(8, 10, false, Image.FORMAT_RGBA8)
	img.set_pixel(3, 6, Color(1, 1, 1, 1))
	assert_int(PeopleView.bottom_padding(img)).is_equal(3)
	assert_int(PeopleView.bottom_padding(Image.create(4, 4, false, Image.FORMAT_RGBA8))).is_equal(0)


func test_role_sheet_index_by_role() -> void:
	assert_int(PeopleView.sheet_index_for("staff", 4)).is_equal(24)
	assert_int(PeopleView.sheet_index_for("staff", 5)).is_equal(25)
	assert_int(PeopleView.sheet_index_for("guard", 4)).is_equal(26)
	assert_int(PeopleView.sheet_index_for("guest", 7)).is_equal(29)


func test_other_roles_keep_pool_sheet() -> void:
	for role in ["office_worker", "resident", ""]:
		for uid in 30:
			assert_int(PeopleView.sheet_index_for(role, uid)).is_equal(PeopleView.sheet_index(uid))


func test_role_sheet_index_is_deterministic() -> void:
	for uid in 20:
		assert_int(PeopleView.sheet_index_for("guest", uid)).is_equal(PeopleView.sheet_index_for("guest", uid))


func test_role_sheet_paths_and_files_exist() -> void:
	assert_str(PeopleView.sheet_path_for_index(24)).ends_with("char_staff_cleaner1_sheet_96x128.png")
	assert_str(PeopleView.sheet_path_for_index(27)).ends_with("char_staff_guard2_sheet_96x128.png")
	assert_str(PeopleView.sheet_path_for_index(28)).ends_with("char_guest_luggage1_sheet_96x128.png")
	for i in range(PeopleView.ROLE_SHEET_FIRST, PeopleView.CLERK_SHEET_FIRST):
		assert_bool(ResourceLoader.exists(PeopleView.sheet_path_for_index(i))).is_true()


func test_clerk_sheets_are_anim_only_and_files_exist() -> void:
	# Clerk sheets (40..42) ship only the anim sheet; no base sheet exists for them.
	for i in range(PeopleView.CLERK_SHEET_FIRST, PeopleView.ROLE_SHEET_TOTAL):
		var anim := PeopleView.anim_path_for(PeopleView.sheet_path_for_index(i))
		assert_str(anim).contains("char_staff_clerk")
		assert_bool(ResourceLoader.exists(anim)).is_true()


func test_group_order_far_lane_first_then_sheet_grouped() -> void:
	var lanes := PackedInt32Array([0, 2, 1, 2, 0, 1, 2, 0])
	var sheets := PackedInt32Array([5, 3, 5, 1, 3, 1, 3, 5])
	var order := PackedInt32Array()
	var starts := PackedInt32Array()
	PeopleView.group_order(lanes, sheets, 8, 3, PeopleView.ROLE_SHEET_TOTAL, order, starts)
	assert_int(order.size()).is_equal(8)
	var prev_lane := 99
	var prev_sheet := -1
	var seen := {}
	for k in order:
		seen[k] = true
		if lanes[k] != prev_lane:
			assert_bool(prev_lane == 99 or lanes[k] < prev_lane).is_true()  # far lane (high index) first
			prev_lane = lanes[k]
			prev_sheet = -1
		assert_bool(sheets[k] >= prev_sheet).is_true()
		prev_sheet = sheets[k]
	assert_int(seen.size()).is_equal(8)  # a permutation


func test_group_order_stable_and_reusable_buffers() -> void:
	var order := PackedInt32Array()
	var starts := PackedInt32Array()
	PeopleView.group_order(PackedInt32Array([0, 0, 0]), PackedInt32Array([2, 2, 2]), 3, 3, 30, order, starts)
	assert_array(Array(order)).is_equal([0, 1, 2])
	PeopleView.group_order(PackedInt32Array([1]), PackedInt32Array([0]), 1, 3, 30, order, starts)
	assert_array(Array(order)).is_equal([0])
	PeopleView.group_order(PackedInt32Array(), PackedInt32Array(), 0, 3, 30, order, starts)
	assert_int(order.size()).is_equal(0)


func test_use_dots_only_for_tiny_people() -> void:
	assert_bool(PeopleView.use_dots(0.25, 1000)).is_true()
	assert_bool(PeopleView.use_dots(0.5, 1000)).is_false()
	assert_bool(PeopleView.use_dots(0.05, 1000)).is_true()


func test_use_dots_needs_a_crowd() -> void:
	assert_bool(PeopleView.use_dots(0.25, 50)).is_false()
	assert_bool(PeopleView.use_dots(0.25, PeopleView.DOT_CROWD_MIN)).is_false()
	assert_bool(PeopleView.use_dots(0.25, PeopleView.DOT_CROWD_MIN + 1)).is_true()


func test_visitor_sheet_index_in_visitor_pool_and_deterministic() -> void:
	var seen := {}
	for uid in 40:
		var i := PeopleView.sheet_index_for("visitor", uid)
		assert_int(i).is_between(PeopleView.VISITOR_SHEET_FIRST, PeopleView.ROLE_SHEET_TOTAL - 1)
		assert_int(i).is_equal(PeopleView.sheet_index_for("visitor", uid))
		seen[i] = true
	assert_int(seen.size()).is_equal(PeopleView.VISITOR_SHEET_COUNT)


func test_visitor_sheet_paths_and_files_exist() -> void:
	assert_str(PeopleView.sheet_path_for_index(30)).ends_with("char_visitor01_sheet_96x128.png")
	assert_str(PeopleView.sheet_path_for_index(39)).ends_with("char_visitor10_sheet_96x128.png")
	for i in range(PeopleView.VISITOR_SHEET_FIRST, PeopleView.CLERK_SHEET_FIRST):
		assert_bool(ResourceLoader.exists(PeopleView.sheet_path_for_index(i))).is_true()


func test_anim_walk_frame_covers_eight_frames_by_distance() -> void:
	assert_int(PeopleView.anim_walk_frame(0.0)).is_equal(0)
	assert_int(PeopleView.anim_walk_frame(PeopleView.anim_walk_cycle_px * 0.5)).is_equal(4)
	assert_int(PeopleView.anim_walk_frame(PeopleView.anim_walk_cycle_px * 0.99)).is_equal(7)
	assert_int(PeopleView.anim_walk_frame(-1.0)).is_equal(7)


func test_anim_cell_by_state() -> void:
	var walk := PeopleView.anim_cell(Person.State.WALKING, 0, 0.0, 0.0, 2)
	assert_int(walk).is_between(0, 7)
	assert_int(PeopleView.anim_cell(Person.State.CLIMBING, 0, 12.0, 0.0, 2)).is_between(0, 7)
	assert_int(PeopleView.anim_cell(Person.State.QUEUING, 0, 0.0, 0.0, 2)).is_between(10, 11)
	assert_int(PeopleView.anim_cell(Person.State.LIFT_WAIT, 0, 0.0, 0.0, 2)).is_between(10, 11)
	assert_int(PeopleView.anim_cell(Person.State.LIFT_RIDE, 0, 0.0, 0.0, 2)).is_between(8, 9)
	assert_int(PeopleView.anim_cell(Person.State.OFFSITE, 0, 0.0, 0.0, 2)).is_between(8, 9)


func test_anim_cell_using_depends_on_activity() -> void:
	assert_int(PeopleView.anim_cell(Person.State.USING, PeopleView.ACT_WORK, 0.0, 0.0, 3)).is_between(12, 13)
	assert_int(PeopleView.anim_cell(Person.State.USING, PeopleView.ACT_EAT, 0.0, 0.0, 3)).is_between(14, 15)
	assert_int(PeopleView.anim_cell(Person.State.USING, PeopleView.ACT_UNKNOWN, 0.0, 0.0, 3)).is_equal(-1)
	assert_int(PeopleView.anim_cell(Person.State.USING, PeopleView.ACT_REST, 0.0, 0.0, 3)).is_equal(-1)


func test_anim_flip_alternates_slowly_and_is_offset_per_uid() -> void:
	assert_int(PeopleView.anim_flip(0.0, 1)).is_equal(PeopleView.anim_flip(0.39, 1))
	assert_int(PeopleView.anim_flip(0.0, 1)).is_not_equal(PeopleView.anim_flip(0.41, 1))
	var phases := {}
	for uid in range(1, 20):
		phases[PeopleView.anim_flip(0.0, uid)] = true
	assert_int(phases.size()).is_equal(2)


func test_anim_path_for_inserts_anim() -> void:
	assert_str(PeopleView.anim_path_for("res://a/char_body1_cw1_sheet_96x128.png")).is_equal("res://a/char_body1_cw1_anim_sheet_96x128.png")


func test_deskback_path_for_inserts_deskback() -> void:
	assert_str(PeopleView.deskback_path_for("res://a/char_body1_cw1_sheet_96x128.png")).is_equal("res://a/char_body1_cw1_deskback_sheet_96x128.png")


func test_deskback_cell_in_range_deterministic_mostly_typing() -> void:
	var thinking := 0
	var total := 0
	for uid in range(1, 41):
		for step in 100:
			var m := float(step) * 0.4 * float(PeopleView.DESKBACK_INTERVAL_FLIPS) + 0.1
			var c := PeopleView.deskback_cell(uid, m)
			assert_int(c).is_between(0, 3)
			assert_int(c).is_equal(PeopleView.deskback_cell(uid, m))
			total += 1
			if c >= 2:
				thinking += 1
	var frac := float(thinking) / float(total)
	assert_float(frac).is_between(0.15, 0.35)


func test_deskback_cell_alternates_frames_with_anim_flip() -> void:
	var m := 0.1
	assert_int(PeopleView.deskback_cell(7, m) & 1).is_equal(PeopleView.anim_flip(m, 7))
	assert_int(PeopleView.deskback_cell(7, m + 0.4) & 1).is_equal(PeopleView.anim_flip(m + 0.4, 7))


func test_deskback_lift_is_38() -> void:
	assert_float(PeopleView.DESKBACK_LIFT_PX).is_equal(38.0)


func test_cull_rect_keeps_off_lot_street_approach_x() -> void:
	# Camera showing the left lot edge plus the street approach strip: x = -street_approach_cells must stay inside the rect.
	var cw := float(TowerGrid.CELL_W)
	var vis := Rect2(-9.0 * cw, -2.0 * float(TowerGrid.FLOOR_H), 12.0 * cw, 2.0 * float(TowerGrid.FLOOR_H))
	var cells := PeopleView.cull_rect_cells(vis)
	assert_bool(cells.has_point(Vector2(-8.0, 0.5))).is_true()
	var right := Rect2(float(TowerGrid.LOT_CELLS - 3) * cw, vis.position.y, 12.0 * cw, vis.size.y)
	assert_bool(PeopleView.cull_rect_cells(right).has_point(Vector2(float(TowerGrid.LOT_CELLS + 8), 0.5))).is_true()


func before_test() -> void:
	PeopleView.apply_cadence(null)
