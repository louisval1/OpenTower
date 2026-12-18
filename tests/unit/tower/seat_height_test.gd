extends GdUnitTestSuite
## Seated figures are drawn with hips on the furniture's seat (playtest3 native QA: residents sat in mid-air at the
## condo island stool and bench). Every seat anchor needs a furniture kind, every kind a lift, and tall furniture
## must lift the figure. Story type: Logic (BLOCKING).

const VARIANTS_PATH := "res://assets/data/room_variants.json"


func _rv() -> RoomVariants:
	return RoomVariants.load_from_file(VARIANTS_PATH)


func test_every_anchor_has_a_known_kind_and_lift() -> void:
	var rv := _rv()
	var d: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(VARIANTS_PATH)) as Dictionary)["seat_anchors"]
	var checked := 0
	for id: String in d:
		for v in rv.count(id):
			var anchors := rv.seat_anchors(id, v)
			var kinds := rv.seat_kinds(id, v)
			assert_int(kinds.size()).override_failure_message("%s variant %d: kinds vs anchors" % [id, v]).is_equal(anchors.size())
			if kinds.size() != anchors.size():
				continue  # reported above; indexing would abort the whole test
			for i in anchors.size():
				checked += 1
				assert_str(kinds[i]).override_failure_message("%s v%d anchor %d lacks a kind" % [id, v, i]).is_not_empty()
				assert_float(rv.seat_lift_for_kind(kinds[i])).override_failure_message("%s v%d anchor %d: unknown kind '%s'" % [id, v, i, kinds[i]]).is_greater_equal(0.0)
				assert_float(rv.seat_lift(id, v, i)).is_equal(rv.seat_lift_for_kind(kinds[i]))
	assert_int(checked).is_greater(0)


func test_tall_furniture_lifts_the_figure() -> void:
	var rv := _rv()
	for i in 2:
		assert_str(rv.seat_kinds("condo", 1)[i]).is_equal("stool")  # kitchen island stools
		assert_float(rv.seat_lift("condo", 1, i)).is_greater(0.0)
	assert_str(rv.seat_kinds("condo", 3)[0]).is_equal("bench")
	assert_float(rv.seat_lift("condo", 3, 0)).is_greater(0.0)
	assert_float(rv.seat_lift("condo", 0, 0)).is_equal(0.0)  # sofa: the sit sprite already fits
	assert_float(rv.seat_lift("condo", 1, 5)).is_equal(0.0)  # out of range: no lift


func test_home_life_reports_seat_index() -> void:
	var out := PackedFloat64Array()
	var anchors := PackedFloat32Array([402.0, 449.0])
	var found := false
	for m in range(0, 24 * 60, 7):
		PeopleView.home_life(11, float(m), 0.0, 512.0, true, true, out, 10.0, anchors)
		if int(out[1]) == PeopleView.HomeKind.OLD_SHEET and int(out[2]) == PeopleView.F_SIT:
			found = true
			assert_int(int(out[4])).is_between(0, 1)
		else:
			assert_int(int(out[4])).is_equal(-1)
	assert_bool(found).is_true()
