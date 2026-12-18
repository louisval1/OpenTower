class_name RentPanel
extends PanelContainer
## Inspector add-on: rent level control (Low / Normal / High) and the neighbour hint for the selected
## facility (spec m5 section 10 B2). Display only: level changes go through Simulation.set_rent_level.

var _sim: Simulation
var _catalog: FacilityCatalog
var _uid: int = -1
var _buttons: Dictionary = {}  ## level -> Button
var _effect: Label
var _hint: Label
var _msg: Label


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = ThemeBuilder.HUD_PAPER  # cream well inside the facility inspector
	var col := VBoxContainer.new()
	add_child(col)
	var title := Label.new()
	title.text = tr("Rent level")
	title.theme_type_variation = ThemeBuilder.HUD_PAPER_HEAD_SMALL
	col.add_child(title)
	var row := HBoxContainer.new()
	col.add_child(row)
	for level: String in RentLevels.NAMES:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(88.0, LayoutMetrics.TOUCH_TARGET_PX)  # >= 48 px touch target
		b.pressed.connect(_on_level_pressed.bind(level))
		row.add_child(b)
		_buttons[level] = b
	_effect = _wrapped(col)
	_msg = _wrapped(col)
	_hint = _wrapped(col)


func _wrapped(parent: Control) -> Label:
	var l := Label.new()
	l.custom_minimum_size.x = 120.0
	l.theme_type_variation = ThemeBuilder.HUD_PAPER_LABEL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


## Binds the simulation and catalog (names for the neighbour list). Refreshes on rent changes.
func bind(sim: Simulation, catalog: FacilityCatalog) -> void:
	_sim = sim
	_catalog = catalog
	if sim != null and not sim.model.rent_level_changed.is_connected(_on_rent_changed):
		sim.model.rent_level_changed.connect(_on_rent_changed)


## Shows the panel for a placement uid; -1 or a facility that earns no rent and has no hint hides it.
func show_for(uid: int) -> void:
	_uid = uid
	_msg.text = ""
	_refresh()


func _refresh() -> void:
	if _sim == null or _uid < 0 or _sim.model.placement(_uid) == null:
		visible = false
		return
	var applies: bool = _sim.model.rent_level_applies(_uid)
	var cur: String = _sim.rent_level(_uid)
	for level: String in _buttons:
		var b: Button = _buttons[level]
		b.visible = applies
		b.set_pressed_no_signal(level == cur)
		b.text = tr(HudFormat.rent_button_text(level, level == cur))
	_effect.visible = applies
	_effect.text = tr(HudFormat.rent_effect_text(_sim.rent_levels.income(cur), _sim.rent_levels.start_stress(cur),
			_sim.rent_levels.demand(cur))) if applies else ""
	var names: Dictionary = {}
	if _catalog != null:
		for r: Variant in _sim.neighbour_summary(_uid).get("dislikes", []) + _sim.neighbour_summary(_uid).get("likes", []):
			var def: FacilityDef = _catalog.get_def(str((r as Dictionary)["def_id"]))
			if def != null:
				names[def.id] = tr(def.name)
	_hint.text = "\n".join(HudFormat.neighbour_lines(_sim.neighbour_summary(_uid), names))
	_hint.visible = _hint.text != ""
	visible = applies or _hint.visible


func _on_level_pressed(level: String) -> void:
	if _sim == null or _uid < 0:
		return
	if _sim.set_rent_level(_uid, level):
		_msg.text = ""
	else:
		_msg.text = tr(HudFormat.rent_fail_text(level))
	_refresh()


func _on_rent_changed(uid: int, _level: String) -> void:
	if uid == _uid:
		_refresh()
