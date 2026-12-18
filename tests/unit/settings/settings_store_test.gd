extends GdUnitTestSuite
## SettingsStore: schema defaults, clamping, persistence, reset, derived values.
## Story type: Logic (BLOCKING). Uses a temp config path, never the real user://settings.cfg.

var _path: String = ""


func before_test() -> void:
	_path = "user://test_settings_%d.cfg" % Time.get_ticks_usec()


func after_test() -> void:
	for p: String in [_path, _path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _make() -> SettingsStore:
	return SettingsStore.new(_path)


func test_defaults_come_from_schema() -> void:
	var s: SettingsStore = _make()
	assert_int(s.get_value("autosave_interval")).is_equal(1)
	assert_int(s.get_value("autosave_slots")).is_equal(3)
	assert_int(s.get_value("ui_scale")).is_equal(0)
	assert_bool(s.get_value("edge_scroll")).is_true()
	assert_bool(s.get_value("high_contrast")).is_false()
	assert_str(s.get_value("speed_preset")).is_equal("standard")
	for key: String in s.keys():
		assert_that(s.get_value(key)).is_equal(s.get_default(key))


func test_unknown_key_is_rejected() -> void:
	var s: SettingsStore = _make()
	assert_bool(s.set_value("nope", 1)).is_false()
	assert_that(s.get_value("nope")).is_null()


func test_int_values_clamp_and_snap() -> void:
	var s: SettingsStore = _make()
	s.set_value("vol_music", 250)
	assert_int(s.get_value("vol_music")).is_equal(100)
	s.set_value("vol_music", -5)
	assert_int(s.get_value("vol_music")).is_equal(0)
	s.set_value("autosave_slots", 9)
	assert_int(s.get_value("autosave_slots")).is_equal(5)
	s.set_value("ui_scale", 130)
	assert_int(s.get_value("ui_scale")).is_equal(125)
	s.set_value("ui_scale", 10)
	assert_int(s.get_value("ui_scale")).is_equal(75)
	s.set_value("ui_scale", 999)
	assert_int(s.get_value("ui_scale")).is_equal(200)
	s.set_value("ui_scale", 0)
	assert_int(s.get_value("ui_scale")).is_equal(0)  # Auto


func test_enum_and_bool_reject_bad_values() -> void:
	var s: SettingsStore = _make()
	s.set_value("speed_preset", "warp")
	assert_str(s.get_value("speed_preset")).is_equal("standard")
	s.set_value("colorblind_palette", 7)
	assert_int(s.get_value("colorblind_palette")).is_equal(0)
	s.set_value("colorblind_palette", 2)
	assert_int(s.get_value("colorblind_palette")).is_equal(2)
	s.set_value("reduce_motion", "yes")
	assert_bool(s.get_value("reduce_motion")).is_false()


func test_changed_signal_fires_only_on_change() -> void:
	var s: SettingsStore = _make()
	var seen: Array[String] = []
	s.changed.connect(func(key: String, _v: Variant) -> void: seen.append(key))
	s.set_value("show_fps", true)
	s.set_value("show_fps", true)
	assert_array(seen).contains_exactly(["show_fps"])


func test_persist_and_reload() -> void:
	var s: SettingsStore = _make()
	s.set_value("vol_music", 33)
	s.set_value("ui_scale", 150)
	s.set_value("colorblind_palette", 3)
	s.set_value("speed_preset", "fast")
	s.set_value("mute_unfocused", false)
	assert_int(s.save_file()).is_equal(OK)
	var t: SettingsStore = _make()
	assert_int(t.load_file()).is_equal(OK)
	assert_int(t.get_value("vol_music")).is_equal(33)
	assert_int(t.get_value("ui_scale")).is_equal(150)
	assert_int(t.get_value("colorblind_palette")).is_equal(3)
	assert_str(t.get_value("speed_preset")).is_equal("fast")
	assert_bool(t.get_value("mute_unfocused")).is_false()
	assert_bool(FileAccess.file_exists(_path + ".tmp")).is_false()


func test_load_clamps_and_ignores_unknown_keys() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "vol_master", 4000)
	cfg.set_value("settings", "autosave_slots", 0)
	cfg.set_value("settings", "speed_preset", "bogus")
	cfg.set_value("settings", "mystery_key", 5)
	cfg.set_value("meta", "settings_version", 99)
	cfg.save(_path)
	var s: SettingsStore = _make()
	assert_int(s.load_file()).is_equal(OK)
	assert_int(s.get_value("vol_master")).is_equal(100)
	assert_int(s.get_value("autosave_slots")).is_equal(1)
	assert_str(s.get_value("speed_preset")).is_equal("standard")
	assert_that(s.get_value("mystery_key")).is_null()
	assert_array(s.keys()).not_contains(["mystery_key"])


