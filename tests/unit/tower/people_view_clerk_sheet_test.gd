extends GdUnitTestSuite
## Clerk sheets by shop type, clerk frame ranges, serve plays once.
## Story type: Logic (BLOCKING).


func test_sheet_choice_per_shop_type() -> void:
	for d in ["bistro", "clinic", "event_hall"]:
		assert_int(PeopleView.clerk_sheet_for(d)).is_equal(1)
	assert_int(PeopleView.clerk_sheet_for("snack_bar")).is_equal(2)
	assert_int(PeopleView.clerk_sheet_for("boutique")).is_equal(3)
	assert_int(PeopleView.clerk_sheet_for("cinema")).is_equal(3)


func test_clerk_sheet_paths_exist_as_anim_sheets() -> void:
	for n in [1, 2, 3]:
		var p := PeopleView.anim_path_for(PeopleView.sheet_path_for_index(PeopleView.clerk_sheet_index(n)))
		assert_str(p).contains("char_staff_clerk%d_anim_sheet_96x128.png" % n)
		assert_bool(ResourceLoader.exists(p)).is_true()
		assert_int((load(p) as Texture2D).get_width()).is_equal(1920)


func test_walk_and_idle_ranges() -> void:
	assert_int(PeopleView.clerk_cell(true, 5, 0.0, -1.0)).is_equal(5)
	var seen := {}
	for i in 20:
		seen[PeopleView.clerk_cell(false, 0, float(i) * 0.6, -1.0)] = true
	assert_array(seen.keys()).contains_exactly_in_any_order([8, 9])
	assert_int(PeopleView.clerk_cell(false, 0, 0.59, -1.0)).is_equal(8)
	assert_int(PeopleView.clerk_cell(false, 0, 0.61, -1.0)).is_equal(9)


func test_serve_plays_once_then_idle() -> void:
	var cells: Array[int] = []
	for k in 4:
		cells.append(PeopleView.clerk_cell(false, 0, 100.0, 0.3 * float(k) + 0.05))
	assert_array(cells).is_equal([16, 17, 18, 19])
	assert_int(PeopleView.clerk_cell(false, 0, 100.0, 1.25)).is_between(8, 9)
	assert_int(PeopleView.clerk_cell(false, 0, 100.0, 50.0)).is_between(8, 9)
