class_name TutorialProbe
extends RefCounted
## Read-only bridge from sim and UI signals to the tutorial's event names.
##
## Implements: design/quick-specs/tutorial-onboarding-design.md section 6.1. The probe never changes
## sim or tower state. Events with no signal yet (source "new") or whose payload is computed by a step
## script (source "derived") are fed in through emit_event() by the code that owns them.
##
## Signal `event_emitted(event, payload)` is the only output. Tests inject a probe and call emit_event().

signal event_emitted(event: String, payload: Dictionary)

## Every legal event name -> where it comes from. "existing": mapped here from a signal or model diff;
## "derived": computed by the staging scripts, fed through emit_event(); "new": needs a UI or sim signal.
const EVENTS: Dictionary = {
	"placed": "existing", "bulldozed": "existing", "undone": "new", "funds_changed": "existing",
	"facility_reachable": "existing", "shaft_usable": "existing", "lift_config_changed": "existing",
	"lift_overlay_toggled": "existing", "queue_seen": "existing", "clock_reached": "existing",
	"person_selected": "new", "facility_panel_opened": "new", "quarter_settled": "existing",
	"tower_report_toggled": "existing", "finance_report_toggled": "existing",
	"tower_report_tab": "new", "requirement_row_inspected": "new", "tier_changed": "existing",
	"feed_row_jumped": "new", "wish_opened": "new", "wish_granted": "new", "wish_dismissed": "new",
	"wish_expired": "new", "lunch_served": "new", "camera_moved": "new", "hud_numbers_inspected": "new",
	"continue_pressed": "new", "stress_overlay_toggled": "new", "wait_improved": "derived",
}

var _model: TowerModel
var _sim: Simulation
var _structs: Dictionary = {}  ## Vector2i -> def id, last seen
var _known: Dictionary = {}  ## placement uid -> {def_id, cars, stops, modes, usable}
var _reachable: Dictionary = {}  ## placement uid -> true once facility_reachable fired


## Emits an event by name. Unknown names are rejected (push_warning) and return false.
func emit_event(event: String, payload: Dictionary = {}) -> bool:
	if not EVENTS.has(event):
		push_warning("TutorialProbe: unknown event '%s'" % event)
		return false
	event_emitted.emit(event, payload)
	return true


## Starts watching a tower model. Existing content is the baseline (no `placed` for it).
func bind_tower(model: TowerModel) -> void:
	unbind()
	_model = model
	_structs = model.structure_cells()
	_known.clear()
	for p: TowerModel.Placement in model.placements():
		_known[p.uid] = _snap(p)
		_reachable.erase(p.uid)
	model.changed.connect(_on_model_changed)
	model.funds_changed.connect(_on_funds_changed)


## Starts watching a simulation (clock, quarters, tiers, lift events, reachability).
func bind_simulation(sim: Simulation) -> void:
	_sim = sim
	sim.minute_ticked.connect(_on_minute)
	sim.quarter_settled.connect(_on_quarter)
	sim.tier_changed.connect(_on_tier)
	sim.lift_event.connect(_on_lift_event)


## Connects the HUD's existing overlay and report toggles. `hud` is any object with those signals.
func bind_hud(hud: Object) -> void:
	if hud.has_signal("lift_overlay_toggled"):
		hud.connect("lift_overlay_toggled", func(on: bool) -> void: emit_event("lift_overlay_toggled", {"on": on}))
	if hud.has_signal("tower_report_toggled"):
		hud.connect("tower_report_toggled", func(on: bool) -> void: emit_event("tower_report_toggled", {"on": on}))
	if hud.has_signal("finance_report_toggled"):
		hud.connect("finance_report_toggled", func(on: bool) -> void: emit_event("finance_report_toggled", {"on": on}))


## Disconnects from the model and simulation.
func unbind() -> void:
	if _model != null and _model.changed.is_connected(_on_model_changed):
		_model.changed.disconnect(_on_model_changed)
		_model.funds_changed.disconnect(_on_funds_changed)
	if _sim != null and _sim.minute_ticked.is_connected(_on_minute):
		_sim.minute_ticked.disconnect(_on_minute)
		_sim.quarter_settled.disconnect(_on_quarter)
		_sim.tier_changed.disconnect(_on_tier)
		_sim.lift_event.disconnect(_on_lift_event)
	_model = null
	_sim = null


