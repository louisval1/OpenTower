extends GdUnitTestSuite
## M7 B3: 100-floor readability helpers (ruler tens, minimap feed dots and load tint, people culling and LOD).

func test_ruler_labels_in_tens_when_zoomed_out() -> void:
	assert_int(FloorRuler.overview_step(110, 2000.0)).is_equal(10)  # roomy, but still tens
	assert_int(FloorRuler.overview_step(110, 440.0)).is_equal(10)
	assert_int(FloorRuler.overview_step(1000, 100.0)).is_equal(50)


func test_ruler_small_tower_unchanged() -> void:
	assert_int(FloorRuler.overview_step(30, 440.0)).is_equal(FloorRuler.tick_step(30, 440.0))


func test_ruler_tens_floors() -> void:
	assert_array(FloorRuler.tick_floors(-10, 100, 10)).is_equal([-10, 0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100])


func test_feed_dots_map_severity_and_drop_info() -> void:
	var rows: Array = [
		{"severity": 3, "source": {"floor": 40, "x": 12.5}},
		{"severity": 2, "source": {"floor": 7, "x": 3.0}},
		{"severity": 1, "source": {"floor": 9, "x": 1.0}},
	]
	var dots := Minimap.feed_dots(rows)
	assert_int(dots.size()).is_equal(2)
	assert_int(dots[0]["sev"]).is_equal(FloorRuler.SEV_CRIT)
	assert_int(dots[0]["floor"]).is_equal(40)
	assert_int(dots[1]["sev"]).is_equal(FloorRuler.SEV_WARN)


func test_feed_dots_empty() -> void:
	assert_int(Minimap.feed_dots([]).size()).is_equal(0)


func test_load_by_floor_spreads_tall_placements() -> void:
	var m := Minimap.load_by_floor([{"floor": 3, "tall": 2, "count": 10}, {"floor": 4, "tall": 1, "count": 2}, {"floor": 8, "tall": 1, "count": 0}])
	assert_int(m[3]).is_equal(5)
	assert_int(m[4]).is_equal(7)
	assert_bool(m.has(8)).is_false()


func test_load_level_and_tint_clamp() -> void:
	assert_float(Minimap.load_level(0)).is_equal(0.0)
	assert_float(Minimap.load_level(Minimap.LOAD_FULL_PER_FLOOR * 3)).is_equal(1.0)
	assert_float(Minimap.load_color(0.0).a).is_equal(0.0)
	assert_float(Minimap.load_color(2.0).a).is_equal_approx(Minimap.LOAD_TINT_ALPHA, 0.001)


func test_cull_rect_cells_has_margin() -> void:
	var vis := Rect2(0.0, -512.0, 640.0, 512.0)  # 10 cells wide, 2 floors, floors 0..1
	var r := PeopleView.cull_rect_cells(vis)
	assert_float(r.position.x).is_equal(-1.0)
	assert_float(r.position.y).is_equal(-1.0)
	assert_float(r.size.x).is_equal(12.0)
	assert_float(r.size.y).is_equal(4.0)


func test_dot_lod_threshold() -> void:
	assert_bool(PeopleView.use_dots(0.05, 1000)).is_true()
	assert_bool(PeopleView.use_dots(0.25, 1000)).is_true()  # 28 px < DOT_MAX_PX 32
	assert_bool(PeopleView.use_dots(0.5, 1000)).is_false()  # 56 px
	assert_bool(PeopleView.use_dots(1.0, 1000)).is_false()  # 112 px


func test_view_never_uses_full_rows() -> void:
	var src := FileAccess.get_file_as_string("res://src/tower/people_view.gd")
	assert_bool(src.contains("people_views(")).is_false()
	assert_bool(src.contains("people_view_rows_scan")).is_false()
	assert_bool(src.contains("people_view_rows(")).is_true()
