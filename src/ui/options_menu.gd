class_name OptionsMenu
extends Control
## Full-screen Options: tabs Gameplay, Display, Audio, Controls (key rebinding), Accessibility.
## Rows are built from `SettingsStore.describe(key)` (schema in assets/data/settings_schema.json,
## optional fields: tab, label, description, format, option_labels, special_labels, hidden_on).
## Changes apply live (`set_value` then `apply_all`) and are saved to disk after a short debounce.
## Design: design/ui/ux-spec.md section 2. Never touches tower state.
##
## Open it from the main or pause menu:
## [codeblock]
## var menu := OptionsMenu.new()
## menu.closed.connect(func() -> void: print("options closed"))  # frees itself after `closed`
## some_canvas_layer.add_child(menu)
## [/codeblock]
## Optional before add_child: `menu.setup(store)` (defaults to SettingsStore.shared()).

## Emitted when the player leaves (Back button or Esc), after pending changes are saved.
signal closed

const TABS: Array[String] = ["gameplay", "display", "audio", "controls", "accessibility"]
const TAB_TITLES := {
	"gameplay": "Gameplay", "display": "Display", "audio": "Audio",
	"controls": "Controls", "accessibility": "Accessibility",
}
## Int settings with at most this many steps are drawn as a segmented choice, else a slider.
const MAX_CHOICE_STEPS := 8
const ROW_HEIGHT := 60

## Seconds to wait after the last change before writing the settings file.
var save_delay: float = 0.5
## Apply changes to the engine (audio buses, window scale) as they happen. Tests turn this off.
var apply_live: bool = true
## Free this node after emitting `closed`.
var free_on_close: bool = true
## Treat the platform as the Web build (hides window-mode rows); null = detect.
var force_web: Variant = null

var _store: SettingsStore
var _tab: String = "gameplay"
var _tab_buttons: Dictionary = {}
var _rows_box: VBoxContainer
var _heading: Label
var _reset_button: Button
var _back_button: Button
var _timer: Timer
var _dirty: bool = false
var _dots: Dictionary = {}  ## key -> Control (changed-from-default marker)
var _row_controls: Dictionary = {}  ## key -> primary focusable Control
var _row_panels: Dictionary = {}  ## key -> PanelContainer
var _row_descs: Dictionary = {}  ## key -> Label
var _built: bool = false
## Controls tab state: action being captured, its slot, and a pending conflict (other action + code).
var _cap_id: StringName = &""
var _cap_slot: int = 0
var _conflict_id: StringName = &""
var _conflict_code: int = 0
var _ctl_buttons: Dictionary = {}  ## "id:slot" -> Button
var _ctl_warn: Dictionary = {}  ## id -> PanelContainer (inline conflict warning)
var _ctl_warn_text: Dictionary = {}  ## id -> Label


## Uses `store` instead of the shared one. Call before adding to the tree.
func setup(store: SettingsStore) -> void:
	_store = store


func _ready() -> void:
	if _store == null:
		_store = SettingsStore.shared()
	MenuStrings.install()
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(flush_save)
	add_child(_timer)
	_build_shell()
	_built = true
	show_tab("gameplay")
	_focus_first.call_deferred()


func _exit_tree() -> void:
	if _dirty and _store != null:
		flush_save()


## True when the Web build rules apply.
func is_web() -> bool:
	if force_web != null:
		return bool(force_web)
	return OS.has_feature("web")


## Currently shown tab id.
func current_tab() -> String:
	return _tab


