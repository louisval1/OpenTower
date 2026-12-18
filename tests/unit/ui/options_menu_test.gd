extends GdUnitTestSuite
## OptionsMenu: row building from the schema, clamping, reset, debounce, signals, web rule.
## Story type: UI logic (BLOCKING). Settings are written to a temp path, never user://settings.cfg.

var _path: String = ""


func _menu(web: bool = false) -> OptionsMenu:
	_path = "user://test_settings_%d.cfg" % Time.get_ticks_usec()
	var m := OptionsMenu.new()
	m.setup(SettingsStore.new(_path))
	m.apply_live = false
	m.free_on_close = false
	m.force_web = web
	add_child(m)
	auto_free(m)
	return m


func after_test() -> void:
	if _path != "" and FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


func test_audio_tab_rows_are_sliders_and_a_check() -> void:
	var m: OptionsMenu = _menu()
	var rows: Array[Dictionary] = m.rows_for_tab("audio")
	assert_int(rows.size()).is_equal(7)
	var kinds: Array = rows.map(func(r: Dictionary) -> String: return r["kind"])
	assert_array(kinds).contains_exactly(["slider", "slider", "slider", "slider", "slider", "check", "check"])
	assert_str(rows[0]["label"]).is_equal("Master volume")


func test_enum_and_small_int_rows_are_choices_with_labels() -> void:
	var m: OptionsMenu = _menu()
	var ui_scale: Dictionary = m.build_row("ui_scale")
	assert_str(ui_scale["kind"]).is_equal("choice")
	assert_array(ui_scale["values"]).is_equal([0, 75, 100, 125, 150, 175, 200])
	assert_str(ui_scale["labels"][0]).is_equal("Auto")
	assert_str(ui_scale["labels"][3]).is_equal("125%")
	var interval: Dictionary = m.build_row("autosave_interval")
	assert_array(interval["labels"]).is_equal(["Off", "Every quarter", "Every 2 quarters"])


func test_every_schema_key_appears_on_exactly_one_tab() -> void:
	var m: OptionsMenu = _menu()
	var seen: Dictionary = {}
	for tab: String in OptionsMenu.TABS:
		for r: Dictionary in m.rows_for_tab(tab):
			assert_bool(seen.has(r["key"])).is_false()
			seen[r["key"]] = true
	assert_int(seen.size()).is_equal(SettingsStore.new(_path).keys().size())


func test_change_clamps_and_marks_changed() -> void:
	var m: OptionsMenu = _menu()
	assert_bool(m.build_row("vol_music")["changed"]).is_false()
	var stored: Variant = m.change("vol_music", 500)
	assert_int(stored).is_equal(100)
	assert_bool(m.build_row("vol_music")["changed"]).is_true()
	assert_object(m.change("no_such_key", 1)).is_null()


func test_change_is_debounced_then_flushed() -> void:
	var m: OptionsMenu = _menu()
	m.change("vol_music", 12)
	assert_bool(m.has_pending_save()).is_true()
	assert_bool(FileAccess.file_exists(_path)).is_false()
	m.flush_save()
	assert_bool(m.has_pending_save()).is_false()
	var reloaded := SettingsStore.new(_path)
	reloaded.load_file()
	assert_int(reloaded.get_value("vol_music")).is_equal(12)


func test_reset_tab_only_touches_that_tab() -> void:
	var m: OptionsMenu = _menu()
	m.change("vol_music", 5)
	m.change("edge_scroll", false)
	m.reset_tab("audio")
	var s: SettingsStore = SettingsStore.new(_path)
	assert_int(m.build_row("vol_music")["value"]).is_equal(int(s.get_default("vol_music")))
	assert_bool(m.build_row("edge_scroll")["value"]).is_false()


func test_back_emits_closed_and_saves_pending() -> void:
	var m: OptionsMenu = _menu()
	var counter: Array[int] = [0]
	m.closed.connect(func() -> void: counter[0] += 1)
	m.change("show_fps", true)
	m.back()
	assert_int(counter[0]).is_equal(1)
	assert_bool(FileAccess.file_exists(_path)).is_true()


