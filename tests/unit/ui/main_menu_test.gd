extends GdUnitTestSuite
## MainMenu scene wiring: buttons, disabled Continue, request signals.

const DIR := "user://test_menu_saves"

class Section extends RefCounted:
	func to_dict() -> Dictionary:
		return {}

	func load_dict(_d: Dictionary) -> bool:
		return true


var _menu: MainMenu
var _saves: SaveSystem


func before_test() -> void:
	_clear_dir()
	_saves = SaveSystem.new()
	_saves.base_dir = DIR
	_saves.register_section("tower", Section.new())
	_saves.time_provider = func() -> int: return 1797500000
	_saves.summary_provider = func() -> Dictionary: return {"tier": 2, "population": 40, "funds": 5000, "date": "Y1"}
	LoadRequest.slot_id = ""
	_menu = _make_menu()


func after_test() -> void:
	_menu.queue_free()
	_clear_dir()


func _make_menu() -> MainMenu:
	var m: MainMenu = load("res://src/ui/menu/main_menu.tscn").instantiate()
	m.save_system = _saves
	m.settings_store = SettingsStore.new("user://test_menu_settings.cfg")
	add_child(m)
	return m


func _clear_dir() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)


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
	_menu.activate(MenuModel.HOW_TO_PLAY)
	assert_bool(_menu._modal != null).is_true()
	_menu._close_modal()
	assert_bool(_menu._modal == null).is_true()


func test_strings_have_all_keys() -> void:
	for e in MenuModel.ENTRIES:
		assert_bool(MenuStrings.EN.has(e["key"])).is_true()


func test_continue_enabled_with_save_and_loads_newest() -> void:
	_saves.tower_name = "Alpha"
	_saves.save_to_slot("slot_1")
	_menu.queue_free()
	_menu = _make_menu()
	assert_bool((_menu.buttons[&"continue"] as Button).disabled).is_false()
	var got: Array[String] = []
	_menu.load_slot_requested.connect(func(id: String) -> void: got.append(id))
	_menu.activate(MenuModel.CONTINUE)
	assert_array(got).contains_exactly(["slot_1"])


func test_load_tower_opens_load_list_and_load_emits_slot() -> void:
	_saves.save_to_slot("slot_2", "Beta")
	_menu.activate(MenuModel.LOAD_TOWER)
	var list := _menu._overlay as SaveLoadMenu
	assert_object(list).is_not_null()
	assert_int(list.mode).is_equal(SaveLoadMenu.Mode.LOAD)
	var got: Array[String] = []
	_menu.load_slot_requested.connect(func(id: String) -> void: got.append(id))
	list.select_slot("slot_2")
	assert_bool(list.request_load()).is_true()
	assert_array(got).contains_exactly(["slot_2"])


func test_load_request_take_clears() -> void:
	LoadRequest.slot_id = "slot_5"
	assert_str(LoadRequest.take()).is_equal("slot_5")
	assert_str(LoadRequest.slot_id).is_equal("")


func test_options_opens_over_menu_and_closes() -> void:
	_menu.activate(MenuModel.OPTIONS)
	var opt := _menu._overlay as OptionsMenu
	assert_object(opt).is_not_null()
	opt.apply_live = false
	opt.back()
	await get_tree().process_frame
	assert_bool(_menu._overlay == null).is_true()


func test_overlay_blocks_other_entries() -> void:
	_menu.activate(MenuModel.OPTIONS)
	var first: Control = _menu._overlay
	_menu.activate(MenuModel.LOAD_TOWER)
	assert_bool(_menu._overlay == first).is_true()
	(first as OptionsMenu).apply_live = false
	(first as OptionsMenu).back()
