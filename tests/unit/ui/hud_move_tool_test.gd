extends GdUnitTestSuite
## HUD tool rail: the Move tool button (BuildController.Tool.MOVE) beside Inspect/Bulldoze/Pan. Story type: UI.

var _hud: Hud


func before_test() -> void:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	_hud = Hud.new()
	add_child(_hud)
	_hud.setup(model, catalog)


func after_test() -> void:
	_hud.queue_free()


func test_move_and_pan_are_distinct_buttons() -> void:
	var move := _hud.get_ui_target(&"hud.tools.move") as Button
	var pan := _hud.get_ui_target(&"hud.tools.pan") as Button
	assert_object(move).is_not_null()
	assert_object(pan).is_not_null()
	assert_bool(move == pan).is_false()
	assert_str(move.tooltip_text).is_equal("Move a placed room")
	assert_str(pan.tooltip_text).is_equal("Pan")
	assert_object(move.icon).is_not_null()


func test_pressing_move_emits_tool_chosen_move() -> void:
	var got: Array[int] = []
	_hud.tool_chosen.connect(func(t: int) -> void: got.append(t))
	(_hud.get_ui_target(&"hud.tools.move") as Button).pressed.emit()
	assert_array(got).is_equal([BuildController.Tool.MOVE])


func test_set_active_move_highlights_only_move() -> void:
	_hud.set_active(BuildController.Tool.MOVE, "")
	assert_bool((_hud.get_ui_target(&"hud.tools.move") as Button).button_pressed).is_true()
	assert_bool((_hud.get_ui_target(&"hud.tools.inspect") as Button).button_pressed).is_false()
	assert_bool((_hud.get_ui_target(&"hud.tools.pan") as Button).button_pressed).is_false()


func test_move_target_is_registered() -> void:
	assert_bool(HudTargets.STATIC_IDS.has(&"hud.tools.move")).is_true()
