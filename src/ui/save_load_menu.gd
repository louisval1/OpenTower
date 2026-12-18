class_name SaveLoadMenu
extends Control
## Save / Load tower list over the backdrop (ux-spec section 1 "Load tower list"; also used from Pause).
## Rows come from `SaveSystem.list_saves()`; the menu never loads or writes tower state itself.
## It emits requests and the caller performs them with its SaveSystem, then the list refreshes.
## Rename and Delete are slot-file operations and run on the SaveSystem directly.
##
## [codeblock]
## var menu := SaveLoadMenu.new()
## menu.setup(save_system, SaveLoadMenu.Mode.LOAD)   # or Mode.SAVE
## menu.load_requested.connect(func(slot_id: String) -> void: save_system.load_slot(slot_id))
## menu.save_requested.connect(func(slot_id: String, name: String) -> void: save_system.save_to_slot(slot_id, name))
## some_canvas_layer.add_child(menu)   # frees itself after `closed`
## [/codeblock]

## Player chose Load on a readable slot.
signal load_requested(slot_id: String)
## Player chose to save to an existing manual slot or a new slot with a name.
signal save_requested(slot_id: String, slot_name: String)
## Menu left (Close button or Esc).
signal closed

enum Mode { LOAD, SAVE }
enum RowState { OK, TOO_NEW, UNREADABLE }

const ROW_HEIGHT := 92
const NEW_SLOT_PREFIX := "slot_"
const MAX_SLOT_SCAN := 999

## Free this node after emitting `closed`.
var free_on_close: bool = true
var mode: Mode = Mode.LOAD

var _saves: SaveSystem
var _rows: Array[Dictionary] = []
var _selected: String = ""
var _list: VBoxContainer
var _title: Label
var _empty_label: Label
var _status: Label
var _load_btn: Button
var _save_btn: Button
var _rename_btn: Button
var _delete_btn: Button
var _new_edit: LineEdit
var _new_btn: Button
var _new_box: HBoxContainer
var _group: ButtonGroup
var _row_buttons: Dictionary = {}
var _dialog: Control
var _dialog_label: Label
var _dialog_edit: LineEdit
var _dialog_ok: Button
var _dialog_cancel: Button
var _dialog_action: Callable = Callable()
var _built: bool = false


## Binds the SaveSystem and mode. Call before add_child (or any time after; the list refreshes).
func setup(save_system: SaveSystem, p_mode: Mode = Mode.LOAD) -> void:
	_saves = save_system
	mode = p_mode
	if _built:
		_apply_mode()
		refresh()


func _ready() -> void:
	MenuStrings.install()
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_built = true
	_apply_mode()
	refresh()


# ---------------------------------------------------------------- pure helpers (unit-tested)

## Display model for one `list_saves()` row.
## Keys: slot_id, state (RowState), is_auto, title, tier, population, funds, date, saved, note,
## loadable, renamable.
static func row_model(row: Dictionary) -> Dictionary:
	var status: int = int(row.get("status", SaveSystem.Result.UNREADABLE))
	var id: String = String(row.get("slot_id", ""))
	var m: Dictionary = {
		"slot_id": id, "is_auto": String(row.get("kind", "manual")) == "auto",
		"title": id, "tier": "", "population": "", "funds": "", "date": "", "saved": "", "note": "",
		"state": RowState.OK, "loadable": false, "renamable": false,
	}
	if status == SaveSystem.Result.TOO_NEW:
		m["state"] = RowState.TOO_NEW
		m["note"] = "Saved by a newer version of the game"
		return m
	if status == SaveSystem.Result.TOO_OLD:
		m["state"] = RowState.TOO_NEW
		m["note"] = "Saved before the day-length update; cannot be loaded"
		return m
	if status != SaveSystem.Result.OK:
		m["state"] = RowState.UNREADABLE
		m["note"] = "Cannot be read"
		return m
	var sum: Dictionary = row.get("summary", {})
	m["title"] = String(row.get("name", id))
	m["tier"] = "Tier %d" % int(sum.get("tier", 1))
	m["population"] = "%d people" % int(sum.get("population", 0))
	m["funds"] = HudFormat.money(int(sum.get("funds", 0)))
	m["date"] = String(sum.get("date", ""))
	m["saved"] = format_saved_at(int(row.get("saved_at", 0)))
	m["loadable"] = true
	m["renamable"] = true
	return m


## "2026-12-17 09:30" (UTC) for unix seconds; empty for 0.
static func format_saved_at(unix: int) -> String:
	if unix <= 0:
		return ""
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix)
	return "%04d-%02d-%02d %02d:%02d" % [d["year"], d["month"], d["day"], d["hour"], d["minute"]]