func test_missing_file_keeps_defaults_and_corrupt_file_reports_error() -> void:
	var s: SettingsStore = _make()
	assert_int(s.load_file()).is_equal(OK)
	var f := FileAccess.open(_path, FileAccess.WRITE)
	f.store_string("[[[ not a config")
	f.close()
	s.set_value("vol_music", 5)
	assert_int(s.load_file()).is_not_equal(OK)
	assert_int(s.get_value("vol_music")).is_equal(s.get_default("vol_music"))


func test_reset_key_and_reset_all() -> void:
	var s: SettingsStore = _make()
	s.set_value("vol_music", 5)
	s.set_value("edge_scroll", false)
	s.reset_key("vol_music")
	assert_int(s.get_value("vol_music")).is_equal(s.get_default("vol_music"))
	assert_bool(s.get_value("edge_scroll")).is_false()
	s.reset_all()
	assert_bool(s.get_value("edge_scroll")).is_true()


func test_derived_values() -> void:
	var s: SettingsStore = _make()
	s.set_value("ui_scale", 150)
	assert_float(s.ui_scale_factor()).is_equal(1.5)
	s.set_value("text_size", 2)
	assert_float(s.text_scale()).is_equal(1.25)
	s.set_value("speed_preset", "fast")
	s.set_value("default_speed_step", 3)
	assert_array(s.speed_multipliers()).contains_exactly([8, 16, 16])
	assert_int(s.default_speed_multiplier()).is_equal(16)
	assert_float(s.percent_to_db(100)).is_equal(0.0)
	assert_float(s.percent_to_db(0)).is_less(-40.0)
	assert_float(s.ui_scale_factor()).is_between(0.75, 2.0)


func test_auto_ui_scale_is_within_range() -> void:
	var s: SettingsStore = _make()
	assert_float(s.ui_scale_factor()).is_between(0.75, 2.0)


func test_audio_dict_maps_sliders_to_unit_range() -> void:
	var s: SettingsStore = _make()
	s.set_value("vol_master", 50)
	s.set_value("vol_sfx", 100)
	s.set_value("vol_ui", 0)
	s.set_value("mute", true)
	var d: Dictionary = s.audio_dict()
	assert_float(d["audio.master"]).is_equal(0.5)
	assert_float(d["audio.sfx"]).is_equal(1.0)
	assert_float(d["audio.ui"]).is_equal(0.0)
	assert_float(d["audio.music"]).is_equal(float(s.get_default("vol_music")) / 100.0)
	assert_float(d["audio.ambience"]).is_equal(float(s.get_default("vol_ambience")) / 100.0)
	assert_bool(d["audio.mute"]).is_true()
	assert_bool(d["audio.mute_unfocused"]).is_true()
	assert_int(d.size()).is_equal(7)


func test_old_audio_keys_are_gone() -> void:
	var s: SettingsStore = _make()
	for k: String in ["vol_effects", "vol_lift_chimes"]:
		assert_bool(s.set_value(k, 10)).is_false()
	for k: String in ["vol_sfx", "vol_ui", "vol_ambience", "mute"]:
		assert_that(s.describe(k)).is_not_empty()
		assert_str(s.describe(k)["label"]).is_not_empty()


func test_apply_audio_without_autoload_is_safe_and_creates_no_buses() -> void:
	var s: SettingsStore = _make()
	var before: int = AudioServer.bus_count
	s.apply_audio()
	s.handle_focus(false)
	assert_int(AudioServer.bus_count).is_equal(before)
