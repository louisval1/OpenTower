class_name MainMenu
extends Control
## Title / main menu screen. Displays state only: it owns no game data. New tower swaps to the
## game scene; Load, Options and How to play show "coming soon" modals until built.
## Mockup: /mnt/project-files/ui-mockups/v8/screens/menu.png. Evidence arg (after `--`):
## `--evidence-sample-save` shows a sample save card (fake data) for layout checks.

const GAME_SCENE := "res://src/main.tscn"
const VERSION_FALLBACK := "0.1.0"
const LEFT := 100.0
const BUTTON_W := 244.0
const BUTTON_H := 44.0
const BUTTON_STEP := 53.0
const SAMPLE_SAVE := {"name": "Meridian Tower", "tier": 1, "population": 126, "funds": 24300,
		"in_game": "Q4 Y1 - Day 3", "saved_ago": "12 min ago"}

## Emitted when New tower is chosen; the default handler changes to GAME_SCENE.
signal new_tower_requested
## Emitted when a save slot is chosen to load (Continue or the Load list). The default handler
## stores it in LoadRequest.slot_id and changes to GAME_SCENE.
signal load_slot_requested(slot_id: String)

## Save store the menu reads (list for Continue and the card, Load list). Defaults to the
## player's save folder; tests inject one with a temporary base_dir before add_child.
var save_system: SaveSystem
## Settings store for the Options screen; null means SettingsStore.shared().
var settings_store: SettingsStore

var model := MenuModel.new()
var buttons: Dictionary = {}  ## entry id (StringName) -> PlateButton

var _backdrop: MenuBackdrop
var _tower: TowerCutaway
var _logo: PanelContainer
var _column: Control
var _card: PanelContainer
var _footer: HBoxContainer
var _build_label: Label
var _modal: Control
var _overlay: Control  ## Options or Load screen currently open over the backdrop
var _continue_slot: String = ""
var _input_mode: InputModeService = InputModeService.new()


func _ready() -> void:
	MenuStrings.install()
	theme = ThemeBuilder.build()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if save_system == null:
		save_system = SaveSystem.new()
	if OS.get_cmdline_user_args().has("--evidence-sample-save"):
		model.save = SAMPLE_SAVE.duplicate()
	else:
		_read_newest_save()
	_backdrop = MenuBackdrop.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_tower = TowerCutaway.new()
	add_child(_tower)
	_build_logo()
	_build_buttons()
	_build_card()
	_build_footer()
	resized.connect(_layout)
	_layout()
	_layout.call_deferred()
	_focus_first()
	_input_mode.input_mode_changed.connect(func(m: int) -> void:
		set_touch_mode(m == InputModeService.Mode.TOUCH))
	set_touch_mode(DisplayServer.is_touchscreen_available())


## Raw events pick Touch vs Mouse mode for the 48 px touch targets.
func _input(event: InputEvent) -> void:
	_input_mode.notify_event(event)


## Touch mode: every menu button (plates and footer links) is at least 48 px tall.
func set_touch_mode(on: bool) -> void:
	for id in buttons:
		(buttons[id] as PlateButton).set_touch_mode(on)
	if _footer != null:
		for c in _footer.get_children():
			if c is Button:
				(c as Button).custom_minimum_size.y = maxf(PlateButton.TOUCH_MIN_HEIGHT, LayoutMetrics.TOUCH_TARGET_PX) if on else LayoutMetrics.TOUCH_TARGET_PX


## Project version string, or VERSION_FALLBACK when the setting is absent or empty.
func _version() -> String:
	var v := String(ProjectSettings.get_setting("application/config/version", VERSION_FALLBACK))
	return VERSION_FALLBACK if v == "" else v


