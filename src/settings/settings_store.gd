class_name SettingsStore
extends RefCounted
## Player settings persisted to `user://settings.cfg` (ConfigFile), separate from tower saves.
##
## Defaults, ranges and option lists come from `assets/data/settings_schema.json`, never from
## constants here. Values are clamped on load and on set; unknown keys are ignored.
## Design: design/GDD.md section 14 (Options list in section 11).
##
## Usage:
## [codeblock]
## var s := SettingsStore.shared()
## s.load_file()
## s.changed.connect(func(key: String, value: Variant) -> void: print(key, value))
## s.set_value("vol_music", 40)
## s.apply_all(get_tree().root)
## s.save_file()
## [/codeblock]

## Emitted after a value actually changes (also for reset).
signal changed(key: String, value: Variant)

const SCHEMA_PATH := "res://assets/data/settings_schema.json"
const DEFAULT_FILE := "user://settings.cfg"
const SECTION := "settings"
const META_SECTION := "meta"

## Config file path; tests point this at a temp directory.
var path: String = DEFAULT_FILE
## Version of the schema (written to the file).
var settings_version: int = 1

var _entries: Dictionary = {}
var _buses: Dictionary = {}
var _text_scales: Array = []
var _speed_presets: Dictionary = {}
var _min_db: float = -60.0
var _auto_scale_range: Dictionary = {}
var _values: Dictionary = {}

static var _shared: SettingsStore = null


## Process-wide instance using the real `user://settings.cfg`.
static func shared() -> SettingsStore:
	if _shared == null:
		_shared = SettingsStore.new()
	return _shared


func _init(p_path: String = DEFAULT_FILE, schema_path: String = SCHEMA_PATH) -> void:
	path = p_path
	_load_schema(schema_path)
	reset_all(false)


## Current value for a key, or null when the key is unknown.
func get_value(key: String) -> Variant:
	return _values.get(key, null)


## Default value for a key, or null for unknown keys.
func get_default(key: String) -> Variant:
	if not _entries.has(key):
		return null
	return (_entries[key] as Dictionary)["default"]


## All known keys.
func keys() -> Array:
	return _entries.keys()


## Schema entry (type, default, min, max, step, options, special) for UI building; empty if unknown.
func describe(key: String) -> Dictionary:
	return (_entries.get(key, {}) as Dictionary).duplicate(true)


## Sets a value after clamping. Returns false for unknown keys. Emits `changed` only on change.
func set_value(key: String, value: Variant) -> bool:
	if not _entries.has(key):
		return false
	var v: Variant = clamp_value(key, value)
	if _values.get(key) == v and typeof(_values.get(key)) == typeof(v):
		return true
	_values[key] = v
	changed.emit(key, v)
	return true


## Restores one key to its default.
func reset_key(key: String) -> void:
	if _entries.has(key):
		set_value(key, get_default(key))


## Restores every key to its default; `notify` false suppresses `changed`.
func reset_all(notify: bool = true) -> void:
	for key: String in _entries:
		if notify:
			set_value(key, get_default(key))
		else:
			_values[key] = get_default(key)


## Clamps/snaps `value` to the schema for `key`; falls back to the default for the wrong type.
func clamp_value(key: String, value: Variant) -> Variant:
	var e: Dictionary = _entries.get(key, {})
	if e.is_empty():
		return null
	var def: Variant = e["default"]
	match String(e["type"]):
		"bool":
			return value if value is bool else def
		"int":
			if not (value is int or value is float):
				return def
			var n: int = roundi(float(value))
			if (e.get("special", []) as Array).has(n):
				return n
			var lo: int = int(e["min"])
			var hi: int = int(e["max"])
			var st: int = maxi(1, int(e.get("step", 1)))
			n = clampi(n, lo, hi)
			n = lo + roundi(float(n - lo) / float(st)) * st
			return clampi(n, lo, hi)
		"enum":
			var opts: Array = e["options"]
			if opts.has(value) and typeof(value) == typeof(opts[0]):
				return value
			if value is float and opts[0] is int and opts.has(int(value)):
				return int(value)
			return def
	return def


## Loads user settings from `path`. Missing file keeps defaults (returns OK); an unreadable
## file keeps defaults and returns the ConfigFile error.
func load_file() -> Error:
	reset_all(false)
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(path)
	if err == ERR_FILE_NOT_FOUND:
		return OK
	if err != OK:
		return err
	for key: String in cfg.get_section_keys(SECTION) if cfg.has_section(SECTION) else PackedStringArray():
		if _entries.has(key):  # unknown keys ignored
			_values[key] = clamp_value(key, cfg.get_value(SECTION, key))
	for key: String in _entries:
		changed.emit(key, _values[key])
	return OK