## First unused manual slot id ("slot_1", "slot_2", ...) given list rows; "" when none free.
static func next_free_slot_id(rows: Array[Dictionary]) -> String:
	var used: Dictionary = {}
	for r: Dictionary in rows:
		used[String(r.get("slot_id", ""))] = true
	for i: int in range(1, MAX_SLOT_SCAN + 1):
		var id: String = NEW_SLOT_PREFIX + str(i)
		if not used.has(id):
			return id
	return ""


## Trims and limits a typed slot name; empty result means "not allowed".
static func clean_name(raw: String) -> String:
	return raw.strip_edges().left(SaveSystem.MAX_NAME_LEN)


## Decodes a base64 PNG thumbnail (see SaveSystem.encode_thumbnail); null if empty or invalid.
static func thumbnail_texture(b64: String) -> Texture2D:
	if b64 == "":
		return null
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(b64)) != OK or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- state and actions

## Re-reads the list from the SaveSystem and rebuilds rows; keeps the selection when it still exists.
func refresh() -> void:
	_rows = _saves.list_saves() if _saves != null else ([] as Array[Dictionary])
	var still: bool = false
	for r: Dictionary in _rows:
		if r["slot_id"] == _selected:
			still = true
	if not still:
		_selected = ""
	if _built:
		_rebuild_list()
		_update_actions()


## Rows as last read (copy).
func rows() -> Array[Dictionary]:
	return _rows.duplicate()


## Number of rows listed.
func row_count() -> int:
	return _rows.size()


## True when the list has no saves (empty state is shown).
func is_empty_list() -> bool:
	return _rows.is_empty()


## Currently selected slot id or "".
func selected_slot() -> String:
	return _selected


## Selects a row by slot id (ignored when unknown).
func select_slot(slot_id: String) -> void:
	for r: Dictionary in _rows:
		if r["slot_id"] == slot_id:
			_selected = slot_id
			if _built:
				if _row_buttons.has(slot_id):
					(_row_buttons[slot_id] as Button).button_pressed = true
				_update_actions()
			return


## Display model of the selected row, or {}.
func selected_model() -> Dictionary:
	for r: Dictionary in _rows:
		if r["slot_id"] == _selected:
			return row_model(r)
	return {}


## Whether Load is allowed now.
func can_load() -> bool:
	return mode == Mode.LOAD and bool(selected_model().get("loadable", false))


## Whether overwriting the selected slot is allowed (save mode, manual slots only).
func can_overwrite() -> bool:
	var m: Dictionary = selected_model()
	return mode == Mode.SAVE and not m.is_empty() and not bool(m["is_auto"])


## Emits `load_requested` for the selection. Returns false when not allowed.
func request_load() -> bool:
	if not can_load():
		return false
	load_requested.emit(_selected)
	return true


## Emits `save_requested` to overwrite the selected manual slot, keeping its name.
func request_save_selected() -> bool:
	if not can_overwrite():
		return false
	var m: Dictionary = selected_model()
	var nm: String = clean_name(String(m["title"]))
	save_requested.emit(_selected, nm if nm != "" else _default_name())
	refresh()
	return true


## Emits `save_requested` for a new slot with `slot_name`. Returns the slot id, "" when refused.
func request_save_new(slot_name: String) -> String:
	if mode != Mode.SAVE:
		return ""
	var nm: String = clean_name(slot_name)
	var id: String = next_free_slot_id(_rows)
	if nm == "" or id == "":
		set_status(tr("Enter a name for the new slot."), false)
		return ""
	save_requested.emit(id, nm)
	_selected = id
	refresh()
	return id


## Renames the selected slot on disk. Returns false when refused.
func rename_selected(new_name: String) -> bool:
	var nm: String = clean_name(new_name)
	if nm == "" or not bool(selected_model().get("renamable", false)):
		return false
	var res: SaveSystem.Result = _saves.rename_slot(_selected, nm)
	set_status(tr("Renamed.") if res == SaveSystem.Result.OK else tr(SaveSystem.result_text(res)), res == SaveSystem.Result.OK)
	refresh()
	return res == SaveSystem.Result.OK


## Deletes the selected slot (the confirm dialog calls this). Returns false when refused.
func delete_selected() -> bool:
	if _selected == "" or _saves == null:
		return false
	var res: SaveSystem.Result = _saves.delete_slot(_selected)
	set_status(tr("Deleted.") if res == SaveSystem.Result.OK else tr(SaveSystem.result_text(res)), res == SaveSystem.Result.OK)
	_selected = ""
	refresh()
	return res == SaveSystem.Result.OK


## Opens the delete confirmation naming the tower. No-op without a selection.
func ask_delete() -> void:
	if _selected == "":
		return
	var title: String = String(selected_model()["title"])
	_open_dialog(tr("Delete \"%s\"? This cannot be undone.") % title, false, tr("Delete"), delete_selected, "danger")


