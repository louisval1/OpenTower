extends GdUnitTestSuite
## LinesStroke.snap_to_port: 48 px touch hit radius for port sockets and open line ends. Story type: Logic.


func _center(c: Vector2i) -> Vector2:
	return TowerGrid.cell_to_world(c) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5


func test_snaps_within_radius() -> void:
	var cands: Array[Vector2i] = [Vector2i(3, 0), Vector2i(6, 0)]
	var got: Vector2i = LinesStroke.snap_to_port(cands, _center(Vector2i(3, 0)) + Vector2(40, 0), 48.0, 1.0)
	assert_that(got).is_equal(Vector2i(3, 0))


func test_outside_radius_returns_no_snap() -> void:
	var cands: Array[Vector2i] = [Vector2i(3, 0)]
	var got: Vector2i = LinesStroke.snap_to_port(cands, _center(Vector2i(3, 0)) + Vector2(60, 0), 48.0, 1.0)
	assert_that(got).is_equal(LinesStroke.NO_SNAP)


func test_radius_scales_with_zoom() -> void:
	var cands: Array[Vector2i] = [Vector2i(3, 0)]
	var p: Vector2 = _center(Vector2i(3, 0)) + Vector2(60, 0)
	assert_that(LinesStroke.snap_to_port(cands, p, 48.0, 0.5)).is_equal(Vector2i(3, 0))  # 96 world units
	assert_that(LinesStroke.snap_to_port(cands, p, 48.0, 2.0)).is_equal(LinesStroke.NO_SNAP)  # 24 world units


func test_nearest_wins_and_empty() -> void:
	var cands: Array[Vector2i] = [Vector2i(3, 0), Vector2i(4, 0)]
	assert_that(LinesStroke.snap_to_port(cands, _center(Vector2i(4, 0)) - Vector2(10, 0))).is_equal(Vector2i(4, 0))
	assert_that(LinesStroke.snap_to_port([] as Array[Vector2i], Vector2.ZERO)).is_equal(LinesStroke.NO_SNAP)
