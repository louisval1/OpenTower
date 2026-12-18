extends Node
## Standalone capture scene for menu screenshots (does not touch src/main.gd).
## Usage: godot --path . res://tools/ui_evidence/ui_evidence.tscn -- --options-audio | --options-controls | --options-conflict | --load-list

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--main-menu"):
		var mm: MainMenu = load("res://src/ui/menu/main_menu.tscn").instantiate()
		layer.add_child(mm)
		print("[evidence] main menu")
	elif args.has("--options-display"):
		var store := SettingsStore.new("user://evidence_settings.cfg")
		var m := OptionsMenu.new()
		m.setup(store)
		m.apply_live = false
		m.free_on_close = false
		layer.add_child(m)
		m.show_tab("display")
		print("[evidence] options display")
	elif args.has("--options-audio"):
		var store := SettingsStore.new("user://evidence_settings.cfg")
		store.set_value("vol_music", 35)
		store.set_value("vol_ambience", 85)
		var m := OptionsMenu.new()
		m.setup(store)
		m.apply_live = false
		m.free_on_close = false
		layer.add_child(m)
		m.show_tab("audio")
		print("[evidence] options audio")
	elif args.has("--options-controls") or args.has("--options-conflict"):
		var store := SettingsStore.new("user://evidence_settings.cfg")
		InputActions.set_binding(store, &"cam_left", 1, KEY_Q)
		InputActions.set_binding(store, &"speed_pause", 1, KEY_P)
		var m := OptionsMenu.new()
		m.setup(store)
		m.apply_live = false
		m.free_on_close = false
		layer.add_child(m)
		m.show_tab("controls")
		if args.has("--options-conflict"):
			m.begin_capture(&"cam_down", 0)
			m.submit_binding(KEY_W)
		print("[evidence] options controls")
	else:
		var dir := "user://evidence_saves"
		DirAccess.make_dir_recursive_absolute(dir)
		for f_name: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f_name)
		var ss := SaveSystem.new()
		ss.base_dir = dir
		var now := 1797500000
		ss.time_provider = func() -> int: return now
		ss.register_section("tower", EvidenceSection.new())
		var img := Image.create(160, 90, false, Image.FORMAT_RGB8)
		img.fill(Color("#5B5A9A"))
		for x in range(40, 100):
			for y in range(10, 90):
				img.set_pixel(x, y, Color("#D8C3B0"))
		ss.thumbnail_provider = func() -> String: return SaveSystem.encode_thumbnail(img)
		var sums := [
			{"tier": 2, "population": 412, "funds": 183500, "date": "Year 1, Day 41"},
			{"tier": 1, "population": 96, "funds": 21400, "date": "Year 1, Day 9"},
			{"tier": 3, "population": 1250, "funds": 1204000, "date": "Year 3, Day 70"},
		]
		var names := ["Sunrise Tower", "First Steps", "Autosave"]
		var ids := ["slot_1", "slot_2", "auto_1"]
		for i in 3:
			var s: Dictionary = sums[i]
			ss.summary_provider = func() -> Dictionary: return s
			now = 1797500000 - i * 86400 * 3
			ss.tower_name = names[i]
			ss.save_to_slot(ids[i]) if i < 2 else ss.autosave()
		var f := FileAccess.open(dir + "/slot_9.json", FileAccess.WRITE)
		f.store_string("{ broken")
		f.close()
		f = FileAccess.open(dir + "/slot_8.json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"save_version": 99, "state": {}}))
		f.close()
		var m := SaveLoadMenu.new()
		m.setup(ss, SaveLoadMenu.Mode.LOAD)
		m.free_on_close = false
		layer.add_child(m)
		print("[evidence] load list")


class EvidenceSection extends RefCounted:
	func to_dict() -> Dictionary:
		return {}

	func load_dict(_d: Dictionary) -> bool:
		return true
