class_name InputActions
extends RefCounted
## Registry of named gameplay input actions: data table, InputMap registration, player overrides.
##
## The table lives in `assets/data/input_actions.json` (id, label, category, default primary and
## secondary key, rebindable, physical). Overrides are stored in `SettingsStore` (`bindings`) and
## applied to the global InputMap by [method register_all]. A binding is an int: key code OR-ed with
## Godot's KEY_MASK_* modifier bits; 0 means unbound. Esc and Enter are fixed and never bindable.
## Design: design/ui/ux-spec.md section 2 (Options > Controls) and section 6.
##
## Gameplay code stays thin: [codeblock]
## if InputActions.pressed(event, &"undo"): undo()
## [/codeblock]

const TABLE_PATH := "res://assets/data/input_actions.json"
const MODIFIER_KEYS: Array[int] = [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]
const FIXED_KEYS: Array[int] = [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]

static var _table: Array[Dictionary] = []
static var _index: Dictionary = {}
static var _registered: bool = false


## Loads (or reloads) the action table. Tests may pass another path.
static func load_table(path: String = TABLE_PATH) -> void:
	_table.clear()
	_index.clear()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("InputActions: cannot read %s" % path)
		return
	for raw: Variant in (parsed as Dictionary).get("actions", []):
		if not (raw is Dictionary) or not (raw as Dictionary).has("id"):
			continue
		var d: Dictionary = raw
		var id := StringName(String(d["id"]))
		if _index.has(id):
			continue
		var info: Dictionary = {
			"id": id,
			"label": String(d.get("label", String(id).capitalize())),
			"category": String(d.get("category", "Other")),
			"rebindable": bool(d.get("rebindable", true)),
			"physical": bool(d.get("physical", false)),
			"default": [_parse_code(String(d.get("primary", ""))), _parse_code(String(d.get("secondary", "")))],
		}
		_index[id] = info
		_table.append(info)


## Action ids in table order.
static func ids() -> Array[StringName]:
	_ensure_table()
	var out: Array[StringName] = []
	for info: Dictionary in _table:
		out.append(info["id"])
	return out


## True when `id` is in the table.
static func has_action(id: StringName) -> bool:
	_ensure_table()
	return _index.has(id)


## Table entry (id, label, category, rebindable, physical, default) or an empty Dictionary.
static func info(id: StringName) -> Dictionary:
	_ensure_table()
	return (_index.get(id, {}) as Dictionary).duplicate(true)


## True when the player may change `id`.
static func is_rebindable(id: StringName) -> bool:
	_ensure_table()
	return _index.has(id) and bool((_index[id] as Dictionary)["rebindable"])


## Default [primary, secondary] codes.
static func default_pair(id: StringName) -> Array[int]:
	_ensure_table()
	var out: Array[int] = [0, 0]
	if _index.has(id):
		var d: Array = (_index[id] as Dictionary)["default"]
		out[0] = int(d[0])
		out[1] = int(d[1])
	return out


## Effective [primary, secondary] codes for `id`: the stored override, else the default.
static func pair(store: SettingsStore, id: StringName) -> Array[int]:
	var ov: Array = store.binding_override(String(id)) if store != null else []
	if ov.size() == 2:
		return [int(ov[0]), int(ov[1])]
	return default_pair(id)


## True for a code the player may bind: a real key (not a modifier alone, Esc or Enter) plus optional modifiers.
## 0 (unbound) is valid and handled by the callers.
static func is_valid_code(code: int) -> bool:
	var base: int = code & KEY_CODE_MASK
	return base > 0 and not MODIFIER_KEYS.has(base) and not FIXED_KEYS.has(base)


## A stored pair as two valid-or-zero ints, or an empty Array when it is malformed. Used by the store.
static func sanitize_pair(id: StringName, value: Variant) -> Array:
	if not is_rebindable(id) or not (value is Array) or (value as Array).size() != 2:
		return []
	var out: Array = []
	for v: Variant in value:
		if not (v is int or v is float):
			return []
		var n: int = int(v)
		out.append(n if n == 0 or is_valid_code(n) else 0)
	if out[0] != 0 and out[0] == out[1]:
		out[1] = 0
	return out


## Human text for a code ("Ctrl+Z", "W", "Unbound"). Physical actions show the key's current layout label.
static func code_text(id: StringName, code: int) -> String:
	if code == 0:
		return "Unbound"
	var base: int = code & KEY_CODE_MASK
	var mods: int = code & ~KEY_CODE_MASK
	if bool(info(id).get("physical", false)) and DisplayServer.get_name() != "headless":
		var logical: int = DisplayServer.keyboard_get_keycode_from_physical(base as Key)
		if logical != 0:
			base = logical
	var s: String = OS.get_keycode_string((base | mods) as Key)
	return s if s != "" else "Key %d" % code