## Rows for `tab`, in schema order, skipping settings hidden on this platform.
## Each row: {key, kind ("slider"/"choice"/"check"), label, description, value, default, changed,
## min, max, step, values (Array), labels (Array[String]), format}.
func rows_for_tab(tab: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in _store.keys():
		var d: Dictionary = _store.describe(key)
		if String(d.get("tab", "gameplay")) != tab:
			continue
		if (d.get("hidden_on", []) as Array).has("web") and is_web():
			continue
		out.append(build_row(key))
	return out


## One row description for `key` from the store's schema entry.
func build_row(key: String) -> Dictionary:
	var d: Dictionary = _store.describe(key)
	var row: Dictionary = {
		"key": key,
		"label": String(d.get("label", key.capitalize().replace("_", " "))),
		"description": String(d.get("description", "")),
		"value": _store.get_value(key),
		"default": _store.get_default(key),
		"format": String(d.get("format", "%d")),
		"values": [],
		"labels": [],
	}
	row["changed"] = row["value"] != row["default"]
	match String(d.get("type", "")):
		"bool":
			row["kind"] = "check"
		"enum":
			row["kind"] = "choice"
			var opts: Array = d.get("options", [])
			var names: Array = d.get("option_labels", [])
			row["values"] = opts
			var labels: Array[String] = []
			for i: int in opts.size():
				labels.append(String(names[i]) if i < names.size() else str(opts[i]))
			row["labels"] = labels
		"int":
			var lo: int = int(d.get("min", 0))
			var hi: int = int(d.get("max", 100))
			var st: int = maxi(1, int(d.get("step", 1)))
			row["min"] = lo
			row["max"] = hi
			row["step"] = st
			var specials: Array = d.get("special", [])
			var special_names: Dictionary = d.get("special_labels", {})
			if (hi - lo) / st <= MAX_CHOICE_STEPS:
				row["kind"] = "choice"
				var vals: Array = []
				var labels: Array[String] = []
				for sv: Variant in specials:
					vals.append(int(sv))
					labels.append(String(special_names.get(str(sv), str(sv))))
				for v: int in range(lo, hi + 1, st):
					vals.append(v)
					labels.append(String(row["format"]) % v)
				row["values"] = vals
				row["labels"] = labels
			else:
				row["kind"] = "slider"
		_:
			row["kind"] = "check"
	return row


## Text for the readout beside a slider.
static func format_value(fmt: String, value: int) -> String:
	return fmt % value


## Switches the visible tab and rebuilds its rows.
func show_tab(tab: String) -> void:
	if not TABS.has(tab):
		return
	_tab = tab
	if _built:
		(_tab_buttons[tab] as Button).button_pressed = true
		_heading.text = tr(String(TAB_TITLES[tab]))
		_reset_button.text = tr("Reset %s to defaults") % tr(String(TAB_TITLES[tab]))
		cancel_capture()
		_rebuild_rows()


## Sets a setting as if the player changed it: clamps, applies live, schedules a save.
## Returns the stored (clamped) value, or null for an unknown key.
func change(key: String, value: Variant) -> Variant:
	if not _store.set_value(key, value):
		return null
	if apply_live:
		_store.apply_all(get_tree().root if is_inside_tree() else null)
	_schedule_save()
	_refresh_dot(key)
	return _store.get_value(key)


## Restores every setting on `tab` to its default (applied and saved like any change).
func reset_tab(tab: String) -> void:
	if tab == "controls":
		cancel_capture()
		InputActions.reset_all(_store)
		_apply_bindings()
		_schedule_save()
		if _built and tab == _tab:
			_rebuild_rows()
		return
	for row: Dictionary in rows_for_tab(tab):
		_store.reset_key(String(row["key"]))
	if apply_live:
		_store.apply_all(get_tree().root if is_inside_tree() else null)
	_schedule_save()
	if _built and tab == _tab:
		_rebuild_rows()
		_focus_first()


## Writes the settings file now (cancels the debounce).
func flush_save() -> void:
	if _timer != null:
		_timer.stop()
	_dirty = false
	_store.save_file()


## True while a save is waiting on the debounce.
func has_pending_save() -> bool:
	return _dirty


## Saves pending changes, emits `closed`, then frees the node when `free_on_close`.
func back() -> void:
	if _dirty:
		flush_save()
	closed.emit()
	if free_on_close:
		queue_free()


func _input(event: InputEvent) -> void:
	if _cap_id != &"" and is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			cancel_capture()
		else:
			var code: int = InputActions.code_from_event(_cap_id, event)
			if code != 0 and _conflict_id == &"":
				submit_binding(code)
		return
	if _conflict_id != &"" and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_capture()
		return
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()


func _schedule_save() -> void:
	_dirty = true
	if _timer != null and _timer.is_inside_tree():
		_timer.start(save_delay)


func _refresh_dot(key: String) -> void:
	if _dots.has(key):
		(_dots[key] as Control).visible = _store.get_value(key) != _store.get_default(key)


func _focus_first() -> void:
	var first: Variant = _row_controls.values()[0] if not _row_controls.is_empty() else null
	if first is Control and is_instance_valid(first):
		(first as Control).grab_focus()
	elif _tab_buttons.has(_tab):
		(_tab_buttons[_tab] as Button).grab_focus()


# ---------------------------------------------------------------- layout

func _build_shell() -> void:
	var dim := ColorRect.new()
	dim.color = UiStyle.dim_color()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var frame := UiStyle.frame()
	margin.add_child(frame)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	frame.add_child(outer)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	outer.add_child(body)
	body.add_child(_build_rail())
	body.add_child(_build_content())
	outer.add_child(_build_footer())


func _build_rail() -> Control:
	var rail := VBoxContainer.new()
	rail.custom_minimum_size = Vector2(250, 0)
	rail.add_theme_constant_override("separation", 6)
	var title := UiStyle.title(tr("Options"), 32)
	rail.add_child(title)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	rail.add_child(spacer)
	var group := ButtonGroup.new()
	for tab: String in TABS:
		var b := Button.new()
		b.text = tr(String(TAB_TITLES[tab]))
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 46)
		UiStyle.style_button(b, "tab")
		b.pressed.connect(show_tab.bind(tab))
		rail.add_child(b)
		_tab_buttons[tab] = b
	return rail


