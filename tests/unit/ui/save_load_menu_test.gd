extends GdUnitTestSuite
## SaveLoadMenu: row models, list states, selection, signals, rename and delete.
## Story type: UI logic (BLOCKING). Uses a temp saves folder.

const E := SaveSystem.Result

class Section extends RefCounted:
	func to_dict() -> Dictionary:
		return {}

	func load_dict(_d: Dictionary) -> bool:
		return true


var _dir: String = ""
var _ss: SaveSystem
var _clock: int = 0


func before_test() -> void:
	_dir = "user://test_menu_saves_%d" % Time.get_ticks_usec()
	_clock = 1000
	_ss = SaveSystem.new()
	_ss.base_dir = _dir
	_ss.register_section("tower", Section.new())
	_ss.time_provider = func() -> int: return _clock


func after_test() -> void:
	var d := DirAccess.open(_dir)
	if d != null:
		for f: String in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(_dir)


func _menu(mode: SaveLoadMenu.Mode = SaveLoadMenu.Mode.LOAD) -> SaveLoadMenu:
	var m := SaveLoadMenu.new()
	m.setup(_ss, mode)
	m.free_on_close = false
	add_child(m)
	auto_free(m)
	return m


func _write_raw(id: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	var f := FileAccess.open(_dir + "/" + id + ".json", FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _save(id: String, name: String) -> void:
	_clock += 10
	_ss.tower_name = name
	assert_int(_ss.save_to_slot(id)).is_equal(E.OK)


func test_empty_list_state() -> void:
	var m := _menu()
	assert_bool(m.is_empty_list()).is_true()
	assert_int(m.row_count()).is_equal(0)
	assert_bool(m.request_load()).is_false()


func test_rows_newest_first_and_selection_defaults_to_first() -> void:
	_save("slot_1", "Old")
	_save("slot_2", "New")
	var m := _menu()
	assert_int(m.row_count()).is_equal(2)
	assert_str(m.selected_slot()).is_equal("slot_2")


func test_row_model_ok_auto_too_new_unreadable() -> void:
	_save("slot_1", "Sunrise")
	_ss.autosave_slots = 3
	_ss.autosave()
	_write_raw("slot_5", "{ broken")
	_write_raw("slot_6", JSON.stringify({"save_version": 99, "state": {}}))
	var by_id: Dictionary = {}
	for r: Dictionary in _ss.list_saves():
		by_id[r["slot_id"]] = SaveLoadMenu.row_model(r)
	assert_int(by_id["slot_1"]["state"]).is_equal(SaveLoadMenu.RowState.OK)
	assert_bool(by_id["slot_1"]["loadable"]).is_true()
	assert_bool(by_id["auto_1"]["is_auto"]).is_true()
	assert_int(by_id["slot_5"]["state"]).is_equal(SaveLoadMenu.RowState.UNREADABLE)
	assert_str(by_id["slot_5"]["note"]).is_equal("Cannot be read")
	assert_bool(by_id["slot_5"]["loadable"]).is_false()
	assert_int(by_id["slot_6"]["state"]).is_equal(SaveLoadMenu.RowState.TOO_NEW)
	assert_bool(by_id["slot_6"]["loadable"]).is_false()


func test_load_refused_for_disabled_rows_and_emits_for_good_ones() -> void:
	_save("slot_1", "Good")
	_write_raw("slot_6", JSON.stringify({"save_version": 99, "state": {}}))
	var m := _menu()
	var got: Array[String] = []
	m.load_requested.connect(func(id: String) -> void: got.append(id))
	m.select_slot("slot_6")
	assert_bool(m.request_load()).is_false()
	m.select_slot("slot_1")
	assert_bool(m.request_load()).is_true()
	assert_array(got).contains_exactly(["slot_1"])


func test_save_mode_new_slot_picks_free_id_and_clamps_name() -> void:
	_save("slot_1", "A")
	_save("slot_3", "C")
	var m := _menu(SaveLoadMenu.Mode.SAVE)
	var got: Array = []
	m.save_requested.connect(func(id: String, nm: String) -> void: got.append([id, nm]))
	assert_str(m.request_save_new("   ")).is_equal("")
	var long_name: String = "x".repeat(80)
	assert_str(m.request_save_new(long_name)).is_equal("slot_2")
	assert_int(got.size()).is_equal(1)
	assert_int((got[0][1] as String).length()).is_equal(SaveSystem.MAX_NAME_LEN)


func test_save_mode_overwrite_not_allowed_on_autosave_and_not_in_load_mode() -> void:
	_save("slot_1", "A")
	_ss.autosave()
	var m := _menu(SaveLoadMenu.Mode.SAVE)
	m.select_slot("auto_1")
	assert_bool(m.can_overwrite()).is_false()
	m.select_slot("slot_1")
	assert_bool(m.can_overwrite()).is_true()
	var got: Array[String] = []
	m.save_requested.connect(func(id: String, _n: String) -> void: got.append(id))
	assert_bool(m.request_save_selected()).is_true()
	assert_array(got).contains_exactly(["slot_1"])
	assert_bool(_menu(SaveLoadMenu.Mode.LOAD).can_overwrite()).is_false()


func test_rename_updates_the_row() -> void:
	_save("slot_1", "Before")
	var m := _menu()
	assert_bool(m.rename_selected("  After  ")).is_true()
	assert_str(m.selected_model()["title"]).is_equal("After")
	assert_bool(m.rename_selected("")).is_false()


func test_delete_needs_confirmation_and_removes_row() -> void:
	_save("slot_1", "Doomed")
	_save("slot_2", "Keeper")
	var m := _menu()
	m.select_slot("slot_1")
	m.ask_delete()
	assert_bool(m.is_dialog_open()).is_true()
	m.cancel_dialog()
	assert_int(m.row_count()).is_equal(2)
	assert_bool(m.delete_selected()).is_true()
	assert_int(m.row_count()).is_equal(1)
	assert_str(m.rows()[0]["slot_id"]).is_equal("slot_2")


func test_unreadable_row_can_be_deleted_but_not_renamed() -> void:
	_write_raw("slot_5", "{ broken")
	var m := _menu()
	assert_str(m.selected_slot()).is_equal("slot_5")
	assert_bool(m.rename_selected("x")).is_false()
	assert_bool(m.delete_selected()).is_true()
	assert_bool(m.is_empty_list()).is_true()


func test_close_emits_signal() -> void:
	var m := _menu()
	var n: Array[int] = [0]
	m.closed.connect(func() -> void: n[0] += 1)
	m.close()
	assert_int(n[0]).is_equal(1)


func test_helpers() -> void:
	assert_str(SaveLoadMenu.format_saved_at(0)).is_equal("")
	assert_str(SaveLoadMenu.format_saved_at(86400 + 3600 * 5 + 60 * 7)).is_equal("1970-01-02 05:07")
	assert_object(SaveLoadMenu.thumbnail_texture("")).is_null()
	assert_object(SaveLoadMenu.thumbnail_texture("!!notbase64")).is_null()
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	assert_object(SaveLoadMenu.thumbnail_texture(SaveSystem.encode_thumbnail(img))).is_not_null()
