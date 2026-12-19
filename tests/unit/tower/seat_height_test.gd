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


## Public-room seating (transit_hub l4p3, sky_garden l5p3): only the third variant has measured seats;
## variants 0 and 1 list none so visitors there keep standing (people_view falls through to stand spots / none).
func test_public_room_seats_only_on_third_variant() -> void:
	var rv := _rv()
	var expect := {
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


## Cinema auditorium (playtest7): every variant seats the upstairs chairs (p3 also the 8 lobby chairs), and each
## upstairs kind lifts the hips far above the floor row; the lobby chairs get their own tuned lift.
func test_cinema_upstairs_chairs_are_seated_and_lifted() -> void:
	var rv := _rv()
	var expect_n := [13, 10, 20]  # p1 front-row chairs, p2 two balconies, p3 12 upstairs + 8 lobby
	for v in 3:
		var a := rv.seat_anchors("cinema", v)
		assert_int(a.size()).is_equal(expect_n[v])
		assert_int(rv.seat_kinds("cinema", v).size()).is_equal(a.size())
		assert_int(rv.seat_facings("cinema", v).size()).is_equal(a.size())
		for i in a.size():
			assert_float(a[i]).is_between(0.0, 1920.0)
			if i > 0:
				assert_float(a[i]).is_greater_equal(a[i - 1])
	var upstairs := 0
	var lobby := 0
	for i in 20:
		var k := rv.seat_kinds("cinema", 2)[i]
		if k == "cinema_lobby":
			lobby += 1
			assert_float(rv.seat_lift("cinema", 2, i)).is_between(30.0, 70.0)
		else:
			upstairs += 1
			assert_float(rv.seat_lift("cinema", 2, i)).is_greater(150.0)
	assert_int(upstairs).is_equal(12)
	assert_int(lobby).is_equal(8)
	# A cinema audience (25 visit seats) takes distinct anchors first, then overflows to standing.
	var n := rv.seat_anchors("cinema", 2).size()
	var seen := {}
	for rank in n:
		var plan := RoomVariants.seat_plan(rank, 7, 0, 30, rv.seat_anchors("cinema", 2))
		assert_bool(bool(plan["standing"])).is_false()
		seen[int(plan["index"])] = true
	assert_int(seen.size()).is_equal(n)


func test_transit_and_sky_garden_stand_spots_on_third_variant_only() -> void:
	var rv := _rv()
	assert_int(rv.stand_spots("transit_hub", 2).size()).is_equal(6)
	assert_int(rv.stand_spots("sky_garden", 2).size()).is_equal(5)
	for id in ["transit_hub", "sky_garden"]:
		assert_bool(rv.stand_spots(id, 0).is_empty()).is_true()
		assert_bool(rv.stand_spots(id, 1).is_empty()).is_true()
		for x in rv.stand_spots(id, 2):
			assert_float(x).is_between(0.0, 1920.0)