func _build_content() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	col.add_child(head)
	_heading = UiStyle.title("", 26)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_heading)
	head.add_child(UiStyle.label(tr("Changes apply immediately. A dot marks a changed setting."), ThemeBuilder.TEXT_DIM, 14))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel", UiStyle.plate_box())
	scroll.add_child(plate)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 0)
	plate.add_child(_rows_box)
	col.add_child(UiStyle.label(tr("Up / Down moves between rows. Left / Right changes the value. Esc goes back."),
			ThemeBuilder.TEXT_DIM, 13))
	return col


func _build_footer() -> Control:
	var bar := HBoxContainer.new()
	_reset_button = Button.new()
	UiStyle.style_button(_reset_button, "danger")
	_reset_button.pressed.connect(func() -> void: reset_tab(_tab))
	bar.add_child(_reset_button)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	_back_button = Button.new()
	_back_button.text = tr("Back")
	_back_button.custom_minimum_size = Vector2(160, 44)
	UiStyle.style_button(_back_button, "primary")
	_back_button.pressed.connect(back)
	bar.add_child(_back_button)
	return bar


func _rebuild_rows() -> void:
	for c: Node in _rows_box.get_children():
		_rows_box.remove_child(c)
		c.free()
	_dots.clear()
	_row_controls.clear()
	_row_panels.clear()
	_row_descs.clear()
	_ctl_buttons.clear()
	_ctl_warn.clear()
	_ctl_warn_text.clear()
	if _tab == "controls":
		_build_controls_rows()
		return
	for row: Dictionary in rows_for_tab(_tab):
		_add_row(row)


func _add_row(row: Dictionary) -> void:
	var key: String = row["key"]
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	panel.add_theme_stylebox_override("panel", _row_box(false))
	_rows_box.add_child(panel)
	_row_panels[key] = panel
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	panel.add_child(h)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(380, 0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(left)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	left.add_child(name_row)
	name_row.add_child(UiStyle.label(tr(String(row["label"])), UiStyle.INK, 18))
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.SELECT, UiStyle.BRASS_LO, 1, 5, 0))
	dot.tooltip_text = tr("Changed from default")
	dot.visible = bool(row["changed"])
	name_row.add_child(dot)
	_dots[key] = dot
	var desc := UiStyle.label(tr(String(row["description"])), UiStyle.MUTED_INK, 13)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.visible = false
	left.add_child(desc)
	_row_descs[key] = desc
	var holder := HBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.alignment = BoxContainer.ALIGNMENT_BEGIN
	h.add_child(holder)
	var primary: Control
	match String(row["kind"]):
		"slider":
			primary = _make_slider(row, holder)
		"choice":
			primary = _make_choice(row, holder)
		_:
			primary = _make_check(row, holder)
	_row_controls[key] = primary
	var show_desc := func() -> void: _set_row_focus(key, true)
	var hide_desc := func() -> void: _set_row_focus(key, false)
	var targets: Array[Control] = []
	_collect_focusables(holder, targets)
	for t: Control in targets:
		t.focus_entered.connect(show_desc)
		t.focus_exited.connect(hide_desc)
	panel.mouse_entered.connect(show_desc)
	panel.mouse_exited.connect(func() -> void:
		for t: Control in targets:
			if is_instance_valid(t) and t.has_focus():
				return
		hide_desc.call())
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", UiStyle.box(UiStyle.CREAM_SHADE, Color(0, 0, 0, 0), 0, 0, 0))
	sep.add_theme_constant_override("separation", 1)
	_rows_box.add_child(sep)


