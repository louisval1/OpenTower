extends GdUnitTestSuite
## MainMenu scene wiring: buttons, disabled Continue, request signals.

var _menu: MainMenu


func before_test() -> void:
	_menu = load("res://src/ui/menu/main_menu.tscn").instantiate()
	add_child(_menu)


func after_test() -> void:
	_menu.queue_free()


func test_buttons_in_order() -> void:
	assert_array(_menu.buttons.keys()).contains_exactly([&"continue", &"new_tower", &"load_tower", &"options", &"how_to_play", &"quit"])


func test_continue_disabled_without_save() -> void:
	assert_bool((_menu.buttons[&"continue"] as Button).disabled).is_true()
	assert_bool((_menu.buttons[&"new_tower"] as Button).disabled).is_false()


func test_first_enabled_button_has_focus() -> void:
	assert_bool((_menu.buttons[&"new_tower"] as Button).has_focus()).is_true()


func test_new_tower_emits_request() -> void:
	var monitor := monitor_signals(_menu)
	_menu.new_tower_requested.connect(func() -> void: pass)
	_menu.activate(MenuModel.NEW_TOWER)
	await assert_signal(monitor).is_emitted("new_tower_requested")


func test_disabled_continue_does_nothing() -> void:
	_menu.activate(MenuModel.CONTINUE)
	assert_bool(_menu._modal == null).is_true()


func test_coming_soon_opens_modal_and_closes() -> void:
	_menu.activate(MenuModel.OPTIONS)
	assert_bool(_menu._modal != null).is_true()
	_menu._close_modal()
	assert_bool(_menu._modal == null).is_true()


func test_strings_have_all_keys() -> void:
	for e in MenuModel.ENTRIES:
		assert_bool(MenuStrings.EN.has(e["key"])).is_true()
