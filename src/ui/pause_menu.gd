class_name PauseMenu
extends Control
## In-game pause menu (ux-spec "Pause menu"): Resume, Save, Load, Options, Quit to menu.
## Display only: it emits a signal per choice and the owner (main.gd) performs it, opening
## SaveLoadMenu / OptionsMenu itself. Esc toggles it while the game scene is running.
##
## [codeblock]
## var pause := PauseMenu.new()
## pause.resume_requested.connect(_on_resume)
## pause.save_requested.connect(func() -> void: _open_save_load(SaveLoadMenu.Mode.SAVE))
## pause.load_requested.connect(func() -> void: _open_save_load(SaveLoadMenu.Mode.LOAD))
## pause.options_requested.connect(_open_options)
## pause.quit_to_menu_requested.connect(func() -> void: get_tree().change_scene_to_file("res://src/ui/menu/main_menu.tscn"))
## some_canvas_layer.add_child(pause)   # starts hidden; Esc or open_menu() shows it
## [/codeblock]

signal resume_requested
signal save_requested
signal load_requested
signal options_requested
signal quit_to_menu_requested
## Emitted whenever the menu is shown or hidden (the owner pauses or resumes the simulation).
signal visibility_toggled(open: bool)

const ENTRIES: Array[Dictionary] = [
	{"id": &"resume", "key": "PAUSE_RESUME", "kind": "primary"},
	{"id": &"save", "key": "PAUSE_SAVE", "kind": "secondary"},
	{"id": &"load", "key": "PAUSE_LOAD", "kind": "secondary"},
	{"id": &"options", "key": "MENU_OPTIONS", "kind": "secondary"},
	{"id": &"quit", "key": "PAUSE_QUIT", "kind": "danger"},
]

## Whether Esc toggles the menu. The owner turns this off while another screen is open.
var listen_for_escape: bool = true
var buttons: Dictionary = {}  ## id (StringName) -> Button


func _ready() -> void:
	MenuStrings.install()
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(ThemeBuilder.NAVY_DEEP, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var frame := UiStyle.frame(20)
	center.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size = Vector2(280, 0)
	frame.add_child(col)
	col.add_child(UiStyle.title(tr("PAUSE_TITLE"), 28))
	for e: Dictionary in ENTRIES:
		var b := Button.new()
		b.text = tr(e["key"])
		b.custom_minimum_size = Vector2(0, 46)
		UiStyle.style_button(b, e["kind"])
		var id: StringName = e["id"]
		b.pressed.connect(func() -> void: choose(id))
		col.add_child(b)
		buttons[id] = b
	visible = false


## True while the menu is showing.
func is_open() -> bool:
	return visible


## Shows the menu and focuses Resume.
func open_menu() -> void:
	if visible:
		return
	visible = true
	(buttons[&"resume"] as Button).grab_focus()
	visibility_toggled.emit(true)


## Hides the menu (no resume signal; use choose(&"resume") for that).
func close_menu() -> void:
	if not visible:
		return
	visible = false
	visibility_toggled.emit(false)


## Runs entry `id`: hides the menu for Resume and Quit, stays open under Save/Load/Options.
func choose(id: StringName) -> void:
	match id:
		&"resume":
			close_menu()
			resume_requested.emit()
		&"save":
			save_requested.emit()
		&"load":
			load_requested.emit()
		&"options":
			options_requested.emit()
		&"quit":
			close_menu()
			quit_to_menu_requested.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not listen_for_escape or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode != KEY_ESCAPE:
		return
	get_viewport().set_input_as_handled()
	if visible:
		choose(&"resume")
	else:
		open_menu()