## Opens the rename dialog for the selection.
func ask_rename() -> void:
	if not bool(selected_model().get("renamable", false)):
		return
	_open_dialog(tr("Rename tower"), true, tr("Rename"), func() -> void: rename_selected(_dialog_edit.text), "primary")
	_dialog_edit.text = String(selected_model()["title"])
	_dialog_edit.select_all()


## True while a confirm/rename dialog is open.
func is_dialog_open() -> bool:
	return _dialog != null and _dialog.visible


## Closes the dialog without acting.
func cancel_dialog() -> void:
	_dialog.visible = false
	_dialog_action = Callable()
	if _selected != "" and _row_buttons.has(_selected):
		(_row_buttons[_selected] as Button).grab_focus()


## Shows a one-line message under the list.
func set_status(text: String, ok: bool = true) -> void:
	if _status != null:
		_status.text = text
		_status.add_theme_color_override("font_color", ThemeBuilder.TEXT if ok else Color("#F08A86"))


## Leaves the menu: emits `closed`, then frees when `free_on_close`.
func close() -> void:
	closed.emit()
	if free_on_close:
		queue_free()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_dialog_open():
			cancel_dialog()
		else:
			close()


func _default_name() -> String:
	return _saves.tower_name if _saves != null else tr("My Tower")


# ---------------------------------------------------------------- layout

func _build() -> void:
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
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	frame.add_child(col)
	_title = UiStyle.title("", 30)
	col.add_child(_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel", UiStyle.plate_box())
	scroll.add_child(plate)
	var inner := VBoxContainer.new()
	plate.add_child(inner)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	inner.add_child(_list)
	_empty_label = UiStyle.label(tr("No saved towers yet."), UiStyle.INK, 20)
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.custom_minimum_size = Vector2(0, 120)
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(_empty_label)
	_status = UiStyle.label("", ThemeBuilder.TEXT, 15)
	col.add_child(_status)
	_new_box = HBoxContainer.new()
	_new_box.add_theme_constant_override("separation", 8)
	col.add_child(_new_box)
	_new_box.add_child(UiStyle.label(tr("New slot"), ThemeBuilder.TEXT, 16))
	_new_edit = LineEdit.new()
	_new_edit.max_length = SaveSystem.MAX_NAME_LEN
	_new_edit.placeholder_text = tr("Tower name")
	_new_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_edit.text_submitted.connect(func(t: String) -> void: request_save_new(t))
	_new_box.add_child(_new_edit)
	_new_btn = _button(tr("Save to new slot"), "secondary", func() -> void: request_save_new(_new_edit.text))
	_new_box.add_child(_new_btn)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	col.add_child(bar)
	_load_btn = _button(tr("Load"), "primary", request_load)
	_save_btn = _button(tr("Save to slot"), "primary", request_save_selected)
	_rename_btn = _button(tr("Rename"), "secondary", ask_rename)
	_delete_btn = _button(tr("Delete"), "danger", ask_delete)
	for b: Button in [_load_btn, _save_btn, _rename_btn, _delete_btn]:
		bar.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	bar.add_child(_button(tr("Close"), "secondary", close))
	_group = ButtonGroup.new()
	_build_dialog()


func _button(text: String, kind: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130, 42)
	UiStyle.style_button(b, kind)
	b.pressed.connect(action)
	return b


func _build_dialog() -> void:
	_dialog = Control.new()
	_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.visible = false
	add_child(_dialog)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(center)
	var p := UiStyle.frame()
	p.custom_minimum_size = Vector2(460, 0)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	_dialog_label = UiStyle.label("", ThemeBuilder.TEXT, 18)
	_dialog_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_dialog_label)
	_dialog_edit = LineEdit.new()
	_dialog_edit.max_length = SaveSystem.MAX_NAME_LEN
	_dialog_edit.text_submitted.connect(func(_t: String) -> void: _dialog_confirm())
	v.add_child(_dialog_edit)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	_dialog_cancel = _button(tr("Cancel"), "secondary", cancel_dialog)
	_dialog_ok = _button("", "primary", _dialog_confirm)
	h.add_child(_dialog_cancel)
	h.add_child(_dialog_ok)


func _open_dialog(message: String, with_edit: bool, ok_text: String, action: Callable, kind: String) -> void:
	_dialog_label.text = message
	_dialog_edit.visible = with_edit
	_dialog_ok.text = ok_text
	UiStyle.style_button(_dialog_ok, kind)
	_dialog_action = action
	_dialog.visible = true
	if with_edit:
		_dialog_edit.grab_focus()
	else:
		_dialog_cancel.grab_focus()  # destructive: Cancel is the default focus


func _dialog_confirm() -> void:
	var act: Callable = _dialog_action
	_dialog.visible = false
	_dialog_action = Callable()
	if act.is_valid():
		act.call()
	if _selected != "" and _row_buttons.has(_selected):
		(_row_buttons[_selected] as Button).grab_focus()


