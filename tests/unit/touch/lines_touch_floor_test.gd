extends GdUnitTestSuite
## QA round 6: a Lines stroke begun on the ground-floor lobby is built on that floor, not one floor up, at any zoom.
## The 64 px finger offset applies only once the stroke leaves its start floor. Story type: Integration (BLOCKING).

var _m: Main
var _ctl: BuildController
var _lx: int


func before_test() -> void:
	_m = auto_free(load("res://src/main.tscn").instantiate())
	add_child(_m)
	await await_idle_frame()
	_ctl = _m.get_node("%BuildController")
	_lx = _m.catalog.start_lobby_x
	_m.get_node("%CameraRig").input_mode.set_override(InputModeService.Override.TOUCH)
	_ctl.select_tool(BuildController.Tool.LINES)


## Screen point of the world centre of `cell`, `dy_px` screen px lower.
func _at(cell: Vector2i, dy_px: float = 0.0) -> Vector2:
	var world: Vector2 = TowerGrid.cell_to_world(cell) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5
	return _m.get_viewport().get_canvas_transform() * world + Vector2(0.0, dy_px)


func test_touch_on_lobby_starts_on_floor_zero_even_when_zoomed_out() -> void:
	var cam: Camera2D = _m.get_node("%CameraRig")
	cam.zoom = Vector2(0.4, 0.4)  # one floor is ~100 screen px, less than 2x the 64 px offset
	await await_idle_frame()
	var cell := Vector2i(_lx + 1, 0)
	_ctl._on_touch_drag_started(_at(cell, 30.0))
	_ctl._on_touch_drag_moved(_at(Vector2i(_lx + 4, 0), 30.0))
	assert_bool(_ctl.is_lines_stroking()).is_true()
	assert_int(_ctl._lines.start.y).is_equal(0)
	assert_int(_ctl._lines.end.y).is_equal(0)
	assert_int(_ctl._lines.start.x).is_equal(cell.x)
