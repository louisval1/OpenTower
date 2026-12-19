extends GdUnitTestSuite
## QA round 6: every utility control is at least 48x48 at 1x, and `below` plant cards stay in the tray as disabled
## "Basement only" cards above ground. Story type: UI (BLOCKING).

var _hud: Hud
var _catalog: FacilityCatalog


func before_test() -> void:
	_catalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	_hud = Hud.new()
	add_child(_hud)
	_hud.setup(TowerModel.new(_catalog), _catalog)


func after_test() -> void:
	_hud.queue_free()


func test_lines_rail_button_is_48() -> void:
	var b := _hud.get_ui_target(&"hud.tools.lines") as Button
	assert_object(b).is_not_null()
	assert_float(b.get_combined_minimum_size().x).is_greater_equal(48.0)
	assert_float(b.get_combined_minimum_size().y).is_greater_equal(48.0)


func test_lines_chips_are_48() -> void:
	assert_int(_hud._lines_chip_buttons.size()).is_equal(2)
	for k: String in _hud._lines_chip_buttons:
		var s: Vector2 = (_hud._lines_chip_buttons[k] as Button).get_combined_minimum_size()
		assert_float(s.x).is_greater_equal(48.0)
		assert_float(s.y).is_greater_equal(48.0)


func test_snap_radius_is_48() -> void:
	assert_float(LinesStroke.SNAP_RADIUS_PX).is_greater_equal(48.0)


func test_plant_card_is_disabled_basement_only_above_ground() -> void:
	_hud._focus_floor = 0
	_hud._tab = "services"
	_hud._rebuild_cards()
	var card: BuildCard = _hud._item_buttons.get(&"power_station", _hud._item_buttons.get("power_station"))
	assert_object(card).is_not_null()
	assert_bool(card.disabled).is_true()
	assert_str(String(card.state["reason"])).is_equal("Basement only")
	assert_str(card.tooltip_text).is_equal("Plants must be built below ground. Select a basement floor.")


func test_plant_card_is_enabled_on_a_basement_floor() -> void:
	_hud._focus_floor = -1
	_hud._tab = "services"
	_hud._rebuild_cards()
	var card: BuildCard = _hud._item_buttons.get(&"power_station", _hud._item_buttons.get("power_station"))
	assert_object(card).is_not_null()
	assert_bool(card.disabled).is_false()
