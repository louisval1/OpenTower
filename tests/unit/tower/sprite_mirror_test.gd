extends GdUnitTestSuite
## Flipped figures mirror about their foot x via a transform (a negative-width rect drew a cell to the right in 4.8).


func test_mirror_keeps_foot_x_fixed() -> void:
	var foot := 2131.0
	assert_float(PeopleView.mirror_offset_x(foot) - foot).is_equal(foot)


func test_mirror_sends_left_edge_to_right_edge() -> void:
	var foot := 100.0
	var left := foot - 48.0
	assert_float(PeopleView.mirror_offset_x(foot) - left).is_equal(foot + 48.0)
