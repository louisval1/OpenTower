extends GdUnitTestSuite
## Audio runtime: volume mapping, mute, settings, cooldown, voice limit, event table files, buses.
## Story type: Logic (BLOCKING).


func _manager() -> AudioManager:
	var m: AudioManager = AudioManager.new()
	add_child(m)
	return auto_free(m)


func test_volume_mapping_is_default_db_plus_linear_to_db() -> void:
	assert_float(AudioMix.volume_to_db(-6.0, 0.5)).is_equal_approx(-6.0 + linear_to_db(0.5), 0.001)
	assert_float(AudioMix.volume_to_db(-6.0, 1.0)).is_equal_approx(-6.0, 0.001)


func test_zero_volume_mutes() -> void:
	assert_float(AudioMix.volume_to_db(-6.0, 0.0)).is_equal(AudioMix.MUTE_DB)
	assert_bool(AudioMix.is_silent(0.0)).is_true()
	assert_bool(AudioMix.is_silent(0.1)).is_false()


func test_bus_volume_applied_to_audio_server() -> void:
	var m := _manager()
	m.set_volume("sfx", 0.5)
	var bus: AudioEventTable.BusDef = m.table.buses["sfx"]
	var idx: int = AudioServer.get_bus_index(bus.bus_name)
	assert_float(AudioServer.get_bus_volume_db(idx)).is_equal_approx(bus.default_db + linear_to_db(0.5), 0.01)
	m.set_volume("sfx", 0.0)
	assert_bool(AudioServer.is_bus_mute(idx)).is_true()


func test_required_buses_exist() -> void:
	_manager()
	for n: String in ["Master", "Music", "Ambience", "SFX", "UI"]:
		assert_int(AudioServer.get_bus_index(n)).is_greater_equal(0)


func test_mute_rules() -> void:
	assert_bool(AudioMix.master_muted(true, false, true)).is_true()
	assert_bool(AudioMix.master_muted(false, true, false)).is_true()
	assert_bool(AudioMix.master_muted(false, true, true)).is_false()
	assert_bool(AudioMix.master_muted(false, false, false)).is_false()
	var m := _manager()
	m.set_mute(true)
	assert_bool(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))).is_true()
	m.set_mute(false)
	assert_bool(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))).is_false()


func test_settings_round_trip_and_sanitize() -> void:
	var m := _manager()
	m.load_settings({"audio.master": 0.5, "audio.music": 2.0, "audio.sfx": "bad", "audio.mute": true, "audio.mute_unfocused": false})
	var out: Dictionary = m.export_settings()
	assert_float(out["audio.master"]).is_equal(0.5)
	assert_float(out["audio.music"]).is_equal(1.0)
	assert_float(out["audio.sfx"]).is_equal(0.9)  # fallback to the data default
	assert_bool(out["audio.mute"]).is_true()
	assert_bool(out["audio.mute_unfocused"]).is_false()
	for k: String in ["audio.ambience", "audio.ui"]:
		assert_bool(out.has(k)).is_true()


func test_cooldown_blocks_repeat() -> void:
	var g := AudioVoiceGate.new()
	assert_bool(g.request("x", 1, 4, 0.5, 0.0).allowed).is_true()
	var d := g.request("x", 1, 4, 0.5, 0.2)
	assert_bool(d.allowed).is_false()
	assert_str(d.reason).is_equal("cooldown")
	assert_bool(g.request("x", 1, 4, 0.5, 0.6).allowed).is_true()


func test_voice_limit_denies_lower_priority_and_steals_equal() -> void:
	var g := AudioVoiceGate.new()
	var a := g.request("x", 2, 1, 0.0, 0.0)
	assert_bool(a.allowed).is_true()
	var low := g.request("x", 1, 1, 0.0, 1.0)
	assert_bool(low.allowed).is_false()
	assert_str(low.reason).is_equal("voice_limit")
	var same := g.request("x", 2, 1, 0.0, 2.0)
	assert_bool(same.allowed).is_true()
	assert_array(same.stolen).contains([a.handle])
	assert_int(g.active_count("x")).is_equal(1)


func test_global_voice_cap() -> void:
	var g := AudioVoiceGate.new(2)
	g.request("a", 1, 4, 0.0, 0.0)
	g.request("b", 1, 4, 0.0, 0.0)
	var d := g.request("c", 0, 4, 0.0, 0.0)
	assert_bool(d.allowed).is_false()
	assert_str(d.reason).is_equal("global_cap")


func test_event_table_files_exist() -> void:
	var t := AudioEventTable.load_from_file()
	assert_bool(t.loaded).is_true()
	assert_int(t.events.size()).is_greater(0)
	var missing: Array[String] = []
	for id: String in t.events:
		var def: AudioEventTable.EventDef = t.events[id]
		var base: String = "%s/%s/%s" % [t.audio_root, def.group, id]
		var found: bool = false
		if ResourceLoader.exists(base + ".ogg"):
			found = true
		else:
			found = ResourceLoader.exists(base + "_01.ogg")
		if not found:
			missing.append(id)
	assert_array(missing).is_empty()


func test_missing_event_never_errors() -> void:
	var m := _manager()
	assert_bool(m.play_sfx("sfx_does_not_exist")).is_false()
	assert_bool(m.play_ui("ui_does_not_exist")).is_false()
