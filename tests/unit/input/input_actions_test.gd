extends GdUnitTestSuite
## InputActions registry: defaults, overrides, persistence, conflicts, swap, reset, invalid data.
## Story type: Logic (BLOCKING). Uses temp settings files, never user://settings.cfg.

var _path: String = ""


func _store() -> SettingsStore:
	_path = "user://test_bindings_%d.cfg" % Time.get_ticks_usec()
	return SettingsStore.new(_path)


func after_test() -> void:
	if _path != "" and FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	InputActions.register_all(SettingsStore.new("user://nonexistent_bindings.cfg"))


func _key(code: int, physical: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	if physical:
		ev.physical_keycode = (code & KEY_CODE_MASK) as Key
	else:
		ev.keycode = (code & KEY_CODE_MASK) as Key
	ev.ctrl_pressed = (code & KEY_MASK_CTRL) != 0
	ev.pressed = true
	return ev


func test_table_defaults() -> void:
	assert_bool(InputActions.has_action(&"cam_left")).is_true()
	assert_array(InputActions.default_pair(&"cam_left")).is_equal([KEY_A, KEY_LEFT])
	assert_array(InputActions.default_pair(&"undo")).is_equal([KEY_Z | KEY_MASK_CTRL, KEY_Z | KEY_MASK_META])
	assert_array(InputActions.default_pair(&"show_help")).is_equal([KEY_F1, 0])
	assert_bool(InputActions.has_action(&"nope")).is_false()


func test_register_all_is_idempotent_and_applies_defaults() -> void:
	var s := _store()
	InputActions.register_all(s)
	InputActions.register_all(s)
	assert_int(InputMap.action_get_events(&"cam_left").size()).is_equal(2)
	assert_int(InputMap.action_get_events(&"quick_save").size()).is_equal(1)
	assert_bool(InputActions.pressed(_key(KEY_F5), &"quick_save")).is_true()
	assert_bool(InputActions.pressed(_key(KEY_Z | KEY_MASK_CTRL), &"undo")).is_true()
	assert_bool(InputActions.pressed(_key(KEY_Z), &"undo")).is_false()  # modifiers must match
	assert_bool(InputActions.pressed(_key(KEY_A, true), &"cam_left")).is_true()  # camera keys are physical


func test_override_applies_to_input_map() -> void:
	var s := _store()
	assert_bool(InputActions.set_binding(s, &"quick_save", 0, KEY_F6)).is_true()
	InputActions.register_all(s)
	assert_bool(InputActions.pressed(_key(KEY_F6), &"quick_save")).is_true()
	assert_bool(InputActions.pressed(_key(KEY_F5), &"quick_save")).is_false()
	assert_bool(InputActions.is_changed(s, &"quick_save")).is_true()


func test_override_persists_and_reloads() -> void:
	var s := _store()
	InputActions.set_binding(s, &"toggle_report", 1, KEY_R)
	assert_int(s.save_file()).is_equal(OK)
	var s2 := SettingsStore.new(_path)
	s2.load_file()
	assert_array(InputActions.pair(s2, &"toggle_report")).is_equal([KEY_T, KEY_R])
	assert_array(InputActions.pair(s2, &"show_help")).is_equal([KEY_F1, 0])


func test_override_equal_to_default_is_not_stored() -> void:
	var s := _store()
	InputActions.set_binding(s, &"quick_save", 0, KEY_F6)
	InputActions.set_binding(s, &"quick_save", 0, KEY_F5)
	assert_dict(s.binding_overrides()).is_empty()


func test_conflict_detection_and_swap() -> void:
	var s := _store()
	assert_str(String(InputActions.find_conflict(s, &"quick_save", KEY_F9))).is_equal("quick_load")
	assert_str(String(InputActions.find_conflict(s, &"quick_save", KEY_F5))).is_equal("")  # own key
	assert_str(String(InputActions.find_conflict(s, &"quick_save", KEY_F7))).is_equal("")
	assert_bool(InputActions.swap_binding(s, &"quick_save", 0, KEY_F9)).is_true()
	assert_array(InputActions.pair(s, &"quick_save")).is_equal([KEY_F9, 0])
	assert_array(InputActions.pair(s, &"quick_load")).is_equal([KEY_F5, 0])


func test_swap_moves_old_key_into_other_slot_only() -> void:
	var s := _store()
	# cam_up secondary (Up) taken by cam_down? no: bind cam_left primary to W (cam_up primary).
	assert_bool(InputActions.swap_binding(s, &"cam_left", 0, KEY_W)).is_true()
	assert_array(InputActions.pair(s, &"cam_left")).is_equal([KEY_W, KEY_LEFT])
	assert_array(InputActions.pair(s, &"cam_up")).is_equal([KEY_A, KEY_UP])


func test_binding_the_other_slot_key_swaps_slots() -> void:
	var s := _store()
	InputActions.set_binding(s, &"cam_left", 0, KEY_LEFT)
	assert_array(InputActions.pair(s, &"cam_left")).is_equal([KEY_LEFT, KEY_A])


func test_reset_one_and_all() -> void:
	var s := _store()
	InputActions.set_binding(s, &"quick_save", 0, KEY_F6)
	InputActions.set_binding(s, &"show_help", 0, KEY_H)
	InputActions.reset_action(s, &"quick_save")
	assert_array(InputActions.pair(s, &"quick_save")).is_equal([KEY_F5, 0])
	assert_bool(InputActions.is_changed(s, &"show_help")).is_true()
	InputActions.reset_all(s)
	assert_dict(s.binding_overrides()).is_empty()


func test_unbind_secondary() -> void:
	var s := _store()
	assert_bool(InputActions.set_binding(s, &"cam_left", 1, 0)).is_true()
	assert_array(InputActions.pair(s, &"cam_left")).is_equal([KEY_A, 0])


func test_invalid_data_is_rejected() -> void:
	var s := _store()
	assert_bool(InputActions.set_binding(s, &"nope", 0, KEY_F6)).is_false()
	assert_bool(InputActions.set_binding(s, &"quick_save", 0, KEY_ESCAPE)).is_false()
	assert_bool(InputActions.set_binding(s, &"quick_save", 0, KEY_ENTER)).is_false()
	assert_bool(InputActions.set_binding(s, &"quick_save", 0, KEY_SHIFT)).is_false()
	assert_bool(InputActions.set_binding(s, &"quick_save", 2, KEY_F6)).is_false()
	assert_bool(s.set_binding_override("quick_save", [1])).is_false()
	assert_bool(s.set_binding_override("quick_save", ["a", "b"])).is_false()
	assert_dict(s.binding_overrides()).is_empty()


func test_bad_stored_bindings_are_ignored_on_load() -> void:
	var s := _store()
	var cfg := ConfigFile.new()
	cfg.set_value("bindings", "unknown_action", [KEY_F6, 0])
	cfg.set_value("bindings", "quick_save", "garbage")
	cfg.set_value("bindings", "quick_load", [KEY_ESCAPE, KEY_F6])
	cfg.set_value("bindings", "show_help", [KEY_H, KEY_H])
	cfg.save(_path)
	assert_int(s.load_file()).is_equal(OK)
	assert_array(InputActions.pair(s, &"quick_save")).is_equal([KEY_F5, 0])
	assert_array(InputActions.pair(s, &"quick_load")).is_equal([0, KEY_F6])  # Esc dropped, rest kept
	assert_array(InputActions.pair(s, &"show_help")).is_equal([KEY_H, 0])
	assert_bool(s.binding_overrides().has("unknown_action")).is_false()


func test_code_from_event_ignores_modifier_esc_and_echo() -> void:
	assert_int(InputActions.code_from_event(&"undo", _key(KEY_SHIFT))).is_equal(0)
	assert_int(InputActions.code_from_event(&"undo", _key(KEY_ESCAPE))).is_equal(0)
	assert_int(InputActions.code_from_event(&"undo", _key(KEY_Q))).is_equal(KEY_Q)
	assert_int(InputActions.code_from_event(&"undo", _key(KEY_Q | KEY_MASK_CTRL))).is_equal(KEY_Q | KEY_MASK_CTRL)


func test_settings_schema_has_touch_flags() -> void:
	var s := _store()
	assert_bool(s.get_default("quick_build") as bool).is_false()
	assert_bool(s.get_default("left_handed") as bool).is_false()
	assert_str(String(s.describe("left_handed")["tab"])).is_equal("gameplay")