## Fills `model.save` and `_continue_slot` from the newest readable save (list_saves()[0]).
func _read_newest_save() -> void:
	model.save = {}
	_continue_slot = ""
	var rows := save_system.list_saves()
	if rows.is_empty() or int(rows[0].get("status", -1)) != SaveSystem.Result.OK:
		return
	var r: Dictionary = rows[0]
	var sum: Dictionary = r.get("summary", {})
	_continue_slot = String(r["slot_id"])
	model.save = {"name": String(r.get("name", _continue_slot)), "tier": int(sum.get("tier", 1)),
			"population": int(sum.get("population", 0)), "funds": int(sum.get("funds", 0)),
			"in_game": String(sum.get("date", "")), "saved_ago": MenuModel.saved_ago(
			int(Time.get_unix_time_from_system()), int(r.get("saved_at", 0)))}


## Re-reads saves after the Load list closed (a slot may have been deleted) and rebuilds the card.
func _refresh_save() -> void:
	_read_newest_save()
	(buttons[MenuModel.CONTINUE] as Button).disabled = not model.is_enabled(MenuModel.CONTINUE)
	_card.queue_free()
	_build_card()
	_layout()


func _build_logo() -> void:
	_logo = PanelContainer.new()
	_logo.theme_type_variation = ThemeBuilder.VARIATION_CARD
	add_child(_logo)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_logo.add_child(v)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var badge := GlyphIcon.new("tower")
	badge.custom_minimum_size = Vector2(46, 46)
	h.add_child(badge)
	var title := Label.new()
	title.text = "OpenTower"
	title.add_theme_font_override("font", ThemeBuilder.display_font(700))
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color("#F2B83F"))
	title.add_theme_color_override("font_outline_color", Color("#7A4E12"))
	title.add_theme_constant_override("outline_size", 3)
	h.add_child(title)
	var tag := Label.new()
	tag.text = "%s - V%s" % [tr("MENU_TAGLINE"), _version()]
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", ThemeBuilder.TEXT)
	v.add_child(tag)


func _build_buttons() -> void:
	_column = Control.new()
	_column.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_column)
	var i := 0
	for e in MenuModel.ENTRIES:
		var b := PlateButton.new()
		b.glyph = e["glyph"]
		b.chip_text = e["chip"]
		b.text = tr(e["key"])
		b.disabled = not model.is_enabled(e["id"])
		match e["kind"]:
			"primary":
				b.theme_type_variation = ThemeBuilder.VARIATION_PRIMARY
			"danger":
				b.theme_type_variation = ThemeBuilder.VARIATION_SECONDARY
		b.position = Vector2(0, i * BUTTON_STEP)
		b.size = Vector2(BUTTON_W, BUTTON_H)
		b.custom_minimum_size = b.size
		var id: StringName = e["id"]
		b.pressed.connect(func() -> void: activate(id))
		_column.add_child(b)
		buttons[id] = b
		i += 1
	_link_focus()


