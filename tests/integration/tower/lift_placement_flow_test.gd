extends GdUnitTestSuite
## Drives the real BuildController (PLACE tool with the lift item, click path, ghost preview, bulldoze,
## undo) in the real Main scene, then runs the Simulation so people ride the placed lift.
## Spec: design/quick-specs/m3-lifts.md section 3.1 (one 4-cell segment per floor, stacked = one shaft).

const LIFT_X: int = 58  ## segment left cell; the facility is centred on the hovered cell (hover = x + 2)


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


## Simulates a real left click on the centre of a cell through the controller's click path.
func _click(ctl: BuildController, m: Main, cell: Vector2i) -> void:
	var world: Vector2 = TowerGrid.cell_to_world(cell) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5
	var screen: Vector2 = m.get_viewport().get_canvas_transform() * world
	ctl._left_pressed(screen)
	if ctl._dragging:
		ctl._finish_drag()


func _hover_cell(floor_index: int) -> Vector2i:
	return Vector2i(LIFT_X + 2, floor_index)


func _ghost_valid(m: Main, ctl: BuildController, floor_index: int) -> bool:
	ctl.set_hover_cell(_hover_cell(floor_index))
	var rects: Array[Dictionary] = m.get_node("%TowerView")._preview
	assert_int(rects.size()).is_equal(1)
	return rects[0]["valid"]


func test_stacked_segments_merge_split_and_undo() -> void:
	var m := _main()
	await await_idle_frame()
	_build_floors(m, 3)
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "lift")
	assert_bool(_ghost_valid(m, ctl, 0)).is_true()
	assert_bool(_ghost_valid(m, ctl, 2)).is_true()  # nothing below it on the column yet -> still a fresh shaft
	for f in [0, 1, 2]:
		assert_bool(_ghost_valid(m, ctl, f)).is_true()
		_click(ctl, m, _hover_cell(f))
		assert_object(m.model.placement_at(Vector2i(LIFT_X, f))).is_not_null()
	# One shaft of 3 floors.
	var shaft := m.model.shaft_at(Vector2i(LIFT_X, 0))
	assert_int(shaft.floors_tall).is_equal(3)
	assert_object(m.model.shaft_at(Vector2i(LIFT_X, 2))).is_same(shaft)
	assert_int(m.model.placements().filter(func(p): return p.def_id == "lift").size()).is_equal(1)
	# Occupied cell gives an invalid ghost.
	assert_bool(_ghost_valid(m, ctl, 1)).is_false()
	# Extending on the next floor stays valid and grows the shaft.
	assert_bool(_ghost_valid(m, ctl, 3)).is_true()
	_click(ctl, m, _hover_cell(3))
	assert_int(m.model.shaft_at(Vector2i(LIFT_X, 0)).floors_tall).is_equal(4)

	# Bulldoze the middle segment (floor 1): shaft splits in two.
	ctl.select_tool(BuildController.Tool.BULLDOZE)
	_click(ctl, m, Vector2i(LIFT_X + 1, 1))
	assert_object(m.model.placement_at(Vector2i(LIFT_X, 1))).is_null()
	var low := m.model.shaft_at(Vector2i(LIFT_X, 0))
	var high := m.model.shaft_at(Vector2i(LIFT_X, 2))
	assert_object(low).is_not_null()
	assert_object(high).is_not_null()
	assert_int(low.floors_tall).is_equal(1)
	assert_int(high.floors_tall).is_equal(2)
	assert_int(low.uid).is_not_equal(high.uid)

	# Bulldoze is not undoable by design (it clears the undo stack, TowerModel.bulldoze_many).
	assert_bool(ctl.model.can_undo()).is_false()
	# Undo of a placement restores the split state: a bridging segment merges two shafts, undo splits them.
	ctl.select_tool(BuildController.Tool.PLACE, "lift")
	_click(ctl, m, _hover_cell(1))
	assert_int(m.model.shaft_at(Vector2i(LIFT_X, 0)).floors_tall).is_equal(4)
	ctl.undo()
	var low2 := m.model.shaft_at(Vector2i(LIFT_X, 0))
	var high2 := m.model.shaft_at(Vector2i(LIFT_X, 2))
	assert_int(low2.floors_tall).is_equal(1)
	assert_int(high2.floors_tall).is_equal(2)
	assert_int(low2.uid).is_equal(low.uid)
	assert_int(high2.uid).is_equal(high.uid)
	assert_object(m.model.placement_at(Vector2i(LIFT_X, 1))).is_null()


func test_people_ride_a_lift_placed_through_the_controller() -> void:
	var m := _main()
	await await_idle_frame()
	_build_floors(m, 6)
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "lift")
	for f in range(0, 7):
		_click(ctl, m, _hover_cell(f))
	ctl.select_tool(BuildController.Tool.INSPECT)
	for f in range(1, 7):
		assert_int(m.model.place("office", Vector2i(m.catalog.start_lobby_x, f))).is_equal(TowerModel.Result.OK)
	var sim = m.sim
	sim.sync_with_model()
	for i in range(3 * 1440):
		sim.step_minute()
	var boardings := 0
	var ls = sim.lifts
	for uid in ls.shaft_uids():
		boardings += ls.shaft(uid).boardings
	print("LIFT_FLOW population=%d boardings=%d" % [sim.population(), boardings])
	assert_int(sim.population()).is_greater(0)
	assert_int(boardings).is_greater(0)