func _apply_mode() -> void:
	_title.text = tr("Load tower") if mode == Mode.LOAD else tr("Save tower")
	_load_btn.visible = mode == Mode.LOAD
	_save_btn.visible = mode == Mode.SAVE
	_new_box.visible = mode == Mode.SAVE
	if mode == Mode.SAVE and _new_edit.text == "":
		_new_edit.text = _default_name()


func _update_actions() -> void:
	var m: Dictionary = selected_model()
	_load_btn.disabled = not can_load()
	_save_btn.disabled = not can_overwrite()
	_rename_btn.disabled = not bool(m.get("renamable", false))
	_delete_btn.disabled = m.is_empty()
	_empty_label.visible = _rows.is_empty()


func _rebuild_list() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.free()
	_row_buttons.clear()
	var first: Button = null
	for r: Dictionary in _rows:
		var b: Button = _make_row(row_model(r), r)
		_list.add_child(b)
		_row_buttons[r["slot_id"]] = b
		if first == null:
			first = b
	if _selected == "" and first != null:
		_selected = String(first.get_meta("slot_id"))
		first.button_pressed = true
	elif _row_buttons.has(_selected):
		(_row_buttons[_selected] as Button).button_pressed = true
	if first != null and not is_dialog_open():
		(_row_buttons[_selected] as Button).grab_focus.call_deferred()


func _make_row(m: Dictionary, raw: Dictionary) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _group
	b.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	b.set_meta("slot_id", m["slot_id"])
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var state: int = int(m["state"])
	var normal := UiStyle.box(UiStyle.CREAM, UiStyle.CREAM_SHADE, 1, 8, 8)
	var chosen := UiStyle.box(Color("#EBD9AC"), UiStyle.BRASS, 3, 8, 8)
	if state != RowState.OK:
		normal = UiStyle.box(Color("#E6DFD2"), UiStyle.CREAM_SHADE, 1, 8, 8)
	if state == RowState.UNREADABLE:
		normal.border_color = UiStyle.ALERT
		normal.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", chosen if state == RowState.OK else normal)
	b.add_theme_stylebox_override("pressed", chosen)
	b.add_theme_stylebox_override("hover_pressed", chosen)
	b.add_theme_stylebox_override("focus", UiStyle.focus_ring())
	b.pressed.connect(func() -> void: select_slot(String(m["slot_id"])))
	b.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT and mode == Mode.LOAD:
			select_slot(String(m["slot_id"]))
			request_load())
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -8
	h.offset_top = 6
	h.offset_bottom = -6
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var thumb := TextureRect.new()
	thumb.custom_minimum_size = Vector2(120, 0)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex: Texture2D = thumbnail_texture(String(raw.get("thumbnail", "")))
	if tex != null:
		thumb.texture = tex
		h.add_child(thumb)
	else:
		var ph := Panel.new()
		ph.custom_minimum_size = Vector2(120, 0)
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_theme_stylebox_override("panel", UiStyle.box(ThemeBuilder.NAVY, ThemeBuilder.GOLD_DEEP, 1, 6, 0))
		var mark := UiStyle.label("!" if state == RowState.UNREADABLE else "", UiStyle.ALERT, 36)
		mark.set_anchors_preset(Control.PRESET_FULL_RECT)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ph.add_child(mark)
		h.add_child(ph)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top)
	var ink: Color = UiStyle.INK if state == RowState.OK else UiStyle.MUTED_INK
	var title_text: String = String(m["title"]) if state == RowState.OK else String(m["slot_id"])
	top.add_child(_ignore(UiStyle.label(title_text, ink, 20)))
	if bool(m["is_auto"]):
		top.add_child(_badge(tr("Autosave")))
	if state != RowState.OK:
		var note := UiStyle.label(tr(String(m["note"])), UiStyle.ALERT if state == RowState.UNREADABLE else UiStyle.MUTED_INK, 16)
		info.add_child(_ignore(note))
		return b
	var stats := UiStyle.label("%s   %s   %s" % [tr(String(m["tier"])), tr(String(m["population"])), m["funds"]], ink, 16)
	info.add_child(_ignore(stats))
	var when: String = String(m["date"])
	var line: String = (tr("In game: %s") % when + "   ") if when != "" else ""
	line += tr("Saved %s") % String(m["saved"]) if String(m["saved"]) != "" else ""
	info.add_child(_ignore(UiStyle.label(line, UiStyle.MUTED_INK, 14)))
	return b


func _ignore(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _badge(text: String) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UiStyle.box(ThemeBuilder.NAVY, ThemeBuilder.GOLD_DEEP, 1, 9, 3))
	p.add_child(_ignore(UiStyle.label(text, ThemeBuilder.GOLD_HI, 12)))
	return p
