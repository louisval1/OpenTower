extends GdUnitTestSuite
## Selecting a lift shaft in inspect mode shows the Hud lift editor; empty space hides it
## (Main wires BuildController.shaft_selected to Hud.show_shaft). Milestone 3 lifts.

const SHAFT_CELL := Vector2i(58, 0)


func _main() -> Main:
	var m: Main = auto_free(load("res://src/main.tscn").instantiate())
	add_child(m)
	return m


func _editor(m: Main) -> LiftEditor:
	for c in m.get_node("%Hud").get_children():
		if c is LiftEditor:
			return c
	return null


func test_selecting_shaft_shows_editor_and_empty_space_hides_it() -> void:
	var m := _main()
	await await_idle_frame()
	m.model.funds *= 100
	for f in [1, 2]:
		var cells: Array[Vector2i] = []
		for x in range(m.catalog.start_lobby_x, m.catalog.start_lobby_x + m.catalog.start_lobby_width):
			cells.append(Vector2i(x, f))
		m.model.place_many("floor", cells)
	assert_int(m.model.place_shaft("lift", SHAFT_CELL, 3)).is_equal(TowerModel.Result.OK)
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.INSPECT)
	ctl._inspect(SHAFT_CELL + Vector2i(0, 1))
	var ed := _editor(m)
	assert_object(ed).is_not_null()
	assert_bool(ed.visible).is_true()
	assert_int(ed.shaft_uid()).is_equal(m.model.placement_at(SHAFT_CELL + Vector2i(0, 1)).uid)
	ctl._inspect(Vector2i(10, 20))
	assert_bool(ed.visible).is_false()
