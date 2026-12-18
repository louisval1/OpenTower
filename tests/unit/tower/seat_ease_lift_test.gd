extends GdUnitTestSuite
## B4 (playtest4): a visitor easing toward its chair is drawn walking on the floor, never lifted to chair height
## (seen as sitting in mid-air between chairs). Overflow people stand at x offsets, never on a non-anchor sitting.
## Story type: Logic (BLOCKING). Presentation-only; no sim state touched.

const VARIANTS_PATH := "res://assets/data/room_variants.json"


func test_easing_figure_has_no_seat_lift() -> void:
	assert_float(PeopleView.eased_seat_lift(14.0, true)).is_equal(0.0)


func test_seated_figure_keeps_seat_lift() -> void:
	assert_float(PeopleView.eased_seat_lift(14.0, false)).is_equal(14.0)


func test_bistro_overflow_stands_and_seated_sit_only_on_anchors() -> void:
	var rv: RoomVariants = RoomVariants.load_from_file(VARIANTS_PATH)
	for v: int in rv.count("bistro"):
		var anchors: PackedFloat32Array = rv.seat_anchors("bistro", v)
		for rank: int in 12:
			var plan: Dictionary = RoomVariants.seat_plan(rank, 3, 30, 20, anchors)
			var x_px: float = (float(plan["x"]) - 30.0) * float(TowerGrid.CELL_W)
			if bool(plan["standing"]):
				assert_bool(rank >= anchors.size()).is_true()
				assert_int(int(plan["index"])).is_equal(-1)
			else:
				assert_bool(rank < anchors.size()).is_true()
				assert_float(x_px).is_equal_approx(anchors[int(plan["index"])], 0.01)