func _row_box(lit: bool) -> StyleBoxFlat:
	var sb := UiStyle.box(Color("#EBD9AC") if lit else Color(0, 0, 0, 0), UiStyle.BRASS, 0, 0, 10)
	if lit:
		sb.border_width_left = 4
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _set_row_focus(key: String, on: bool) -> void:
	if not _row_panels.has(key) or not is_instance_valid(_row_panels[key]):
		return
	(_row_panels[key] as PanelContainer).add_theme_stylebox_override("panel", _row_box(on))
	var d: Label = _row_descs[key]
	d.visible = on and d.text != ""


func _make_slider(row: Dictionary, holder: HBoxContainer) -> Control:
	var key: String = row["key"]
	var s := HSlider.new()
	s.min_value = int(row["min"])
	s.max_value = int(row["max"])
	s.step = int(row["step"])
	s.set_value_no_signal(float(row["value"]))
	s.custom_minimum_size = Vector2(320, 32)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_ALL
	UiStyle.style_slider(s)
	holder.add_child(s)
	var readout := UiStyle.label(format_value(String(row["format"]), int(row["value"])), UiStyle.INK, 18)
	readout.custom_minimum_size = Vector2(56, 0)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	holder.add_child(readout)
	var fmt: String = row["format"]
	s.value_changed.connect(func(v: float) -> void:
		var stored: Variant = change(key, int(v))
		if stored != null:
			readout.text = format_value(fmt, int(stored)))
	return s


func _make_check(row: Dictionary, holder: HBoxContainer) -> Control:
	var key: String = row["key"]
	var c := Button.new()
	c.toggle_mode = true
	c.custom_minimum_size = Vector2(84, 36)
	UiStyle.style_button(c, "segment")
	c.set_pressed_no_signal(bool(row["value"]))
	c.text = tr("On") if c.button_pressed else tr("Off")
	c.toggled.connect(func(on: bool) -> void:
		change(key, on)
		c.text = tr("On") if on else tr("Off"))
	holder.add_child(c)
	return c


## Segmented control. Only the selected segment is keyboard-focusable; Left/Right on it selects
## the neighbour and moves focus with it.
func _make_choice(row: Dictionary, holder: HBoxContainer) -> Control:
	var key: String = row["key"]
	var values: Array = row["values"]
	var labels: Array = row["labels"]
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 2)
	holder.add_child(bar)
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	var current: int = values.find(row["value"])
	for i: int in values.size():
		var b := Button.new()
		b.text = tr(String(labels[i]))
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(0, 36)
		UiStyle.style_button(b, "segment")
		b.button_pressed = i == current
		b.focus_mode = Control.FOCUS_ALL if i == current else Control.FOCUS_CLICK
		bar.add_child(b)
		buttons.append(b)
	for i: int in buttons.size():
		var b: Button = buttons[i]
		b.pressed.connect(func() -> void:
			change(key, values[i])
			for j: int in buttons.size():
				buttons[j].focus_mode = Control.FOCUS_ALL if j == i else Control.FOCUS_CLICK)
		b.gui_input.connect(func(ev: InputEvent) -> void:
			var step: int = 0
			if ev.is_action_pressed("ui_left"):
				step = -1
			elif ev.is_action_pressed("ui_right"):
				step = 1
			if step == 0:
				return
			var j: int = clampi(i + step, 0, buttons.size() - 1)
			b.accept_event()
			if j != i:
				buttons[j].button_pressed = true
				buttons[j].pressed.emit()
				buttons[j].grab_focus())
	return buttons[maxi(current, 0)] if not buttons.is_empty() else bar


