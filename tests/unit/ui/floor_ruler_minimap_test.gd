extends GdUnitTestSuite
## FloorRuler and Minimap pure helpers plus the Hud hook (ux-spec 3.5).

func test_floor_to_y_roundtrip() -> void:
	for f in range(-2, 20):
		var y := FloorRuler.floor_to_y(f, -2, 19, 10.0, 440.0)
		assert_int(FloorRuler.y_to_floor(y, -2, 19, 10.0, 440.0)).is_equal(f)


func test_top_floor_is_above_ground() -> void:
	assert_float(FloorRuler.floor_to_y(10, 0, 10, 0.0, 110.0)).is_less(FloorRuler.floor_to_y(0, 0, 10, 0.0, 110.0))


func test_y_to_floor_clamps() -> void:
	assert_int(FloorRuler.y_to_floor(-50.0, 0, 9, 0.0, 100.0)).is_equal(9)
	assert_int(FloorRuler.y_to_floor(500.0, 0, 9, 0.0, 100.0)).is_equal(0)


func test_tick_step_grows_with_floor_count() -> void:
	assert_int(FloorRuler.tick_step(4, 400.0)).is_equal(1)
	assert_int(FloorRuler.tick_step(110, 440.0)).is_greater_equal(10)
	assert_int(FloorRuler.tick_step(1000, 100.0)).is_equal(50)


func test_tick_floors_every_five() -> void:
	var t := FloorRuler.tick_floors(0, 20, 5)
	assert_array(t).is_equal([0, 5, 10, 15, 20])


func test_tick_floors_top_not_crowded() -> void:
	var t := FloorRuler.tick_floors(0, 21, 5)
	assert_bool(t.has(20)).is_false()
	assert_bool(t.has(21)).is_true()
	assert_bool(t.has(0)).is_true()


func test_tick_floors_basement() -> void:
	var t := FloorRuler.tick_floors(-3, 10, 5)
	assert_bool(t.has(-3)).is_true()
	assert_bool(t.has(0)).is_true()
	assert_bool(t.has(10)).is_true()


func test_visible_floor_range() -> void:
	var h := float(TowerGrid.FLOOR_H)
	# Exactly floors 2..4 (world y from -5h to -2h).
	var r := FloorRuler.visible_floor_range(Rect2(0.0, -5.0 * h, 100.0, 3.0 * h))
	assert_that(r).is_equal(Vector2i(2, 4))
	assert_that(FloorRuler.visible_floor_range(Rect2())).is_equal(Vector2i.ZERO)


func test_jump_target_centres_floor() -> void:
	var p := FloorRuler.jump_target(3, 123.0)
	assert_float(p.x).is_equal(123.0)
	assert_int(TowerGrid.world_to_cell(p).y).is_equal(3)


func test_step_floor_clamps() -> void:
	assert_int(FloorRuler.step_floor(0, -1, 0, 9)).is_equal(0)
	assert_int(FloorRuler.step_floor(8, 5, 0, 9)).is_equal(9)


func test_severity_shapes_are_distinct_values() -> void:
	assert_int(FloorRuler.severity_of_grade(FacilityState.Grade.RED)).is_equal(FloorRuler.SEV_CRIT)
	assert_int(FloorRuler.severity_of_grade(FacilityState.Grade.AMBER)).is_equal(FloorRuler.SEV_WARN)
	assert_int(FloorRuler.severity_of_grade(FacilityState.Grade.GREEN)).is_equal(FloorRuler.SEV_NONE)


func test_collect_problems_without_sim_is_empty() -> void:
	assert_dict(FloorRuler.collect_problems(null, null)).is_empty()


func test_layout_rect_meets_hit_target_width() -> void:
	var r := FloorRuler.layout_rect(Vector2(1280, 720), 88.0, 190.0, 8.0)
	assert_float(r.size.x).is_greater_equal(48.0)
	assert_float(r.end.x).is_less_equal(1280.0)
	assert_float(r.size.y).is_equal(442.0)


func test_minimap_bounds_pad_and_min_width() -> void:
	var b := Minimap.world_bounds(50, 60, 0, 3)
	assert_float(b.size.x).is_greater_equal(float(Minimap.MIN_CELLS_WIDE * TowerGrid.CELL_W))
	assert_float(b.position.x).is_less_equal(float(50 * TowerGrid.CELL_W))
	assert_float(b.end.x).is_greater_equal(float(61 * TowerGrid.CELL_W))
	assert_float(b.end.y).is_equal(0.0)


func test_minimap_bounds_clamped_to_lot() -> void:
	var b := Minimap.world_bounds(0, TowerGrid.LOT_CELLS - 1, 0, 3)
	assert_float(b.position.x).is_equal(0.0)
	assert_float(b.size.x).is_equal(float(TowerGrid.LOT_CELLS * TowerGrid.CELL_W))


func test_minimap_map_roundtrip() -> void:
	var bounds := Minimap.world_bounds(50, 60, 0, 20)
	var content := Minimap.content_rect(bounds, Rect2(6, 48, 268, 114))
	var w := Vector2(60.0 * TowerGrid.CELL_W, -5.0 * TowerGrid.FLOOR_H)
	var back := Minimap.map_to_world(Minimap.world_to_map(w, bounds, content), bounds, content)
	assert_float(back.distance_to(w)).is_less(0.01)


func test_minimap_content_fits_body_and_keeps_aspect() -> void:
	var bounds := Rect2(0, -2000, 1000, 2000)
	var body := Rect2(0, 0, 268, 114)
	var c := Minimap.content_rect(bounds, body)
	assert_float(c.size.y).is_less_equal(body.size.y + 0.001)
	assert_float(c.size.x / c.size.y).is_equal_approx(0.5, 0.001)


