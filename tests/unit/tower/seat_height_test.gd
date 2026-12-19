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
	assert_float(rv.seat_lift_for_kind("stool")).is_greater(0.0)  # tall kinds still lift the figure
	assert_float(rv.seat_lift_for_kind("bench")).is_greater(0.0)
	assert_str(rv.seat_kinds("condo", 3)[0]).is_equal("chair")  # the telescope condo has a couch, no bench any more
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


## Public-room seating (cinema l3p3, transit_hub l4p3, sky_garden l5p3): only the third variant has measured seats;
## variants 0 and 1 list none so visitors there keep standing (people_view falls through to stand spots / none).
func test_public_room_seats_only_on_third_variant() -> void:
	var rv := _rv()
	var expect := {
		"cinema": {"n": 8, "kind": "chair", "face": [1, 1, 1, 1, 1, 1, 1, 1], "first": 986.0, "last": 1606.0},
		"transit_hub": {"n": 6, "kind": "bench", "face": [1, 1, 1, -1, -1, -1], "first": 248.0, "last": 1712.0},
		"sky_garden": {"n": 5, "kind": "bench", "face": [1, 1, -1, -1, -1], "first": 204.0, "last": 1562.0},
	}
	for id: String in expect:
		var e: Dictionary = expect[id]
		for v in [0, 1]:
			assert_bool(rv.seat_anchors(id, v).is_empty()).override_failure_message("%s v%d should have no seats" % [id, v]).is_true()
			assert_bool(rv.seat_kinds(id, v).is_empty()).is_true()
			assert_bool(rv.seat_facings(id, v).is_empty()).is_true()
		var a := rv.seat_anchors(id, 2)
		assert_int(a.size()).is_equal(int(e["n"]))
		assert_float(a[0]).is_equal(float(e["first"]))
		assert_float(a[a.size() - 1]).is_equal(float(e["last"]))
		assert_int(rv.seat_kinds(id, 2).size()).is_equal(a.size())
		assert_str(rv.seat_kinds(id, 2)[0]).is_equal(str(e["kind"]))
		var f := rv.seat_facings(id, 2)
		assert_int(f.size()).is_equal(a.size())
		for i in f.size():
			assert_int(f[i]).is_equal(int((e["face"] as Array)[i]))
	# Empty-seat variants still plan as standing: no anchors, so no seat index is chosen.
	assert_bool(rv.seat_anchors("cinema", 0).is_empty()).is_true()


func test_transit_and_sky_garden_stand_spots_on_third_variant_only() -> void:
	var rv := _rv()
	assert_int(rv.stand_spots("transit_hub", 2).size()).is_equal(6)
	assert_int(rv.stand_spots("sky_garden", 2).size()).is_equal(5)
	for id in ["transit_hub", "sky_garden"]:
		assert_bool(rv.stand_spots(id, 0).is_empty()).is_true()
		assert_bool(rv.stand_spots(id, 1).is_empty()).is_true()
		for x in rv.stand_spots(id, 2):
			assert_float(x).is_between(0.0, 1920.0)
