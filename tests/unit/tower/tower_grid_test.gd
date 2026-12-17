extends GdUnitTestSuite
## TowerGrid conversions, floor boundaries and labels. Story type: Logic (BLOCKING).


func test_cell_to_world_ground_origin() -> void:
	assert_vector(TowerGrid.cell_to_world(Vector2i(0, 0))).is_equal(Vector2(0, -TowerGrid.FLOOR_H))


func test_cell_to_world_scales_column_and_floor() -> void:
	var p: Vector2 = TowerGrid.cell_to_world(Vector2i(3, 2))
	assert_vector(p).is_equal(Vector2(3 * TowerGrid.CELL_W, -3 * TowerGrid.FLOOR_H))


func test_cell_to_world_basement_is_below_ground_line() -> void:
	assert_float(TowerGrid.cell_to_world(Vector2i(0, -1)).y).is_equal(0.0)


func test_world_to_cell_round_trips_cell_corners() -> void:
	for cell: Vector2i in [Vector2i(0, 0), Vector2i(119, 100), Vector2i(7, 5), Vector2i(4, -3)]:
		assert_vector(TowerGrid.world_to_cell(TowerGrid.cell_to_world(cell))).is_equal(cell)


func test_world_to_cell_ground_floor_boundaries() -> void:
	# Ground floor occupies y in [-FLOOR_H, 0): top edge inclusive, y == 0 is already basement.
	assert_int(TowerGrid.world_to_cell(Vector2(0, -TowerGrid.FLOOR_H)).y).is_equal(0)
	assert_int(TowerGrid.world_to_cell(Vector2(0, -1)).y).is_equal(0)
	assert_int(TowerGrid.world_to_cell(Vector2(0, 0)).y).is_equal(-1)


func test_world_to_cell_floor_one_boundaries() -> void:
	assert_int(TowerGrid.world_to_cell(Vector2(0, -TowerGrid.FLOOR_H - 1)).y).is_equal(1)
	assert_int(TowerGrid.world_to_cell(Vector2(0, -2 * TowerGrid.FLOOR_H)).y).is_equal(1)
	assert_int(TowerGrid.world_to_cell(Vector2(0, -2 * TowerGrid.FLOOR_H - 1)).y).is_equal(2)


func test_world_to_cell_column_boundaries() -> void:
	assert_int(TowerGrid.world_to_cell(Vector2(TowerGrid.CELL_W - 1, -1)).x).is_equal(0)
	assert_int(TowerGrid.world_to_cell(Vector2(TowerGrid.CELL_W, -1)).x).is_equal(1)
	assert_int(TowerGrid.world_to_cell(Vector2(-1, -1)).x).is_equal(-1)


func test_floor_label_ground_above_and_basement() -> void:
	assert_str(TowerGrid.floor_label(0)).is_equal("G")
	assert_str(TowerGrid.floor_label(1)).is_equal("1")
	assert_str(TowerGrid.floor_label(TowerGrid.MAX_FLOOR)).is_equal("100")
	assert_str(TowerGrid.floor_label(-1)).is_equal("B1")
	assert_str(TowerGrid.floor_label(TowerGrid.MIN_FLOOR)).is_equal("B10")


func test_in_lot_accepts_corners() -> void:
	assert_bool(TowerGrid.in_lot(Vector2i(0, TowerGrid.MIN_FLOOR))).is_true()
	assert_bool(TowerGrid.in_lot(Vector2i(TowerGrid.LOT_CELLS - 1, TowerGrid.MAX_FLOOR))).is_true()


func test_in_lot_rejects_outside_each_edge() -> void:
	assert_bool(TowerGrid.in_lot(Vector2i(-1, 0))).is_false()
	assert_bool(TowerGrid.in_lot(Vector2i(TowerGrid.LOT_CELLS, 0))).is_false()
	assert_bool(TowerGrid.in_lot(Vector2i(0, TowerGrid.MIN_FLOOR - 1))).is_false()
	assert_bool(TowerGrid.in_lot(Vector2i(0, TowerGrid.MAX_FLOOR + 1))).is_false()