func _link_focus() -> void:
	var list: Array = buttons.values()
	for i in list.size():
		var b: Button = list[i]
		b.focus_neighbor_top = b.get_path_to(list[(i - 1 + list.size()) % list.size()])
		b.focus_neighbor_bottom = b.get_path_to(list[(i + 1) % list.size()])


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.theme_type_variation = ThemeBuilder.VARIATION_CARD
	add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_card.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.text = tr("SAVE_TITLE")
	title.theme_type_variation = ThemeBuilder.VARIATION_TITLE
	title.add_theme_font_size_override("font_size", 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if not model.has_save():
		var empty := Label.new()
		empty.text = tr("SAVE_EMPTY_TITLE")
		empty.theme_type_variation = ThemeBuilder.VARIATION_TITLE
		empty.add_theme_color_override("font_color", ThemeBuilder.TEXT)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(190, 0)
		v.add_child(empty)
		var body := Label.new()
		body.text = tr("SAVE_EMPTY_BODY")
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_color_override("font_color", ThemeBuilder.TEXT_DIM)
		v.add_child(body)
		return
	var chip := Label.new()
	chip.text = tr("SAVE_AUTOSAVE")
	chip.add_theme_font_size_override("font_size", 11)
	head.add_child(chip)
	var thumb := TowerCutaway.new()
	thumb.floors_shown = 4
	thumb.custom_minimum_size = Vector2(210, 118)
	v.add_child(thumb)
	var info := PanelContainer.new()
	var sb := ThemeBuilder.plate(ThemeBuilder.CREAM, ThemeBuilder.CREAM_LINE, 8, 1, 0)
	info.add_theme_stylebox_override("panel", sb)
	v.add_child(info)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 4)
	info.add_child(iv)
	var nr := HBoxContainer.new()
	iv.add_child(nr)
	var nm := Label.new()
	nm.text = String(model.save.get("name", ""))
	nm.add_theme_font_override("font", ThemeBuilder.display_font(700))
	nm.add_theme_font_size_override("font_size", 18)
	nm.add_theme_color_override("font_color", ThemeBuilder.INK)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(nm)
	var tier := Label.new()
	tier.text = MenuModel.tier_numeral(int(model.save.get("tier", 1)))
	tier.theme_type_variation = ThemeBuilder.VARIATION_INK
	nr.add_child(tier)
	for row in model.save_rows():
		var r := HBoxContainer.new()
		var k := Label.new()
		k.text = tr(row[0])
		k.theme_type_variation = ThemeBuilder.VARIATION_CAPTION
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(k)
		var val := Label.new()
		val.text = row[1]
		val.theme_type_variation = ThemeBuilder.VARIATION_INK
		r.add_child(val)
		iv.add_child(r)


func _build_footer() -> void:
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 22)
	add_child(_footer)
	for spec in [["MENU_CREDITS", "MODAL_CREDITS"], ["MENU_LICENCES", "MODAL_LICENCES"]]:
		var b := Button.new()
		b.flat = true
		b.text = tr(spec[0])
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(LayoutMetrics.TOUCH_TARGET_PX, LayoutMetrics.TOUCH_TARGET_PX)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", ThemeTokens.LINK_TEXT)
		b.add_theme_color_override("font_hover_color", ThemeTokens.LINK_HOVER)
		b.add_theme_color_override("font_focus_color", ThemeTokens.LINK_HOVER)
		b.add_theme_color_override("font_pressed_color", ThemeTokens.BRASS_HI)
		b.add_theme_color_override("font_hover_pressed_color", ThemeTokens.BRASS_HI)
		b.add_theme_stylebox_override("focus", FocusRing.new())
		b.add_theme_stylebox_override("hover", FocusRing.hover_underline())
		b.add_theme_stylebox_override("pressed", FocusRing.hover_underline())
		var prefix: String = spec[1]
		b.pressed.connect(func() -> void: show_modal(tr(prefix + "_TITLE"), tr(prefix + "_BODY")))
		_footer.add_child(b)
	_build_label = Label.new()
	var v := Engine.get_version_info()
	_build_label.text = tr("MENU_BUILD") % [_version(), "%d.%d" % [v["major"], v["minor"]]]
	_build_label.add_theme_font_size_override("font_size", 12)
	_build_label.add_theme_color_override("font_color", ThemeTokens.LINK_TEXT)
	add_child(_build_label)


