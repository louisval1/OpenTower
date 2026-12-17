extends GdUnitTestSuite
## Pending placement (ghost, then Confirm) on touch. Story type: Logic/Integration (BLOCKING).
## Spec: design/ui/touch-controls-spec.md section 3. Uses the real Main scene like lift_placement_flow_test.

var _m: Main
var _ctl: BuildController


func before_test() -> void:
	_m = auto_free(load("res://src/main.tscn").instantiate())
	add_child(_m)
	await await_idle_frame()
	_ctl = _m.get_node("%BuildController")
	_m.model.funds *= 100


func _screen(cell: Vector2i) -> Vector2:
	var world: Vector2 = TowerGrid.cell_to_world(cell) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5
	return _m.get_viewport().get_canvas_transform() * world


func _touch() -> void:
	_m.get_node("%CameraRig").input_mode.set_override(InputModeService.Override.TOUCH)


func _cell() -> Vector2i:
	return Vector2i(_m.catalog.start_lobby_x + 1, 1)


func test_tap_leaves_ghost_and_builds_nothing_until_confirm() -> void:
	_touch()
	_ctl.select_tool(BuildController.Tool.PLACE, "floor")
	_ctl._on_touch_tap(_screen(_cell()))
	assert_bool(_ctl.has_pending()).is_true()
	assert_str(_m.model.structure_at(_cell())).is_equal("")
	assert_bool(_ctl.pending_info()["valid"]).is_true()
	assert_bool(_ctl.confirm()).is_true()
	assert_str(_m.model.structure_at(_cell())).is_equal("floor")
	assert_bool(_ctl.has_pending()).is_false()


func test_cancel_discards_ghost_then_second_cancel_exits_tool() -> void:
	_touch()
	_ctl.select_tool(BuildController.Tool.PLACE, "floor")
	_ctl._on_touch_tap(_screen(_cell()))
	_ctl.cancel()
	assert_bool(_ctl.has_pending()).is_false()
	assert_str(_m.model.structure_at(_cell())).is_equal("")
	assert_int(_ctl.tool).is_equal(BuildController.Tool.PLACE)
	_ctl.cancel()
	assert_int(_ctl.tool).is_equal(BuildController.Tool.INSPECT)


func test_invalid_ghost_reports_reason_and_confirm_keeps_it_pending() -> void:
	_touch()
	_ctl.select_tool(BuildController.Tool.PLACE, "floor")
	_ctl._on_touch_tap(_screen(Vector2i(_cell().x, 9)))  # nothing supports floor 9
	var info := _ctl.pending_info()
	assert_bool(info["valid"]).is_false()
	assert_str(info["reason"]).is_not_empty()
	assert_bool(_ctl.confirm()).is_false()
	assert_bool(_ctl.has_pending()).is_true()


func test_second_finger_cancels_paint_run_without_building() -> void:
	_touch()
	_ctl.select_tool(BuildController.Tool.PLACE, "floor")
	_ctl._on_touch_drag_started(_screen(_cell()))
	_ctl._on_touch_drag_moved(_screen(_cell() + Vector2i(2, 0)))
	_ctl._on_touch_paint_cancelled()
	assert_bool(_ctl.has_pending()).is_false()
	assert_str(_m.model.structure_at(_cell())).is_equal("")


func test_paint_run_becomes_pending_and_confirm_places_all_cells() -> void:
	_touch()
	_ctl.select_tool(BuildController.Tool.PLACE, "floor")
	_ctl._on_touch_drag_started(_screen(_cell()))
	_ctl._on_touch_drag_moved(_screen(_cell() + Vector2i(2, 0)))
	_ctl._on_touch_drag_ended(_screen(_cell() + Vector2i(2, 0)))
	assert_bool(_ctl.has_pending()).is_true()
	assert_int(_ctl.pending_info()["count"]).is_equal(3)
	assert_str(_m.model.structure_at(_cell())).is_equal("")
	assert_bool(_ctl.confirm()).is_true()
	assert_str(_m.model.structure_at(_cell() + Vector2i(2, 0))).is_equal("floor")


func test_quick_build_builds_on_tap_without_pending() -> void:
	_touch()
	_ctl.quick_build = true
	_ctl.select_tool(BuildController.Tool.PLACE, "floor")
	_ctl._on_touch_tap(_screen(_cell()))
	assert_bool(_ctl.has_pending()).is_false()
	assert_str(_m.model.structure_at(_cell())).is_equal("floor")


func test_mouse_mode_never_pends() -> void:
	_m.get_node("%CameraRig").input_mode.set_override(InputModeService.Override.MOUSE)
	_ctl.select_tool(BuildController.Tool.PLACE, "floor")
	_ctl._on_touch_tap(_screen(_cell()))
	assert_bool(_ctl.has_pending()).is_false()


func test_bulldoze_pending_removes_only_on_confirm() -> void:
	_touch()
	_m.model.place("floor", _cell())
	_ctl.select_tool(BuildController.Tool.BULLDOZE)
	_ctl._on_touch_tap(_screen(_cell()))
	assert_bool(_ctl.has_pending()).is_true()
	assert_int(_ctl.pending_info()["cost"]).is_less(0)
	assert_str(_m.model.structure_at(_cell())).is_equal("floor")
	_ctl.confirm()
	assert_str(_m.model.structure_at(_cell())).is_equal("")


func test_hud_blocker_sees_build_bar_and_not_world() -> void:
	var hud: Hud = _m.get_node("%Hud")
	await await_idle_frame()
	var vp := _m.get_viewport().get_visible_rect().size
	assert_bool(hud.blocks_point(Vector2(vp.x * 0.5, vp.y - 4.0))).is_true()
	assert_bool(hud.blocks_point(Vector2(vp.x * 0.5, vp.y * 0.4))).is_false()


func test_tap_places_ghost_even_when_hud_left_pointer_over_ui_stuck() -> void:
	# Regression: on touch there is no mouse_exited, so a card tap left _over_ui true and the
	# next world tap produced no ghost / Confirm bar (iPad dpr 2).
	_touch()
	_ctl.select_tool(BuildController.Tool.PLACE, "floor")
	_ctl.set_pointer_over_ui(true)
	_ctl._on_touch_tap(_screen(_cell()))
	assert_bool(_ctl.has_pending()).is_true()
