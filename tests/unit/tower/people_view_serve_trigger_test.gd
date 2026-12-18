extends GdUnitTestSuite
## Clerk serve trigger: new_arrivals marks a first visitor into an empty room, ignores continuing visitors.

func test_first_arrival_into_empty_room_triggers() -> void:
	assert_array(PeopleView.new_arrivals({}, {7: true}, true)).contains_exactly([7])


func test_continuing_visitor_does_not_trigger() -> void:
	assert_array(PeopleView.new_arrivals({7: true}, {7: true}, true)).is_empty()


func test_second_visitor_joining_triggers_only_for_new() -> void:
	assert_array(PeopleView.new_arrivals({7: true}, {7: true, 9: true}, true)).contains_exactly([9])


func test_unprimed_first_frame_never_triggers() -> void:
	assert_array(PeopleView.new_arrivals({}, {7: true}, false)).is_empty()


func test_bistro_variants_have_chairs_and_no_browse_spots() -> void:
	var rv := RoomVariants.load_from_file("res://assets/data/room_variants.json")
	var checked := 0
	for i in range(8):
		if rv.seat_anchors("bistro", i).is_empty():
			continue
		checked += 1
		# Bistro visitors sit: no browse spots may be listed for a variant with chairs.
		assert_bool(rv.browse_spots("bistro", i).is_empty()).is_true()
	assert_int(checked).is_greater(0)
	assert_bool(rv.seat_anchors("bistro", 6).is_empty()).is_false()