## The code for a key event for action `id`, or 0 when the event is not a bindable key press
## (modifier alone, Esc, Enter, echo, release).
static func code_from_event(id: StringName, event: InputEvent) -> int:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return 0
	var physical: bool = bool(info(id).get("physical", false))
	var base: int = k.physical_keycode if physical and k.physical_keycode != 0 else k.keycode
	if base == 0:
		base = k.physical_keycode
	var code: int = base
	if k.ctrl_pressed:
		code |= KEY_MASK_CTRL
	if k.shift_pressed:
		code |= KEY_MASK_SHIFT
	if k.alt_pressed:
		code |= KEY_MASK_ALT
	if k.meta_pressed:
		code |= KEY_MASK_META
	return code if is_valid_code(code) else 0


## Id of another action that already uses `code`, or &"" when free. Ignores `id` itself.
static func find_conflict(store: SettingsStore, id: StringName, code: int) -> StringName:
	if code == 0:
		return &""
	for other: StringName in ids():
		if other != id and pair(store, other).has(code):
			return other
	return &""


## Binds `code` to slot 0 (primary) or 1 (secondary) of `id`. Returns false for unknown, fixed or
## invalid input. Does not check conflicts. If the other slot of `id` holds `code`, the slots swap.
static func set_binding(store: SettingsStore, id: StringName, slot: int, code: int) -> bool:
	if not is_rebindable(id) or slot < 0 or slot > 1 or (code != 0 and not is_valid_code(code)):
		return false
	var p: Array[int] = pair(store, id)
	if code != 0 and p[1 - slot] == code:
		p[1 - slot] = p[slot]
	p[slot] = code
	return store.set_binding_override(String(id), [p[0], p[1]])


## Binds `code` and moves any other action's use of it: that action's slot receives the code this
## slot held before. Returns false when the conflicting action is not rebindable.
static func swap_binding(store: SettingsStore, id: StringName, slot: int, code: int) -> bool:
	var other: StringName = find_conflict(store, id, code)
	if other == &"":
		return set_binding(store, id, slot, code)
	if not is_rebindable(other) or not is_rebindable(id):
		return false
	var old: int = pair(store, id)[slot]
	var op: Array[int] = pair(store, other)
	var oslot: int = op.find(code)
	op[oslot] = old
	if op[1 - oslot] == old and old != 0:
		op[1 - oslot] = 0
	if not set_binding(store, id, slot, code):
		return false
	return store.set_binding_override(String(other), [op[0], op[1]])


## Restores one action to its default keys.
static func reset_action(store: SettingsStore, id: StringName) -> void:
	store.clear_binding_override(String(id))


## Restores every action to its default keys.
static func reset_all(store: SettingsStore) -> void:
	store.clear_all_binding_overrides()


## True when `id` differs from its default.
static func is_changed(store: SettingsStore, id: StringName) -> bool:
	return pair(store, id) != default_pair(id)


## Registers every action in the InputMap (once) and applies `store`'s overrides. Safe to call again.
static func register_all(store: SettingsStore = null) -> void:
	_ensure_table()
	var s: SettingsStore = store if store != null else SettingsStore.shared()
	for id: StringName in ids():
		if not InputMap.has_action(id):
			InputMap.add_action(id)
		InputMap.action_erase_events(id)
		for code: int in pair(s, id):
			if code != 0:
				InputMap.action_add_event(id, _make_event(id, code))
	_registered = true


## Registers the actions with the shared store's bindings if nothing has yet.
static func ensure_registered() -> void:
	if not _registered:
		register_all(null)


## True when `event` is a fresh press of action `id` (modifiers must match exactly).
static func pressed(event: InputEvent, id: StringName) -> bool:
	ensure_registered()
	return event.is_action_pressed(id, false, true)


static func _ensure_table() -> void:
	if _table.is_empty():
		load_table()


static func _make_event(id: StringName, code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	var base: int = code & KEY_CODE_MASK
	if bool(info(id).get("physical", false)):
		ev.physical_keycode = base as Key
	else:
		ev.keycode = base as Key
	ev.ctrl_pressed = (code & KEY_MASK_CTRL) != 0
	ev.shift_pressed = (code & KEY_MASK_SHIFT) != 0
	ev.alt_pressed = (code & KEY_MASK_ALT) != 0
	ev.meta_pressed = (code & KEY_MASK_META) != 0
	return ev


static func _parse_code(text: String) -> int:
	if text == "":
		return 0
	return int(OS.find_keycode_from_string(text))