func test_hidden_on_web_rows_are_skipped_only_on_web() -> void:
	var m: OptionsMenu = _menu(true)
	var store: SettingsStore = SettingsStore.new(_path)
	# No window-mode key exists in the schema yet; the rule keys off "hidden_on" in the schema entry.
	assert_bool(store.keys().has("window_mode")).is_false()
	assert_bool(m.is_web()).is_true()
	assert_int(m.rows_for_tab("display").size()).is_equal(3)


func test_tab_switch_and_controls_note() -> void:
	var m: OptionsMenu = _menu()
	m.show_tab("controls")
	assert_str(m.current_tab()).is_equal("controls")
	assert_int(m.rows_for_tab("controls").size()).is_equal(0)
	m.show_tab("bogus")
	assert_str(m.current_tab()).is_equal("controls")


func test_format_value() -> void:
	assert_str(OptionsMenu.format_value("%d%%", 150)).is_equal("150%")


func test_uses_shared_theme() -> void:
	var m: OptionsMenu = _menu()
	assert_bool(m.theme != null).is_true()
	assert_bool(m.theme.has_stylebox("panel", ThemeBuilder.VARIATION_CARD)).is_true()


func test_controls_tab_lists_every_action_with_default_keys() -> void:
	var m: OptionsMenu = _menu()
	m.show_tab("controls")
	var rows: Array[Dictionary] = m.control_rows()
	assert_int(rows.size()).is_equal(InputActions.ids().size())
	assert_str(rows[0]["id"]).is_equal("cam_up")
	var quick: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r["id"] == &"quick_save")[0]
	assert_str(quick["primary_text"]).is_equal("F5")
	assert_str(quick["secondary_text"]).is_equal("Unbound")
	assert_bool(quick["changed"]).is_false()


func test_controls_capture_binds_a_free_key_and_resets() -> void:
	var m: OptionsMenu = _menu()
	m.show_tab("controls")
	assert_bool(m.begin_capture(&"quick_save", 0)).is_true()
	assert_bool(m.submit_binding(KEY_F6)).is_true()
	assert_bool(m.is_capturing()).is_false()
	assert_bool(m.has_pending_save()).is_true()
	assert_bool(m.control_rows().filter(func(r: Dictionary) -> bool: return r["id"] == &"quick_save")[0]["changed"]).is_true()
	m.reset_control(&"quick_save")
	assert_bool(m.control_rows().filter(func(r: Dictionary) -> bool: return r["id"] == &"quick_save")[0]["changed"]).is_false()


func test_controls_conflict_warns_then_swaps_or_cancels() -> void:
	var m: OptionsMenu = _menu()
	m.show_tab("controls")
	m.begin_capture(&"quick_save", 0)
	assert_bool(m.submit_binding(KEY_F9)).is_false()
	assert_str(String(m.pending_conflict())).is_equal("quick_load")
	m.resolve_conflict(false)
	assert_str(String(m.pending_conflict())).is_equal("")
	assert_bool(m.is_capturing()).is_false()
	m.begin_capture(&"quick_save", 0)
	m.submit_binding(KEY_F9)
	m.resolve_conflict(true)
	var rows: Array[Dictionary] = m.control_rows()
	assert_str(rows.filter(func(r: Dictionary) -> bool: return r["id"] == &"quick_save")[0]["primary_text"]).is_equal("F9")
	assert_str(rows.filter(func(r: Dictionary) -> bool: return r["id"] == &"quick_load")[0]["primary_text"]).is_equal("F5")


func test_controls_esc_cancels_capture_and_reset_all_restores() -> void:
	var m: OptionsMenu = _menu()
	m.show_tab("controls")
	m.begin_capture(&"show_help", 0)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	m._input(esc)
	assert_bool(m.is_capturing()).is_false()
	m.begin_capture(&"show_help", 0)
	m.submit_binding(KEY_H)
	m.reset_tab("controls")
	assert_bool(m.control_rows().filter(func(r: Dictionary) -> bool: return r["changed"]).is_empty()).is_true()
