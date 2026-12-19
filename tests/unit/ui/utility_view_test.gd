extends GdUnitTestSuite
## Utility view state (design/utilities/12 s1): toggle, Esc, Lines tool follows the view, normal view draws no lines.
## Story type: UI.

var _c: BuildController


func before_test() -> void:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	_c = BuildController.new()
	_c.model = model
	_c.catalog = catalog
	_c.view = auto_free(TowerView.new())
	add_child(_c)


func after_test() -> void:
	_c.queue_free()


func test_toggle_on_arms_lines_and_off_disarms() -> void:
	var seen: Array[bool] = []
	_c.utility_view_changed.connect(func(on: bool) -> void: seen.append(on))
	assert_bool(_c.utility_view).is_false()
	_c.toggle_utility_view()
	assert_bool(_c.utility_view).is_true()
	assert_int(_c.tool).is_equal(BuildController.Tool.LINES)
	_c.toggle_utility_view()
	assert_bool(_c.utility_view).is_false()
	assert_int(_c.tool).is_equal(BuildController.Tool.INSPECT)
	assert_array(seen).is_equal([true, false])


func test_selecting_lines_tool_enters_view() -> void:
	_c.select_tool(BuildController.Tool.LINES)
	assert_bool(_c.utility_view).is_true()


func test_escape_exits_view() -> void:
	_c.set_utility_view(true)
	assert_bool(_c.handle_escape()).is_true()
	assert_bool(_c.utility_view).is_false()
	assert_int(_c.tool).is_equal(BuildController.Tool.INSPECT)


func test_inspect_leaves_view_and_second_tap_path() -> void:
	_c.set_utility_view(true)
	_c.select_tool(BuildController.Tool.INSPECT)
	assert_bool(_c.utility_view).is_false()


func test_room_tools_refused_in_view() -> void:
	_c.set_utility_view(true)
	_c.select_tool(BuildController.Tool.MOVE)
	assert_int(_c.tool).is_equal(BuildController.Tool.LINES)
	_c.select_tool(BuildController.Tool.PLACE, "office")
	assert_int(_c.tool).is_equal(BuildController.Tool.LINES)
	assert_bool(_c.utility_view).is_true()


func test_pan_keeps_view() -> void:
	_c.set_utility_view(true)
	_c.select_tool(BuildController.Tool.PAN)
	assert_bool(_c.utility_view).is_true()


func test_overlay_draws_lines_only_in_view() -> void:
	assert_bool(LinesOverlay.draws_lines(false)).is_false()
	assert_bool(LinesOverlay.draws_lines(true)).is_true()
