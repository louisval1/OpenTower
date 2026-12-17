extends GdUnitTestSuite
## PauseMenu: starts hidden, Esc toggles, each button emits its signal.

var _p: PauseMenu


func before_test() -> void:
	_p = PauseMenu.new()
	add_child(_p)
	auto_free(_p)


func test_starts_hidden_with_five_entries() -> void:
	assert_bool(_p.is_open()).is_false()
	assert_array(_p.buttons.keys()).contains_exactly([&"resume", &"save", &"load", &"options", &"quit"])


func test_open_focuses_resume_and_resume_closes() -> void:
	var emitted: Array[bool] = []
	_p.visibility_toggled.connect(func(o: bool) -> void: emitted.append(o))
	_p.open_menu()
	assert_bool(_p.is_open()).is_true()
	assert_bool((_p.buttons[&"resume"] as Button).has_focus()).is_true()
	_p.choose(&"resume")
	assert_bool(_p.is_open()).is_false()
	assert_array(emitted).contains_exactly([true, false])


func test_save_load_options_keep_menu_open_and_emit() -> void:
	var got: Array[String] = []
	_p.save_requested.connect(func() -> void: got.append("save"))
	_p.load_requested.connect(func() -> void: got.append("load"))
	_p.options_requested.connect(func() -> void: got.append("options"))
	_p.open_menu()
	for id: StringName in [&"save", &"load", &"options"]:
		(_p.buttons[id] as Button).pressed.emit()
	assert_array(got).contains_exactly(["save", "load", "options"])
	assert_bool(_p.is_open()).is_true()


func test_quit_closes_and_emits() -> void:
	var got: Array[String] = []
	_p.quit_to_menu_requested.connect(func() -> void: got.append("quit"))
	_p.open_menu()
	_p.choose(&"quit")
	assert_array(got).contains_exactly(["quit"])
	assert_bool(_p.is_open()).is_false()


func test_escape_toggles() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	_p._unhandled_key_input(ev)
	assert_bool(_p.is_open()).is_true()
	_p._unhandled_key_input(ev)
	assert_bool(_p.is_open()).is_false()
	_p.listen_for_escape = false
	_p._unhandled_key_input(ev)
	assert_bool(_p.is_open()).is_false()
