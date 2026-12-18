extends GdUnitTestSuite
## Clerks stand on the variant's staff anchors with its facing; browsing visitors use browse spots.
## Story type: Logic (BLOCKING).

const VARIANTS_PATH := "res://assets/data/room_variants.json"


func test_clerk_on_staff_anchor() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	var a := rv.staff_anchors("bistro", 3)
	var plan := PeopleView.clerk_plan(1, 10, 20, a, rv.staff_facings("bistro", 3))
	assert_float(plan["x"]).is_equal_approx(10.0 + a[1] / float(TowerGrid.CELL_W), 0.001)
	assert_bool(plan["anchored"]).is_true()


func test_clerk_facing_follows_variant() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	assert_bool(PeopleView.clerk_plan(0, 0, 20, rv.staff_anchors("boutique", 4), rv.staff_facings("boutique", 4))["faces_left"]).is_true()
	assert_bool(PeopleView.clerk_plan(0, 0, 20, rv.staff_anchors("boutique", 3), rv.staff_facings("boutique", 3))["faces_left"]).is_false()


func test_clerk_fallback_without_anchors() -> void:
	var plan := PeopleView.clerk_plan(0, 10, 20, PackedFloat32Array(), PackedInt32Array())
	assert_float(plan["x"]).is_equal_approx(10.0 + PeopleView.CLERK_OFFSET_CELLS, 0.001)
	assert_bool(plan["anchored"]).is_false()


func test_more_clerks_than_anchors_falls_back() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	var a := rv.staff_anchors("bistro", 3)  # two anchors
	var plan := PeopleView.clerk_plan(2, 10, 20, a, rv.staff_facings("bistro", 3))
	assert_bool(plan["anchored"]).is_false()
	assert_float(plan["x"]).is_equal_approx(10.0 + PeopleView.CLERK_OFFSET_CELLS + 2.0 * PeopleView.CLERK_SPACING_CELLS, 0.001)
	assert_bool(PeopleView.clerk_plan(1, 10, 20, a, rv.staff_facings("bistro", 3))["anchored"]).is_true()


func test_browse_spot_and_wrap() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	var s := rv.browse_spots("boutique", 4)  # 4 spots
	var p0 := PeopleView.browse_plan(0, 5, 20, s)
	assert_float(p0["x"]).is_equal_approx(5.0 + s[0] / float(TowerGrid.CELL_W), 0.001)
	assert_float(PeopleView.browse_plan(4, 5, 20, s)["x"]).is_equal_approx(p0["x"], 0.001)
