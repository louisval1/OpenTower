extends GdUnitTestSuite
## Esc ordering in BuildController: drag > tool back to INSPECT > clear selection > nothing (pause may open).
## Spec: Esc priority (tool/selection cleared before the pause menu in Main).


func _main() -> Main:
	var m: Main = auto_free(load("res://src/main.tscn").instantiate())
	add_child(m)
	return m


func _select_first(m: Main, ctl: BuildController) -> TowerModel.Placement:
	var p: TowerModel.Placement = m.model.placements()[0]
	ctl._set_selected(p)
	return p


func test_idle_inspect_does_not_consume() -> void:
	var m := _main()
	await await_idle_frame()
	var ctl: BuildController = m.get_node("%BuildController")
	assert_bool(ctl.esc_would_consume()).is_false()
	assert_bool(ctl.handle_escape()).is_false()


func test_place_tool_consumed_then_returns_to_inspect() -> void:
	var m := _main()
	await await_idle_frame()
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "floor")
	assert_bool(ctl.esc_would_consume()).is_true()
	assert_bool(ctl.handle_escape()).is_true()
	assert_int(ctl.tool).is_equal(BuildController.Tool.INSPECT)
	assert_bool(ctl.esc_would_consume()).is_false()


func test_selection_cleared_before_pause() -> void:
	var m := _main()
	await await_idle_frame()
	var ctl: BuildController = m.get_node("%BuildController")
	if m.model.placements().is_empty():
		return
	_select_first(m, ctl)
	var events: Array = []
	ctl.selection_changed.connect(func(p): events.append(p))
	assert_bool(ctl.esc_would_consume()).is_true()
	assert_bool(ctl.handle_escape()).is_true()
	assert_array(events).has_size(1)
	assert_object(events[0]).is_null()
	assert_bool(ctl.handle_escape()).is_false()


func test_tool_cleared_first_then_selection_then_pause() -> void:
	var m := _main()
	await await_idle_frame()
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.BULLDOZE)
	assert_bool(ctl.handle_escape()).is_true()
	assert_int(ctl.tool).is_equal(BuildController.Tool.INSPECT)
	assert_bool(ctl.handle_escape()).is_false()


func test_drag_cancelled_first_keeps_tool() -> void:
	var m := _main()
	await await_idle_frame()
	var ctl: BuildController = m.get_node("%BuildController")
	ctl.select_tool(BuildController.Tool.PLACE, "floor")
	ctl._dragging = true
	assert_bool(ctl.handle_escape()).is_true()
	assert_bool(ctl._dragging).is_false()
	assert_int(ctl.tool).is_equal(BuildController.Tool.PLACE)
