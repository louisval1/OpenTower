extends GdUnitTestSuite
## Lines tool on touch: one finger paints a stroke 64 px above the contact, the lift leaves a pending ghost with the
## Confirm bar info, Confirm builds, Cancel clears, Quick build skips Confirm. Story type: Integration (BLOCKING).
## Spec: design/utilities/04-ux.md s2.3. The 48 px end handles are NOT built: RunHandles only resizes horizontal
## structure runs, so a Lines ghost has no handle mechanism yet (follow-up).

var _m: Main
var _ctl: BuildController
var _lx: int
var _base: int = 0  ## power branch cells the starter core already drew on a new game


func before_test() -> void:
	_m = auto_free(load("res://src/main.tscn").instantiate())
	add_child(_m)
	await await_idle_frame()
	_ctl = _m.get_node("%BuildController")
	_m.model.funds *= 100
	_lx = _m.catalog.start_lobby_x
	var row: Array[Vector2i] = []
	for x: int in range(_lx, _lx + 10):
		row.append(Vector2i(x, 1))
	_m.model.place_many("floor", row)
	_m.get_node("%CameraRig").input_mode.set_override(InputModeService.Override.TOUCH)
	_base = _m.model.lines.cell_count("power", LineNetwork.BRANCH)
	_ctl.select_tool(BuildController.Tool.LINES)


## Contact point on the centre of `cell`: a stroke starts under the finger (QA round 6); the 64 px offset applies only
## once the stroke leaves its start floor.
func _finger(cell: Vector2i) -> Vector2:
	var world: Vector2 = TowerGrid.cell_to_world(cell) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5
	return _m.get_viewport().get_canvas_transform() * world


func _paint(from: Vector2i, to: Vector2i) -> void:
	_ctl._on_touch_drag_started(_finger(from))
	_ctl._on_touch_drag_moved(_finger(to))
	_ctl._on_touch_drag_ended(_finger(to))


func _count() -> int:
	return _m.model.lines.cell_count("power", LineNetwork.BRANCH) - _base


func test_lines_tool_is_a_paint_tool_for_one_finger() -> void:
	assert_bool(_ctl._touch_paints()).is_true()
	assert_int(_m.get_node("%CameraRig").touch_router.one_finger_mode).is_equal(TouchGestureRouter.OneFingerMode.DRAG)
	_ctl.hand_mode = true
	assert_bool(_ctl._touch_paints()).is_false()


func test_stroke_in_progress_uses_the_cell_above_the_finger() -> void:
	var from := Vector2i(_lx + 1, 1)
	_ctl._on_touch_drag_started(_finger(from))
	_ctl._on_touch_drag_moved(_finger(from + Vector2i(4, 0)))
	assert_bool(_ctl.is_lines_stroking()).is_true()
	assert_int(_ctl._lines.start.x).is_equal(from.x)
	assert_int(_ctl._lines.end.x).is_equal(from.x + 4)
	assert_int(_ctl._lines.end.y).is_equal(1)
	assert_int(_ctl._lines.axis).is_equal(LinesStroke.Axis.HORIZONTAL)
	assert_int(_count()).is_equal(0)


func test_release_leaves_pending_ghost_and_builds_nothing() -> void:
	_paint(Vector2i(_lx + 1, 1), Vector2i(_lx + 5, 1))
	assert_bool(_ctl.is_lines_stroking()).is_false()
	assert_bool(_ctl.has_pending()).is_true()
	var info := _ctl.pending_info()
	assert_bool(info["valid"]).is_true()
	assert_int(info["count"]).is_equal(5)
	assert_int(info["cost"]).is_equal(5 * _m.model.lines.cost_of("power", LineNetwork.BRANCH))
	assert_int(_count()).is_equal(0)


func test_confirm_builds_the_stroke_as_one_undo_step() -> void:
	_paint(Vector2i(_lx + 1, 1), Vector2i(_lx + 5, 1))
	assert_bool(_ctl.confirm()).is_true()
	assert_bool(_ctl.has_pending()).is_false()
	assert_int(_count()).is_equal(5)
	_ctl.undo()
	assert_int(_count()).is_equal(0)


func test_cancel_clears_ghost_and_keeps_tool() -> void:
	_paint(Vector2i(_lx + 1, 1), Vector2i(_lx + 5, 1))
	_ctl.cancel()
	assert_bool(_ctl.has_pending()).is_false()
	assert_int(_count()).is_equal(0)
	assert_int(_ctl.tool).is_equal(BuildController.Tool.LINES)


func test_invalid_stroke_shows_reason_and_confirm_stays_pending() -> void:
	_paint(Vector2i(_lx + 1, 9), Vector2i(_lx + 3, 9))  # no floor on 9
	var info := _ctl.pending_info()
	assert_bool(info["valid"]).is_false()
	assert_str(info["reason"]).is_equal("No floor here")
	assert_bool(_ctl.confirm()).is_false()
	assert_bool(_ctl.has_pending()).is_true()


func test_new_stroke_replaces_the_pending_one() -> void:
	_paint(Vector2i(_lx + 1, 1), Vector2i(_lx + 5, 1))
	_paint(Vector2i(_lx + 2, 1), Vector2i(_lx + 3, 1))
	assert_int(_ctl.pending_info()["count"]).is_equal(2)


func test_second_finger_cancels_the_stroke_without_building() -> void:
	_ctl._on_touch_drag_started(_finger(Vector2i(_lx + 1, 1)))
	_ctl._on_touch_drag_moved(_finger(Vector2i(_lx + 4, 1)))
	_ctl._on_touch_paint_cancelled()
	assert_bool(_ctl.is_lines_stroking()).is_false()
	assert_bool(_ctl.has_pending()).is_false()
	assert_int(_count()).is_equal(0)


func test_quick_build_builds_on_release_without_pending() -> void:
	_ctl.quick_build = true
	_paint(Vector2i(_lx + 1, 1), Vector2i(_lx + 4, 1))
	assert_bool(_ctl.has_pending()).is_false()
	assert_int(_count()).is_equal(4)


func test_tool_change_drops_the_pending_ghost() -> void:
	_paint(Vector2i(_lx + 1, 1), Vector2i(_lx + 5, 1))
	_ctl.select_tool(BuildController.Tool.INSPECT)
	assert_bool(_ctl.has_pending()).is_false()
