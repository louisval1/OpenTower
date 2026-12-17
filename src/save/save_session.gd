class_name SaveSession
extends RefCounted
## Glue between a running game (TowerModel + Simulation + SettingsStore) and SaveSystem.
##
## Registers the "tower" and "sim" sections, fills list-row summaries from the sim clock, autosaves
## on quarter settlement per the `autosave_interval` / `autosave_slots` settings (kept live via
## `SettingsStore.changed`), and offers quick save/load. After a successful load the model emits
## `changed` and `funds_changed` again so views and the HUD redraw.
## Design: design/GDD.md section 14.

## Menu to game handoff: set to a slot id before changing to the game scene; Main loads it after
## setup and clears it.
static var pending_load_slot: String = ""

const QUICK_SLOT := "quick"

## Emitted after a save or load with the SaveSystem.Result and a short kind ("save", "autosave", "load").
signal finished(kind: String, result: int)

var system: SaveSystem
## When true, quarter autosaves are captured on the next `pump()` and written over several frames
## instead of inside the settlement step (the game view turns this on).
var deferred_autosave: bool = false
var _autosave_pending: bool = false
var _job: SaveSystem.SaveJob
var model: TowerModel
var sim: Simulation
var settings: SettingsStore


## Section adapter: loading the sim first lets it drop state tied to the previous tower.
class _SimSection extends RefCounted:
	var model: TowerModel
	var sim: Simulation

	func to_dict() -> Dictionary:
		return sim.to_dict()

	func load_dict(d: Dictionary) -> bool:
		model.version += 1  # the tower was just replaced: make the sim rebuild its placement cache
		sim.sync_with_model()
		return sim.load_dict(d)


func _init(p_model: TowerModel, p_sim: Simulation, p_settings: SettingsStore, p_system: SaveSystem = null) -> void:
	model = p_model
	sim = p_sim
	settings = p_settings
	system = p_system if p_system != null else SaveSystem.new()
	system.register_section("tower", model)
	var section := _SimSection.new()
	section.model = model
	section.sim = sim
	system.register_section("sim", section)
	system.summary_provider = _summary
	sim.quarter_settled.connect(_on_quarter_settled)
	if settings != null:
		_apply_setting("autosave_interval")
		_apply_setting("autosave_slots")
		settings.changed.connect(_on_setting_changed)


## Tower name shown in saves.
var tower_name: String:
	get:
		return system.tower_name
	set(v):
		system.tower_name = v


## Saves to a manual slot. Returns a SaveSystem.Result.
func save_slot(slot_id: String, slot_name: String = "") -> int:
	var r: int = system.save_to_slot(slot_id, slot_name)
	finished.emit("save", r)
	return r


## Loads a slot into the running game and refreshes views. Returns a SaveSystem.Result.
func load_slot(slot_id: String) -> int:
	var r: int = system.load_slot(slot_id)
	if r == SaveSystem.Result.OK:
		model.changed.emit()
		model.funds_changed.emit(model.funds)
	finished.emit("load", r)
	return r


## Quick save to the reserved manual slot "quick".
func quick_save() -> int:
	return save_slot(QUICK_SLOT, "Quick save")


## Quick load of the "quick" slot.
func quick_load() -> int:
	return load_slot(QUICK_SLOT)


## Writes an autosave now (rotating slots).
func autosave() -> int:
	var r: int = system.autosave()
	finished.emit("autosave", r)
	return r


## Consumes `pending_load_slot`: loads it if set. Returns the Result, or -1 when nothing was pending.
func load_pending() -> int:
	if pending_load_slot == "":
		return -1
	var id: String = pending_load_slot
	pending_load_slot = ""
	return load_slot(id)


## Drives a deferred autosave: first call after the quarter captures the state, later calls encode and
## write it for about `budget_usec` each. Cheap no-op when nothing is pending. Emits `finished` at the end.
func pump(budget_usec: int = 3000) -> void:
	if _job == null:
		if not _autosave_pending:
			return
		_autosave_pending = false
		_job = system.begin_autosave_job()
		if _job == null:
			finished.emit("autosave", SaveSystem.Result.NO_SECTIONS)
		return
	if _job.step(budget_usec):
		var r: int = _job.result
		_job = null
		finished.emit("autosave", r)


## Finishes any pending or running deferred autosave right now (call before leaving the game view or
## quitting, so a quarter autosave is never lost).
func flush() -> void:
	var guard: int = 0
	while (_autosave_pending or _job != null) and guard < 100000:
		pump(1 << 30)
		guard += 1


func _on_quarter_settled(quarter: int, _ledger: Ledger) -> void:
	if deferred_autosave:
		_autosave_pending = _autosave_pending or system.is_autosave_due(quarter + 1)
		return
	var r: int = system.on_quarter_settled(quarter + 1)  # signal is 0-based, SaveSystem 1-based
	if r != SaveSystem.Result.SKIPPED:
		finished.emit("autosave", r)


func _summary() -> Dictionary:
	return {"tier": sim.tier(), "population": sim.population(), "funds": model.funds,
			"date": date_text(sim.clock.day(), sim.clock.minute_of_day())}


## Load-list date, e.g. "Day 1, 07:40". Day is 1-based, matching the HUD clock.
static func date_text(day: int, minute_of_day: int) -> String:
	return "Day %d, %02d:%02d" % [day + 1, minute_of_day / 60, minute_of_day % 60]


func _on_setting_changed(key: String, _value: Variant) -> void:
	_apply_setting(key)


func _apply_setting(key: String) -> void:
	match key:
		"autosave_interval":
			system.autosave_interval = int(settings.get_value(key))
		"autosave_slots":
			system.autosave_slots = int(settings.get_value(key))