func _collect_focusables(node: Node, out: Array[Control]) -> void:
	for c: Node in node.get_children():
		if c is Control and (c as Control).focus_mode != Control.FOCUS_NONE:
			out.append(c)
		_collect_focusables(c, out)


# ---------------------------------------------------------------- controls tab (key rebinding)

## Rebind table rows in registry order: {id, label, category, primary, secondary (codes),
## primary_text, secondary_text, changed, rebindable}.
func control_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in InputActions.ids():
		var p: Array[int] = InputActions.pair(_store, id)
		var inf: Dictionary = InputActions.info(id)
		out.append({
			"id": id, "label": inf["label"], "category": inf["category"],
			"primary": p[0], "secondary": p[1],
			"primary_text": InputActions.code_text(id, p[0]),
			"secondary_text": InputActions.code_text(id, p[1]),
			"changed": InputActions.is_changed(_store, id),
			"rebindable": inf["rebindable"],
		})
	return out


## Starts listening for a key for `slot` (0 primary, 1 secondary) of action `id`.
func begin_capture(id: StringName, slot: int) -> bool:
	if not InputActions.is_rebindable(id) or slot < 0 or slot > 1:
		return false
	cancel_capture()
	_cap_id = id
	_cap_slot = slot
	_refresh_capture_ui()
	return true


## True while waiting for a key press.
func is_capturing() -> bool:
	return _cap_id != &""


## Action whose binding clashes with the captured key (shown as "Already used by ..."), or &"".
func pending_conflict() -> StringName:
	return _conflict_id


## Leaves capture or conflict state without changing any binding (Esc).
func cancel_capture() -> void:
	_cap_id = &""
	_conflict_id = &""
	_conflict_code = 0
	if _built and _tab == "controls":
		_refresh_capture_ui()


## Offers `code` for the action being captured. Binds it when free; otherwise enters the conflict
## state (`pending_conflict`) and returns false until [method resolve_conflict].
func submit_binding(code: int) -> bool:
	if _cap_id == &"":
		return false
	var other: StringName = InputActions.find_conflict(_store, _cap_id, code)
	if other != &"":
		_conflict_id = other
		_conflict_code = code
		_refresh_capture_ui()
		return false
	InputActions.set_binding(_store, _cap_id, _cap_slot, code)
	_finish_binding()
	return true


## Answers the conflict warning: swap the two actions' keys, or cancel.
func resolve_conflict(swap: bool) -> void:
	if _conflict_id == &"":
		return
	if swap and InputActions.swap_binding(_store, _cap_id, _cap_slot, _conflict_code):
		_finish_binding()
	else:
		cancel_capture()


## Resets one action to its default keys.
func reset_control(id: StringName) -> void:
	cancel_capture()
	InputActions.reset_action(_store, id)
	_finish_binding()


func _finish_binding() -> void:
	_cap_id = &""
	_conflict_id = &""
	_conflict_code = 0
	_apply_bindings()
	_schedule_save()
	if _built and _tab == "controls":
		_rebuild_rows()


func _apply_bindings() -> void:
	if apply_live:
		InputActions.register_all(_store)


func _build_controls_rows() -> void:
	var note := UiStyle.label(tr("Click a key, then press the new key. Esc cancels. Esc and Enter are fixed."),
			UiStyle.MUTED_INK, 14)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var note_pad := MarginContainer.new()
	for side: String in ["left", "top", "bottom"]:
		note_pad.add_theme_constant_override("margin_" + side, 8)
	note_pad.add_child(note)
	_rows_box.add_child(note_pad)
	var category: String = ""
	for row: Dictionary in control_rows():
		if String(row["category"]) != category:
			category = String(row["category"])
			var head := UiStyle.label(tr(category), UiStyle.INK, 16)
			head.add_theme_constant_override("line_spacing", 0)
			var pad := MarginContainer.new()
			pad.add_theme_constant_override("margin_top", 10)
			pad.add_theme_constant_override("margin_left", 10)
			pad.add_child(head)
			_rows_box.add_child(pad)
		_add_control_row(row)


