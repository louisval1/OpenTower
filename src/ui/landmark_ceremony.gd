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
	return _panel != null and _panel.visible


## Peak population seen since this session began (not saved; the card also counts the live population).
func peak_population() -> int:
	return maxi(_peak, _sim.population() if _sim != null else 0)


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	_label = Label.new()
	box.add_child(_label)
	var ok := Button.new()
	ok.text = tr("Continue")
	ok.pressed.connect(_dismiss)
	box.add_child(ok)
	add_child(_panel)


func _on_ceremony(_quarter: int) -> void:
	if not LandmarkUi.should_show(_shown):
		return
	_shown = true
	_sim.set_speed(0)
	if _save != null:
		_save.autosave()
	var lines: Array[String] = LandmarkUi.final_stats(_sim.clock.day(), peak_population(), _sim.clock.quarter())
	var t: String = tr("Landmark achieved")
	for l: String in lines:
		t += "\n" + tr(l)
	_label.text = t
	_panel.visible = true


func _dismiss() -> void:
	_panel.visible = false
	dismissed.emit()
