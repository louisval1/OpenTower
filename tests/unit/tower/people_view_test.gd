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
