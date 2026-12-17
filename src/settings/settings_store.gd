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
## Emitted after any key binding override changes, is reset or is loaded.
signal bindings_changed

const SCHEMA_PATH := "res://assets/data/settings_schema.json"
const DEFAULT_FILE := "user://settings.cfg"
const SECTION := "settings"
const META_SECTION := "meta"
const BINDINGS_SECTION := "bindings"

## Config file path; tests point this at a temp directory.
var path: String = DEFAULT_FILE
## Version of the schema (written to the file).
var settings_version: int = 1

var _entries: Dictionary = {}
var _audio_keys: Dictionary = {}  ## setting key -> Audio settings name (master, music, ...)
var _text_scales: Array = []
var _speed_presets: Dictionary = {}
var _min_db: float = -60.0
var _auto_scale_range: Dictionary = {}
var _values: Dictionary = {}
var _bindings: Dictionary = {}  ## action id (String) -> [primary, secondary] codes; overrides only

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
	if not _bindings.is_empty():
		_bindings.clear()
		if notify:
			bindings_changed.emit()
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
	if cfg.has_section(BINDINGS_SECTION):
		for action: String in cfg.get_section_keys(BINDINGS_SECTION):
			var pair: Array = InputActions.sanitize_pair(StringName(action), cfg.get_value(BINDINGS_SECTION, action))
			if not pair.is_empty() and pair != InputActions.default_pair(StringName(action)):
				_bindings[action] = pair
	for key: String in _entries:
		changed.emit(key, _values[key])
	bindings_changed.emit()
	return OK


## Writes settings to `path` (temp file then rename).
func save_file() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value(META_SECTION, "settings_version", settings_version)
	for key: String in _entries:
		cfg.set_value(SECTION, key, _values[key])
	for action: String in _bindings:
		cfg.set_value(BINDINGS_SECTION, action, _bindings[action])
	var tmp: String = path + ".tmp"
	var err: Error = cfg.save(tmp)
	if err != OK:
		return err
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(path)
		return DirAccess.rename_absolute(tmp, path)
	return OK


## Key binding override for `action` as [primary, secondary], or an empty Array for the default.
func binding_override(action: String) -> Array:
	return (_bindings.get(action, []) as Array).duplicate()


## All overrides (action -> [primary, secondary]).
func binding_overrides() -> Dictionary:
	return _bindings.duplicate(true)


## Stores an override after validation (unknown, fixed or malformed input returns false). A pair equal
## to the default removes the override. Emits `bindings_changed` on change.
func set_binding_override(action: String, pair: Array) -> bool:
	var clean: Array = InputActions.sanitize_pair(StringName(action), pair)
	if clean.is_empty():
		return false
	if clean == InputActions.default_pair(StringName(action)):
		clear_binding_override(action)
		return true
	if _bindings.get(action, []) != clean:
		_bindings[action] = clean
		bindings_changed.emit()
	return true


## Drops the override for `action` (back to its default keys).
func clear_binding_override(action: String) -> void:
	if _bindings.erase(action):
		bindings_changed.emit()


## Drops every key binding override.
func clear_all_binding_overrides() -> void:
	if not _bindings.is_empty():
		_bindings.clear()
		bindings_changed.emit()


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
	if pct == 0 and OS.has_feature("web"):
		# The stretch already covers devicePixelRatio there; see LayoutMetrics.web_auto_factor.
		return LayoutMetrics.web_auto_factor(Vector2(DisplayServer.window_get_size()), DisplayServer.screen_get_scale())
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


## Audio settings as the `Audio.load_settings` dictionary: `audio.<name>` volumes as 0..1 plus
## `audio.mute` and `audio.mute_unfocused`.
func audio_dict() -> Dictionary:
	var out: Dictionary = {}
	for key: String in _audio_keys:
		out["audio." + String(_audio_keys[key])] = float(int(_values[key])) / 100.0
	out["audio.mute"] = bool(_values["mute"])
	out["audio.mute_unfocused"] = bool(_values["mute_unfocused"])
	return out


## Pushes the audio settings to the `Audio` autoload (which owns the buses). Does nothing when the
## autoload is missing (unit tests, headless tools).
func apply_audio() -> void:
	var audio: Node = _audio_node()
	if audio != null:
		audio.call("load_settings", audio_dict())


## Sets the window content scale from ui_scale.
func apply_ui_scale(window: Window = null) -> void:
	if window != null:
		window.content_scale_factor = ui_scale_factor()
		if OS.has_feature("web") and not window.size_changed.is_connected(_on_web_resized.bind(window)):
			window.size_changed.connect(_on_web_resized.bind(window))  # rotation changes the Auto factor


func _on_web_resized(window: Window) -> void:
	if int(_values["ui_scale"]) == 0:
		window.content_scale_factor = ui_scale_factor()


## Call from the focus notifications. The `Audio` autoload applies `audio.mute_unfocused` itself
## when it offers `set_window_focused(bool)`; otherwise this does nothing.
func handle_focus(focused: bool) -> void:
	var audio: Node = _audio_node()
	if audio != null and audio.has_method("set_window_focused"):
		audio.call("set_window_focused", focused)


## The `Audio` autoload, or null when it is not registered.
func _audio_node() -> Node:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	if loop == null or loop.root == null:
		return null
	return loop.root.get_node_or_null("Audio")


func _load_schema(schema_path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(schema_path))
	if not (parsed is Dictionary):
		push_error("SettingsStore: cannot read schema %s" % schema_path)
		return
	var d: Dictionary = parsed
	settings_version = int(d.get("settings_version", 1))
	_entries = _intify(d.get("entries", {})) as Dictionary
	_audio_keys = d.get("audio_keys", {})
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