func _layout() -> void:
	if _backdrop == null:
		return
	var s := size
	var g := _backdrop.ground_y()
	_logo.position = Vector2(LEFT, 83.0)
	_logo.size = Vector2(BUTTON_W + 0.0, 0.0)
	_logo.size = Vector2(300.0, 0.0)
	_logo.reset_size()
	_logo.size.x = 300.0
	_column.position = Vector2(LEFT, 246.0)
	_column.size = Vector2(BUTTON_W, BUTTON_STEP * MenuModel.ENTRIES.size())
	var tw := 575.0
	var tx := LEFT + 320.0 + maxf(0.0, (s.x - 1280.0) * 0.35)
	_tower.position = Vector2(tx, g - 360.0 - 6.0)
	_tower.size = Vector2(tw, 372.0)
	_card.size = Vector2(250.0, 0.0)
	_card.position = Vector2(s.x - 250.0 - 30.0, g - 275.0)
	_card.reset_size()
	_card.position = Vector2(s.x - _card.size.x - 30.0, g - 275.0)
	_footer.position = Vector2(26.0, s.y - LayoutMetrics.TOUCH_TARGET_PX - 8.0)
	_build_label.position = Vector2(s.x - _build_label.size.x - 26.0, s.y - 32.0)


func _focus_first() -> void:
	for id in buttons:
		var b: Button = buttons[id]
		if not b.disabled:
			b.grab_focus()
			return


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _overlay != null:
		return
	if _modal != null:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_ENTER:
			_close_modal()
			get_viewport().set_input_as_handled()
		return
	var id := model.entry_for_key(event.keycode)
	if id != &"":
		activate(id)
		get_viewport().set_input_as_handled()


## Runs a menu entry. Continue is only reachable when a readable save exists.
func activate(id: StringName) -> void:
	if _modal != null or _overlay != null or not model.is_enabled(id):
		return
	match id:
		MenuModel.NEW_TOWER:
			new_tower_requested.emit()
			if new_tower_requested.get_connections().is_empty() and is_inside_tree():
				get_tree().change_scene_to_file(GAME_SCENE)
		MenuModel.QUIT:
			get_tree().quit()
		MenuModel.CONTINUE:
			_request_load(_continue_slot)
		MenuModel.LOAD_TOWER:
			_open_load_list()
		MenuModel.OPTIONS:
			_open_options()
		_:
			var label := tr(MenuModel.ENTRIES.filter(func(e: Dictionary) -> bool: return e["id"] == id)[0]["key"])
			show_modal(tr("MODAL_SOON_TITLE"), tr("MODAL_SOON_BODY") % label)


func _request_load(slot_id: String) -> void:
	load_slot_requested.emit(slot_id)
	if load_slot_requested.get_connections().is_empty() and is_inside_tree():
		LoadRequest.slot_id = slot_id
		get_tree().change_scene_to_file(GAME_SCENE)


func _open_load_list() -> void:
	var m := SaveLoadMenu.new()
	m.setup(save_system, SaveLoadMenu.Mode.LOAD)
	m.load_requested.connect(_request_load)
	_show_overlay(m, m.closed)


func _open_options() -> void:
	var m := OptionsMenu.new()
	if settings_store != null:
		m.setup(settings_store)
	_show_overlay(m, m.closed)


func _show_overlay(m: Control, closed_signal: Signal) -> void:
	_overlay = m
	closed_signal.connect(func() -> void:
		_overlay = null
		_refresh_save()
		_focus_first())
	add_child(m)


## Shows a centred modal with a title, body and OK button; Esc or Enter closes it.
func show_modal(title: String, body: String) -> void:
	if _modal != null:
		return
	_modal = Control.new()
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_modal)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal.add_child(dim)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ThemeBuilder.VARIATION_CARD
	_modal.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(340, 0)
	panel.add_child(v)
	var t := Label.new()
	t.text = title
	t.theme_type_variation = ThemeBuilder.VARIATION_TITLE
	v.add_child(t)
	var b := Label.new()
	b.text = body
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	var ok := Button.new()
	ok.text = tr("MODAL_OK")
	ok.theme_type_variation = ThemeBuilder.VARIATION_PRIMARY
	ok.pressed.connect(_close_modal)
	v.add_child(ok)
	panel.reset_size()
	panel.position = (size - panel.size) / 2.0
	ok.grab_focus()


func _close_modal() -> void:
	if _modal != null:
		_modal.queue_free()
		_modal = null
		_focus_first()
