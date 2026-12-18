extends Node
## Evidence capture: lift drag ghost (shot 1) and placed lift + stairs stack (shot 2).
## Run windowed (software GL ok): godot --path . res://production/qa/evidence/lift-stairs-drag/capture.tscn
const LIFT_X: int = 58
const OUT := "res://production/qa/evidence/lift-stairs-drag/"

func _screen(m: Main, cell: Vector2i) -> Vector2:
	var world: Vector2 = TowerGrid.cell_to_world(cell) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5
	return m.get_viewport().get_canvas_transform() * world

func _shot(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name))
	print("saved ", name, " ", img.get_size())

func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	var m: Main = load("res://src/main.tscn").instantiate()
	add_child(m)
	await get_tree().process_frame
	m.model.funds *= 100
	for f in range(1, 7):
		var cells: Array[Vector2i] = []
		for x in range(m.catalog.start_lobby_x, m.catalog.start_lobby_x + m.catalog.start_lobby_width):
			cells.append(Vector2i(x, f))
		m.model.place_many("floor", cells)
	var cam: Camera2D = m.get_node("%CameraRig")
	cam.position = TowerGrid.cell_to_world(Vector2i(LIFT_X + 6, 3))
	cam.zoom = Vector2(0.4, 0.4)
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "lift")
	ctl._left_pressed(_screen(m, Vector2i(LIFT_X + 2, 0)))
	ctl.set_hover_cell(Vector2i(LIFT_X + 2, 5))
	await _shot("01-lift-drag-ghost.png")
	ctl._finish_drag()
	# stairs: three stacked floors, drag 0 -> 3 (x = 66)
	ctl.select_tool(BuildController.Tool.PLACE, "stairs")
	ctl._left_pressed(_screen(m, Vector2i(66 + 3, 1)))
	ctl.set_hover_cell(Vector2i(66 + 3, 4))
	await _shot("02-stairs-drag-ghost.png")
	ctl._finish_drag()
	ctl.select_tool(BuildController.Tool.INSPECT)
	ctl.set_hover_cell(Vector2i(0, 0))
	await _shot("03-placed-lift-and-stairs.png")
	var lift := m.model.shaft_at(Vector2i(LIFT_X, 0))
	print("lift floors_tall=", lift.floors_tall if lift else -1)
	for f in range(1, 5):
		var p := m.model.placement_at(Vector2i(66, f))
		print("stairs floor ", f, " ", p.def_id if p else "none")
	get_tree().quit()