## Emits `facility_reachable` for facilities that gained a route since the last call. Runs on every
## model change and minute; the UI may call it directly while the sim is paused.
func poll_reachability() -> void:
	if _sim == null or _model == null:
		return
	for p: TowerModel.Placement in _model.placements():
		if _reachable.has(p.uid) or _model.catalog.get_def(p.def_id) == null or _model.catalog.get_def(p.def_id).is_shaft():
			continue
		if _sim.planner.is_reachable_from_street(p):
			_reachable[p.uid] = true
			emit_event("facility_reachable", {"uid": p.uid, "def_id": p.def_id, "floor": p.cell.y})


func _snap(p: TowerModel.Placement) -> Dictionary:
	var cfg: Dictionary = p.config
	return {"def_id": p.def_id, "cell": p.cell, "width": p.width, "cars": int(cfg.get("cars", 0)),
			"stops": cfg.get("stops", []), "modes": cfg.get("modes", {}),
			"usable": p.config.has("cars") and p.floors_tall >= 2 and int(cfg.get("cars", 0)) >= 1}


func _on_funds_changed(funds: int) -> void:
	emit_event("funds_changed", {"funds": funds})


func _on_model_changed() -> void:
	_diff_structures()
	_diff_placements()
	poll_reachability()


func _diff_structures() -> void:
	var now: Dictionary = _model.structure_cells()
	var added: Dictionary = {}  ## "def|y" -> Array[int] of x
	for c: Vector2i in now:
		if not _structs.has(c) or _structs[c] != now[c]:
			var key: String = "%s|%d" % [now[c], c.y]
			if not added.has(key):
				added[key] = [] as Array[int]
			(added[key] as Array[int]).append(c.x)
	for c: Vector2i in _structs:
		if not now.has(c):
			emit_event("bulldozed", {"def_id": _structs[c], "cell": c, "width": 1, "floor": c.y})
	_structs = now
	var keys: Array = added.keys()
	keys.sort()
	for key: String in keys:
		var xs: Array[int] = added[key] as Array[int]
		xs.sort()
		var parts: PackedStringArray = key.split("|")
		var y: int = int(parts[1])
		var start: int = xs[0]
		var prev: int = xs[0]
		for i: int in range(1, xs.size() + 1):
			if i == xs.size() or xs[i] != prev + 1:
				emit_event("placed", {"def_id": parts[0], "cell": Vector2i(start, y), "width": prev - start + 1, "floor": y})
				if i < xs.size():
					start = xs[i]
			if i < xs.size():
				prev = xs[i]


func _diff_placements() -> void:
	var seen: Dictionary = {}
	for p: TowerModel.Placement in _model.placements():
		seen[p.uid] = true
		var snap: Dictionary = _snap(p)
		if not _known.has(p.uid):
			emit_event("placed", {"def_id": p.def_id, "cell": p.cell, "width": p.width, "floor": p.cell.y, "uid": p.uid})
		else:
			var old: Dictionary = _known[p.uid]
			if snap["cars"] != old["cars"] or snap["stops"] != old["stops"] or snap["modes"] != old["modes"]:
				emit_event("lift_config_changed", {"uid": p.uid, "cars": snap["cars"], "stops": snap["stops"],
						"modes": snap["modes"], "cars_increased": int(snap["cars"]) > int(old["cars"])})
		var was_usable: bool = bool((_known.get(p.uid, {}) as Dictionary).get("usable", false))
		if snap["usable"] and not was_usable:
			emit_event("shaft_usable", {"uid": p.uid})
		_known[p.uid] = snap
	for uid: int in _known.keys():
		if not seen.has(uid):
			var old_p: Dictionary = _known[uid]
			emit_event("bulldozed", {"def_id": old_p["def_id"], "cell": old_p["cell"], "width": old_p["width"],
					"floor": (old_p["cell"] as Vector2i).y, "uid": uid})
			_known.erase(uid)
			_reachable.erase(uid)


func _on_minute(minute: int) -> void:
	var mpd: int = _sim.config.minutes_per_day
	emit_event("clock_reached", {"day": minute / mpd, "minute": minute % mpd, "population": _sim.population()})
	poll_reachability()


func _on_quarter(quarter: int, ledger: Ledger) -> void:
	emit_event("quarter_settled", {"quarter": quarter, "ledger": ledger})


func _on_tier(new_tier: int, grant: int) -> void:
	emit_event("tier_changed", {"tier": new_tier, "grant": grant})


func _on_lift_event(e: LiftEvent) -> void:
	if _sim == null:
		return
	var length: int = _sim.lifts.queue_length(e.shaft_uid, e.floor)
	if length > 0:
		emit_event("queue_seen", {"shaft": e.shaft_uid, "floor": e.floor, "length": length})