func _add_control_row(row: Dictionary) -> void:
	var id: StringName = row["id"]
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _row_box(false))
	_rows_box.add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	col.add_child(h)
	var name_row := HBoxContainer.new()
	name_row.custom_minimum_size = Vector2(300, 0)
	name_row.add_theme_constant_override("separation", 8)
	h.add_child(name_row)
	name_row.add_child(UiStyle.label(tr(String(row["label"])), UiStyle.INK, 18))
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.SELECT, UiStyle.BRASS_LO, 1, 5, 0))
	dot.tooltip_text = tr("Changed from default")
	dot.visible = bool(row["changed"])
	name_row.add_child(dot)
	for slot: int in 2:
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 36)
		UiStyle.style_button(b, "segment")
		b.text = tr(String(row["primary_text" if slot == 0 else "secondary_text"]))
		b.toggle_mode = true
		b.disabled = not bool(row["rebindable"])
		b.pressed.connect(begin_capture.bind(id, slot))
		h.add_child(b)
		_ctl_buttons["%s:%d" % [id, slot]] = b
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	var reset := Button.new()
	reset.text = tr("Reset")
	reset.custom_minimum_size = Vector2(80, 36)
	UiStyle.style_button(reset, "segment")
	reset.disabled = not bool(row["changed"])
	reset.pressed.connect(reset_control.bind(id))
	h.add_child(reset)
	_row_controls[id] = _ctl_buttons["%s:0" % id]
	# Inline conflict warning, shown only for the row being rebound.
	var warn := PanelContainer.new()
	warn.add_theme_stylebox_override("panel", UiStyle.box(Color("#F3D9C6"), UiStyle.BRASS_LO, 1, 4, 8))
	warn.visible = false
	var wh := HBoxContainer.new()
	wh.add_theme_constant_override("separation", 10)
	warn.add_child(wh)
	var wl := UiStyle.label("", UiStyle.INK, 16)
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wh.add_child(wl)
	var swap := Button.new()
	swap.text = tr("Swap")
	UiStyle.style_button(swap, "primary")
	swap.pressed.connect(resolve_conflict.bind(true))
	wh.add_child(swap)
	var cancel := Button.new()
	cancel.text = tr("Cancel")
	UiStyle.style_button(cancel, "segment")
	cancel.pressed.connect(resolve_conflict.bind(false))
	wh.add_child(cancel)
	col.add_child(warn)
	_ctl_warn[id] = warn
	_ctl_warn_text[id] = wl
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", UiStyle.box(UiStyle.CREAM_SHADE, Color(0, 0, 0, 0), 0, 0, 0))
	sep.add_theme_constant_override("separation", 1)
	_rows_box.add_child(sep)
	_refresh_capture_ui()


## Updates button captions and the inline warning for the current capture/conflict state.
func _refresh_capture_ui() -> void:
	for id: StringName in _ctl_warn:
		var warn: PanelContainer = _ctl_warn[id]
		if not is_instance_valid(warn):
			continue
		var show_warn: bool = id == _cap_id and _conflict_id != &""
		warn.visible = show_warn
		if show_warn:
			(_ctl_warn_text[id] as Label).text = tr("Already used by %s. Swap or Cancel") % tr(
					String(InputActions.info(_conflict_id).get("label", _conflict_id)))
			var btns: Array[Node] = warn.get_child(0).get_children()
			(btns[1] as Control).grab_focus.call_deferred()
	for k: String in _ctl_buttons:
		var b: Button = _ctl_buttons[k]
		if not is_instance_valid(b):
			continue
		var parts: PackedStringArray = k.split(":")
		var id := StringName(parts[0])
		var slot: int = int(parts[1])
		if id == _cap_id and slot == _cap_slot:
			b.text = tr("Press a key") if _conflict_id == &"" else InputActions.code_text(id, _conflict_code)
			b.set_pressed_no_signal(true)
		else:
			b.text = tr(InputActions.code_text(id, InputActions.pair(_store, id)[slot]))
			b.set_pressed_no_signal(false)