func test_minimap_tap_outside_clamps_to_edge() -> void:
	var bounds := Rect2(0, -1000, 1000, 1000)
	var content := Rect2(10, 10, 100, 100)
	assert_that(Minimap.map_to_world(Vector2(-50, 500), bounds, content)).is_equal(Vector2(0, 0))


func test_minimap_pattern_wraps() -> void:
	assert_int(Minimap.pattern_for(0)).is_not_equal(Minimap.pattern_for(1))
	assert_int(Minimap.pattern_for(Minimap.PATTERN_COUNT + 2)).is_equal(Minimap.pattern_for(2))


func test_minimap_collapsed_is_header_tall_and_hits_48() -> void:
	assert_float(Minimap.control_size(true).y).is_equal(Minimap.HEADER_H)
	assert_float(Minimap.HEADER_H).is_greater_equal(48.0)
	assert_float(Minimap.control_size(false).y).is_greater(Minimap.HEADER_H)


func test_minimap_layout_position_is_bottom_right() -> void:
	assert_that(Minimap.layout_position(Vector2(1280, 720), Vector2(280, 168), 12.0)).is_equal(Vector2(988, 540))


func test_minimap_defaults_collapsed_slim_bar() -> void:
	var mm := Minimap.new()
	assert_bool(mm.collapsed).is_true()
	assert_float(mm.size.y).is_equal(48.0)
	assert_float(mm.size.x).is_greater_equal(48.0)
	mm.free()


func test_minimap_dock_rect_never_overlaps_build_bar() -> void:
	var vp := Vector2(1280, 720)
	for bar_h in [90.0, 150.0, 260.0]:
		var bar := Rect2(0.0, vp.y - bar_h, vp.x, bar_h)
		for collapsed in [true, false]:
			var r := Minimap.dock_rect(vp, Minimap.control_size(collapsed), bar.position.y, 8.0)
			assert_bool(r.intersects(bar)).is_false()
			assert_float(r.end.y).is_less_equal(bar.position.y - Minimap.DOCK_GAP + 0.01)
			assert_float(r.end.x).is_equal(vp.x - 8.0)


func test_minimap_expanded_grows_upward_same_bottom() -> void:
	var a := Minimap.dock_rect(Vector2(1280, 720), Minimap.control_size(true), 600.0, 8.0)
	var b := Minimap.dock_rect(Vector2(1280, 720), Minimap.control_size(false), 600.0, 8.0)
	assert_float(b.end.y).is_equal(a.end.y)
	assert_float(b.position.y).is_less(a.position.y)


func test_ruler_clear_of_minimap() -> void:
	var vp := Vector2(1280, 720)
	var mm := Minimap.dock_rect(vp, Minimap.control_size(false), 620.0, 8.0)
	var rr := FloorRuler.layout_rect(vp, 88.0, vp.y - mm.position.y + Minimap.DOCK_GAP, 8.0)
	assert_bool(rr.intersects(mm)).is_false()
	assert_float(rr.size.x).is_greater_equal(48.0)


func test_hud_minimap_does_not_overlap_bottom_bar() -> void:
	var hud := _hud()
	await get_tree().process_frame
	var mm := hud.get_ui_target(&"hud.minimap") as Minimap
	var bar := hud._bottom_bar.get_global_rect()
	assert_bool(mm.get_global_rect().intersects(bar)).is_false()
	mm.collapsed = false
	assert_bool(mm.get_global_rect().intersects(bar)).is_false()
	hud.queue_free()


# --- Hud hook ---

func _hud() -> Hud:
	var cat := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var hud := Hud.new()
	add_child(hud)
	hud.setup(TowerModel.new(cat), cat)
	return hud


func test_hud_registers_nav_targets() -> void:
	var hud := _hud()
	assert_object(hud.get_ui_target(&"hud.floor_nav")).is_instanceof(FloorRuler)
	assert_object(hud.get_ui_target(&"hud.minimap")).is_instanceof(Minimap)
	hud.queue_free()


func test_ruler_click_emits_floor_jump_and_hits_target() -> void:
	var ruler := FloorRuler.new()
	ruler.drive_camera = false
	add_child(ruler)
	ruler.size = Vector2(56, 412)
	ruler.set_range(0, 9)
	var got: Array[int] = []
	ruler.floor_jump_requested.connect(func(f: int) -> void: got.append(f))
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(20, 6.0 + 1.0)  # top of the track = top floor
	ruler._gui_input(ev)
	assert_array(got).is_equal([9])
	ruler.queue_free()


func test_minimap_chevron_toggle_emits_and_shrinks() -> void:
	var hud := _hud()
	var mm := hud.get_ui_target(&"hud.minimap") as Minimap
	var seen: Array[bool] = []
	hud.dock_toggled.connect(func(side: StringName, c: bool) -> void:
		if side == &"minimap":
			seen.append(c))
	var small_h := mm.size.y
	mm.collapsed = false
	assert_array(seen).is_equal([false])
	assert_float(mm.size.y).is_greater(small_h)
	mm.collapsed = true
	assert_array(seen).is_equal([false, true])
	hud.queue_free()


func test_minimap_tap_emits_pan_request() -> void:
	var mm := Minimap.new()
	mm.drive_camera = false
	add_child(mm)
	mm.collapsed = false
	var got: Array[Vector2] = []
	mm.minimap_pan_requested.connect(func(p: Vector2) -> void: got.append(p))
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(140, 100)
	mm._gui_input(ev)
	assert_int(got.size()).is_equal(1)
	mm.queue_free()
