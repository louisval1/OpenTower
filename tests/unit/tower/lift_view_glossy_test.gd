extends GdUnitTestSuite
## LiftView glossy art selection: cab variant by load, door frame by progress, strip index.


func test_cab_variant_empty_is_zero() -> void:
	assert_int(LiftView.cab_variant(0, 6)).is_equal(0)


func test_cab_variant_thirds_of_capacity() -> void:
	assert_int(LiftView.cab_variant(1, 6)).is_equal(1)
	assert_int(LiftView.cab_variant(2, 6)).is_equal(1)
	assert_int(LiftView.cab_variant(3, 6)).is_equal(2)
	assert_int(LiftView.cab_variant(4, 6)).is_equal(2)
	assert_int(LiftView.cab_variant(5, 6)).is_equal(3)
	assert_int(LiftView.cab_variant(6, 6)).is_equal(3)


func test_cab_variant_scales_with_capacity() -> void:
	assert_int(LiftView.cab_variant(4, 12)).is_equal(1)
	assert_int(LiftView.cab_variant(12, 12)).is_equal(3)
	assert_int(LiftView.cab_variant(1, 0)).is_equal(3)


func test_door_frame_by_progress() -> void:
	assert_int(LiftView.door_frame(0.0)).is_equal(0)
	assert_int(LiftView.door_frame(0.1)).is_equal(1)
	assert_int(LiftView.door_frame(0.25)).is_equal(1)
	assert_int(LiftView.door_frame(0.5)).is_equal(2)
	assert_int(LiftView.door_frame(0.75)).is_equal(3)
	assert_int(LiftView.door_frame(1.0)).is_equal(4)
	assert_int(LiftView.door_frame(2.0)).is_equal(4)


func test_strip_index_by_load() -> void:
	assert_int(LiftView.strip_index(0, 8)).is_equal(0)
	assert_int(LiftView.strip_index(1, 8)).is_equal(1)
	assert_int(LiftView.strip_index(8, 8)).is_equal(4)


func test_cab_origin_docks_at_anchor() -> void:
	var o := LiftView.cab_origin(10, 0.0)
	assert_float(o.x).is_equal(10.0 * TowerGrid.CELL_W + 16.0)
	assert_float(o.y).is_equal(-float(TowerGrid.FLOOR_H) + 64.0)
