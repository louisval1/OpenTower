extends GdUnitTestSuite
## Vertical drag-to-build for lifts and stairs through the real BuildController (mouse path and touch Confirm path).
## Spec: Tsuda request, drag vertically to cover every floor of a lift / stairs run (TowerModel.place_run).

const LIFT_X: int = 58  ## lift left cell; hover = x + 2 (lift is 4 wide)


func _main() -> Main:
	var m: Main = auto_free(load("res://src/main.tscn").instantiate())
	add_child(m)
	return m


func _build_floors(m: Main, top: int) -> void:
	m.model.funds *= 100
	for f in range(1, top + 1):
		var cells: Array[Vector2i] = []
		for x in range(m.catalog.start_lobby_x, m.catalog.start_lobby_x + m.catalog.start_lobby_width):
			cells.append(Vector2i(x, f))
		m.model.place_many("floor", cells)


func _screen(m: Main, cell: Vector2i) -> Vector2:
	var world: Vector2 = TowerGrid.cell_to_world(cell) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5
	return m.get_viewport().get_canvas_transform() * world


func test_mouse_drag_up_places_one_lift_across_all_floors() -> void:
	var m := _main()
	await await_idle_frame()
	_build_floors(m, 3)
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "lift")
	ctl._left_pressed(_screen(m, Vector2i(LIFT_X + 2, 0)))
	assert_bool(ctl._dragging).is_true()
	ctl.set_hover_cell(Vector2i(LIFT_X + 9, 3))  # x wanders, the column stays locked
	var rects: Array[Dictionary] = m.get_node("%TowerView")._preview
	assert_int(rects.size()).is_equal(1)
	assert_bool(rects[0]["valid"]).is_true()
	assert_int(rects[0]["size"].y).is_equal(4)
	assert_int(rects[0]["cell"].x).is_equal(LIFT_X)
	ctl._finish_drag()
	var shaft := m.model.shaft_at(Vector2i(LIFT_X, 0))
	assert_object(shaft).is_not_null()
	assert_int(shaft.floors_tall).is_equal(4)
	assert_bool(m.model.undo()).is_true()  # one undo entry
	assert_object(m.model.placement_at(Vector2i(LIFT_X, 2))).is_null()


func test_mouse_drag_down_covers_same_floors() -> void:
	var m := _main()
	await await_idle_frame()
	_build_floors(m, 3)
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "lift")
	ctl._left_pressed(_screen(m, Vector2i(LIFT_X + 2, 3)))
	ctl.set_hover_cell(Vector2i(LIFT_X + 2, 1))
	ctl._finish_drag()
	assert_int(m.model.shaft_at(Vector2i(LIFT_X, 1)).floors_tall).is_equal(3)


func test_plain_click_still_places_single_floor() -> void:
	var m := _main()
	await await_idle_frame()
	_build_floors(m, 3)
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "lift")
	ctl._left_pressed(_screen(m, Vector2i(LIFT_X + 2, 1)))
	ctl._finish_drag()
	assert_int(m.model.shaft_at(Vector2i(LIFT_X, 1)).floors_tall).is_equal(1)


func test_touch_drag_leaves_run_ghost_until_confirm() -> void:
	var m := _main()
	await await_idle_frame()
	_build_floors(m, 3)
	m.get_node("%CameraRig").input_mode.set_override(InputModeService.Override.TOUCH)
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "lift")
	ctl._on_touch_drag_started(_screen(m, Vector2i(LIFT_X + 2, 0)))
	ctl._on_touch_drag_moved(_screen(m, Vector2i(LIFT_X + 2, 3)))
	ctl._on_touch_drag_ended(_screen(m, Vector2i(LIFT_X + 2, 3)))
	assert_bool(ctl.has_pending()).is_true()
	assert_object(m.model.placement_at(Vector2i(LIFT_X, 0))).is_null()
	var info := ctl.pending_info()
	assert_bool(info["valid"]).is_true()
	assert_int(info["cost"]).is_greater(0)
	assert_bool(ctl.confirm()).is_true()
	assert_int(m.model.shaft_at(Vector2i(LIFT_X, 0)).floors_tall).is_equal(4)


func test_stairs_drag_builds_three_floor_stack() -> void:
	var m := _main()
	await await_idle_frame()
	_build_floors(m, 3)
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "stairs")
	var def := m.catalog.get_def("stairs")
	var x := LIFT_X + def.width / 2
	ctl._left_pressed(_screen(m, Vector2i(x, 0)))
	ctl.set_hover_cell(Vector2i(x, 2))
	ctl._finish_drag()
	var p := m.model.placement_at(Vector2i(LIFT_X, 1))
	assert_object(p).is_not_null()
	assert_int(p.floors_tall).is_equal(3)