## Writes settings to `path` (temp file then rename).
func save_file() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value(META_SECTION, "settings_version", settings_version)
	for key: String in _entries:
		cfg.set_value(SECTION, key, _values[key])
	var tmp: String = path + ".tmp"
	var err: Error = cfg.save(tmp)
	if err != OK:
		return err
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(path)
		return DirAccess.rename_absolute(tmp, path)
	return OK


## Percent (0..100) to decibels; 0 maps to the schema's minimum (bus is muted by the caller).
func percent_to_db(percent: int) -> float:
	if percent <= 0:
		return _min_db
	return maxf(_min_db, linear_to_db(float(percent) / 100.0))


## Factor applied to UI text for the current text_size.
func text_scale() -> float:
	var i: int = clampi(int(_values["text_size"]), 0, _text_scales.size() - 1)
	return float(_text_scales[i])


## Game speed multipliers for steps 1..3 under the chosen preset.
func speed_multipliers() -> Array[int]:
	var out: Array[int] = []
	for m: Variant in _speed_presets.get(_values["speed_preset"], []):
		out.append(int(m))
	return out


## Multiplier for the default speed step chosen in Options (0 if the preset is missing).
func default_speed_multiplier() -> int:
	var m: Array[int] = speed_multipliers()
	var i: int = int(_values["default_speed_step"]) - 1
	return m[i] if i >= 0 and i < m.size() else 0


## content_scale_factor for the root window: explicit percent, or Auto from the screen scale.
func ui_scale_factor() -> float:
	var pct: int = int(_values["ui_scale"])
	if pct == 0:
		var lo: int = int(_auto_scale_range.get("min", 75))
		var hi: int = int(_auto_scale_range.get("max", 200))
		var e: Dictionary = _entries["ui_scale"]
		var st: int = int(e.get("step", 25))
		var raw: float = DisplayServer.screen_get_scale() * 100.0
		pct = clampi(lo + roundi((raw - lo) / float(st)) * st, lo, hi)
	return float(pct) / 100.0


## Applies every setting that has an engine side effect.
func apply_all(window: Window = null) -> void:
	apply_audio()
	apply_ui_scale(window)


## Creates missing buses and sets volumes (0 percent mutes). Buses route to Master.
func apply_audio() -> void:
	for key: String in _buses:
		var idx: int = ensure_bus(String(_buses[key]))
		var pct: int = int(_values[key])
		AudioServer.set_bus_volume_db(idx, percent_to_db(pct))
		AudioServer.set_bus_mute(idx, pct == 0)


## Index of the named bus, creating it (sent to Master) when missing.
func ensure_bus(bus_name: String) -> int:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		return idx
	AudioServer.add_bus()
	idx = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")
	return idx


## Sets the window content scale from ui_scale.
func apply_ui_scale(window: Window = null) -> void:
	if window != null:
		window.content_scale_factor = ui_scale_factor()


## Call from the focus notifications; mutes Master while unfocused when `mute_unfocused` is on.
func handle_focus(focused: bool) -> void:
	var idx: int = AudioServer.get_bus_index(String(_buses.get("vol_master", "Master")))
	if idx < 0:
		return
	var user_mute: bool = int(_values["vol_master"]) == 0
	AudioServer.set_bus_mute(idx, user_mute or (not focused and bool(_values["mute_unfocused"])))


func _load_schema(schema_path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(schema_path))
	if not (parsed is Dictionary):
		push_error("SettingsStore: cannot read schema %s" % schema_path)
		return
	var d: Dictionary = parsed
	settings_version = int(d.get("settings_version", 1))
	_entries = _intify(d.get("entries", {})) as Dictionary
	_buses = d.get("audio_buses", {})
	_text_scales = d.get("text_scales", [1.0])
	_speed_presets = _intify(d.get("speed_presets", {})) as Dictionary
	_min_db = float(d.get("min_volume_db", -60.0))
	_auto_scale_range = d.get("auto_ui_scale", {})


## JSON parses every number as float; turn whole floats back into ints (recursively).
static func _intify(v: Variant) -> Variant:
	if v is float and is_equal_approx(v, roundf(v)):
		return int(v)
	if v is Array:
		var a: Array = []
		for x: Variant in v:
			a.append(_intify(x))
		return a
	if v is Dictionary:
		var out: Dictionary = {}
		for k: Variant in v:
			out[k] = _intify(v[k])
		return out
	return v
