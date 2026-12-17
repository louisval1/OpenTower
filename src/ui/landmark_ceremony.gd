class_name LandmarkCeremony
extends CanvasLayer
## Landmark ceremony card (spec m7-endgame 11 B2). Opens once on Simulation.landmark_ceremony, pauses the
## sim, requests an autosave through SaveSession.autosave() and shows the final statistics. The sim fires
## the signal once ever (it clears landmark_ceremony_pending), and `_shown` latches this session as well.
## Styling is plain Control theming (the interface thread owns the look). Wording is a placeholder
## pending narrative-director tone.

## Emitted when the card is dismissed.
signal dismissed

var _sim: Simulation
var _save: SaveSession
var _shown: bool = false
var _peak: int = 0
var _panel: PanelContainer
var _label: Label
var _title: Label
var _root: CenterContainer
var _ok: Button


## Binds to the sim and save session. Call once after adding to the tree.
func setup(sim: Simulation, save_session: SaveSession) -> void:
	_sim = sim
	_save = save_session
	layer = 20
	_build()
	sim.minute_ticked.connect(func(_m: int) -> void: _peak = maxi(_peak, sim.population()))
	sim.landmark_ceremony.connect(_on_ceremony)


## True while the card is open.
func is_open() -> bool:
	return _root != null and _root.visible


## Peak population seen since this session began (not saved; the card also counts the live population).
func peak_population() -> int:
	return maxi(_peak, _sim.population() if _sim != null else 0)


func _build() -> void:
	# Full-rect CenterContainer keeps the card centred at any viewport size; the panel uses the project
	# HUD theme (charcoal and brass, same style as the other cards) so the text has contrast.
	_root = CenterContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = ThemeBuilder.build_hud()
	_root.visible = false
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = ThemeBuilder.HUD_BAR
	_panel.custom_minimum_size = Vector2(420.0, 0.0)
	_root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)
	_title = Label.new()
	_title.theme_type_variation = ThemeBuilder.HUD_BRAND
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_label)
	var ok := Button.new()
	ok.text = tr("Continue")
	ok.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	ok.custom_minimum_size = Vector2(160.0, 44.0)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(_dismiss)
	box.add_child(ok)
	_ok = ok


func _on_ceremony(_quarter: int) -> void:
	if not LandmarkUi.should_show(_shown):
		return
	_shown = true
	_sim.set_speed(0)
	if _save != null:
		_save.autosave()
	var lines: Array[String] = LandmarkUi.final_stats(_sim.clock.day(), peak_population(), _sim.clock.quarter())
	var t: String = ""
	for l: String in lines:
		t += ("\n" if t != "" else "") + tr(l)
	_title.text = tr("Landmark achieved")
	_label.text = t
	_root.visible = true
	_ok.grab_focus()


func _dismiss() -> void:
	_root.visible = false
	dismissed.emit()
