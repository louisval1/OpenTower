class_name TutorialProbe
extends RefCounted
## Read-only bridge from sim and UI signals to the tutorial's event names.
##
## Implements: design/quick-specs/tutorial-onboarding-design.md section 6.1. The probe never changes
## sim or tower state (it only asks the sim to refresh its reachability flags). Events with no signal yet
## (source "new") are fed in through emit_event() by the code that owns them.
##
## Sim hooks in use (PR 72): Simulation.reachability_changed / is_facility_reachable /
## refresh_reachability drive `facility_reachable`; Simulation.lift_avg_wait_tower_s drives the derived
## `wait_improved` through sample_wait_baseline() / sample_wait_rerun().
##
## Still missing signals (source "new", no emitter exists yet; the owning UI must call emit_event):
## person_selected, facility_panel_opened, tower_report_tab, requirement_row_inspected,
## feed_row_jumped, wish_opened/granted/dismissed/expired (wish UI),
## camera_moved, hud_numbers_inspected, continue_pressed, stress_overlay_toggled (overlay not built).
## No longer missing: undone (TowerModel.undone), lunch_served (Simulation.lunch_served), reachability (was a per-poll planner call) and the tower-wide lift wait sample.
##
## Signal `event_emitted(event, payload)` is the only output. Tests inject a probe and call emit_event().

signal event_emitted(event: String, payload: Dictionary)

## Every legal event name -> where it comes from. "existing": mapped here from a signal or model diff;
## "derived": computed by the staging scripts, fed through emit_event(); "new": needs a UI or sim signal.
const EVENTS: Dictionary = {
	"placed": "existing", "bulldozed": "existing", "undone": "existing", "funds_changed": "existing",
	"facility_reachable": "existing", "shaft_usable": "existing", "lift_config_changed": "existing",
	"lift_overlay_toggled": "existing", "queue_seen": "existing", "clock_reached": "existing",
	"person_selected": "new", "facility_panel_opened": "new", "quarter_settled": "existing",
	"tower_report_toggled": "existing", "finance_report_toggled": "existing",
	"tower_report_tab": "new", "requirement_row_inspected": "new", "tier_changed": "existing",
	"feed_row_jumped": "new", "wish_opened": "new", "wish_granted": "new", "wish_dismissed": "new",
	"wish_expired": "new", "lunch_served": "existing", "camera_moved": "new", "hud_numbers_inspected": "new",
	"continue_pressed": "new", "stress_overlay_toggled": "new", "wait_improved": "derived",
}

var _model: TowerModel
var _sim: Simulation
var _structs: Dictionary = {}  ## Vector2i -> def id, last seen
var _known: Dictionary = {}  ## placement uid -> {def_id, cars, stops, modes, usable}
var _reachable: Dictionary = {}  ## placement uid -> true once facility_reachable fired
var _wait_baseline_s: float = 0.0  ## Tower wait sampled at the T07 peak window; 0.0 = none yet.
var _numbers_seen: Dictionary = {}  ## which -> true for hud_numbers_inspected (distinct count for T01).
var _wait_tries: int = 0  ## Re-run verdicts emitted since the baseline was taken.
var _prev_ratings: Dictionary = {}  ## placement uid -> {score, grade} at the previous settlement (T12 baseline).
var _tracked_uid: int = -1  ## Lowest-scoring rated facility at the previous settlement; the T12 subject.
var _settlements: int = 0  ## Settlements seen that had a previous one to compare with.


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
	model.undone.connect(_on_undone)


## Starts watching a simulation (clock, quarters, tiers, lift events, reachability).
func bind_simulation(sim: Simulation) -> void:
	_sim = sim
	_wait_baseline_s = 0.0
	_wait_tries = 0
	_prev_ratings.clear()
	_tracked_uid = -1
	_settlements = 0
	sim.reachability_changed.connect(_on_reachability_changed)
	sim.minute_ticked.connect(_on_minute)
	sim.quarter_settled.connect(_on_quarter)
	sim.tier_changed.connect(_on_tier)
	sim.lift_event.connect(_on_lift_event)
	sim.lunch_served.connect(_on_lunch_served)


## Connects the HUD's overlay/report toggles and inspection signals. `hud` is any object with those signals.
func bind_hud(hud: Object) -> void:
	if hud.has_signal("lift_overlay_toggled"):
		hud.connect("lift_overlay_toggled", func(on: bool) -> void: emit_event("lift_overlay_toggled", {"on": on}))
	if hud.has_signal("tower_report_toggled"):
		hud.connect("tower_report_toggled", func(on: bool) -> void: emit_event("tower_report_toggled", {"on": on}))
	if hud.has_signal("finance_report_toggled"):
		hud.connect("finance_report_toggled", func(on: bool) -> void: emit_event("finance_report_toggled", {"on": on}))
	# Inspection events; each is guarded so a HUD without the signal still binds.
	_numbers_seen.clear()
	if hud.has_signal("hud_numbers_inspected"):
		hud.connect("hud_numbers_inspected", _on_numbers_inspected)
	if hud.has_signal("person_selected"):
		hud.connect("person_selected", func(uid: int, tint: int) -> void: emit_event("person_selected", {"uid": uid, "tint": tint}))
	if hud.has_signal("facility_panel_viewed"):
		hud.connect("facility_panel_viewed", func(uid: int, def_id: String, visible_s: float) -> void:
			emit_event("facility_panel_opened", {"uid": uid, "def_id": def_id, "visible_s": visible_s}))
	if hud.has_signal("tower_report_tab"):
		hud.connect("tower_report_tab", func(tab: StringName) -> void: emit_event("tower_report_tab", {"tab": String(tab)}))
	if hud.has_signal("requirement_row_inspected"):
		hud.connect("requirement_row_inspected", func(row: StringName) -> void: emit_event("requirement_row_inspected", {"row_id": String(row)}))
	if hud.has_signal("continue_pressed"):
		hud.connect("continue_pressed", func() -> void: emit_event("continue_pressed"))


## hud_numbers_inspected carries `which` and `distinct` (different numbers inspected so far; T01's trigger
## needs distinct >= min_numbers).
func _on_numbers_inspected(which: StringName) -> void:
	_numbers_seen[String(which)] = true
	emit_event("hud_numbers_inspected", {"which": String(which), "distinct": _numbers_seen.size()})


## Disconnects from the model and simulation.
func unbind() -> void:
	if _model != null and _model.changed.is_connected(_on_model_changed):
		_model.changed.disconnect(_on_model_changed)
		_model.funds_changed.disconnect(_on_funds_changed)
	if _model != null and _model.undone.is_connected(_on_undone):
		_model.undone.disconnect(_on_undone)
	if _sim != null and _sim.minute_ticked.is_connected(_on_minute):
		_sim.minute_ticked.disconnect(_on_minute)
		_sim.quarter_settled.disconnect(_on_quarter)
		_sim.tier_changed.disconnect(_on_tier)
		_sim.lift_event.disconnect(_on_lift_event)
	if _sim != null and _sim.lunch_served.is_connected(_on_lunch_served):
		_sim.lunch_served.disconnect(_on_lunch_served)
	if _sim != null and _sim.reachability_changed.is_connected(_on_reachability_changed):
		_sim.reachability_changed.disconnect(_on_reachability_changed)
	_model = null
	_sim = null


## Asks the sim to refresh its reachable flags (emitting reachability_changed for each flip, which
## becomes `facility_reachable`), then sweeps is_facility_reachable for facilities already reachable
## that have not fired. Runs on every model change; the UI may call it while the sim is paused.
func poll_reachability() -> void:
	if _sim == null or _model == null:
		return
	_sim.refresh_reachability()
	for p: TowerModel.Placement in _model.placements():
		if not _reachable.has(p.uid) and _sim.is_facility_reachable(p.uid):
			_fire_reachable(p.uid)


## Records the tower-wide lift wait (Simulation.lift_avg_wait_tower_s) as the T07 baseline and resets the
## try counter. Returns the sample; 0.0 means nobody has boarded yet, which is stored as "no baseline".
func sample_wait_baseline() -> float:
	_wait_tries = 0
	_wait_baseline_s = _sim.lift_avg_wait_tower_s() if _sim != null else 0.0
	return _wait_baseline_s


## Samples the wait again after a re-run of the peak window and emits `wait_improved` with
## {gain_pct, tries, baseline_s, wait_s, reason}; gain_pct is percent lower than the baseline (negative =
## worse), reason is "verdict". A 0.0 sample on either side (no boardings, or no baseline) is a try with
## reason "no_data" and gain_pct 0.0, so `retry_max` is still reached and the step never gets stuck
## (spec 10). Returns false only without a sim (nothing is emitted).
func sample_wait_rerun() -> bool:
	if _sim == null:
		return false
	var now_s: float = _sim.lift_avg_wait_tower_s()
	_wait_tries += 1
	if now_s <= 0.0 or _wait_baseline_s <= 0.0:
		return emit_event("wait_improved", {"gain_pct": 0.0, "tries": _wait_tries,
				"baseline_s": _wait_baseline_s, "wait_s": maxf(now_s, 0.0), "reason": "no_data"})
	return emit_event("wait_improved", {"gain_pct": (_wait_baseline_s - now_s) / _wait_baseline_s * 100.0,
			"tries": _wait_tries, "baseline_s": _wait_baseline_s, "wait_s": now_s, "reason": "verdict"})


func _on_reachability_changed(uid: int, reachable: bool) -> void:
	if reachable:
		_fire_reachable(uid)
	else:
		_reachable.erase(uid)  # a regained route fires again


func _fire_reachable(uid: int) -> void:
	if _model == null or _reachable.has(uid):
		return
	var p: TowerModel.Placement = _model.placement(uid)
	if p == null:
		return
	var def: FacilityDef = _model.catalog.get_def(p.def_id)
	if def == null or def.is_shaft():
		return
	_reachable[uid] = true
	emit_event("facility_reachable", {"uid": uid, "def_id": p.def_id, "floor": p.cell.y})


func _snap(p: TowerModel.Placement) -> Dictionary:
	var cfg: Dictionary = p.config
	return {"def_id": p.def_id, "cell": p.cell, "width": p.width, "cars": int(cfg.get("cars", 0)),
			"stops": cfg.get("stops", []), "modes": cfg.get("modes", {}),
			"usable": p.config.has("cars") and p.floors_tall >= 2 and int(cfg.get("cars", 0)) >= 1}


func _on_funds_changed(funds: int) -> void:
	emit_event("funds_changed", {"funds": funds})


func _on_undone() -> void:
	emit_event("undone", {})


func _on_lunch_served(uid: int, def_id: String) -> void:
	emit_event("lunch_served", {"uid": uid, "def_id": def_id})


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
			# Runs separated only by cells that already hold the same structure (e.g. the starter core's shaft
			# slab) are one drag to the player: bridge the gap so the run width is not split by the pre-built cells.
			if i < xs.size() and xs[i] != prev + 1 and _bridged(now, parts[0], y, prev + 1, xs[i] - 1):
				prev = xs[i]
				continue
			if i == xs.size() or xs[i] != prev + 1:
				emit_event("placed", {"def_id": parts[0], "cell": Vector2i(start, y), "width": prev - start + 1, "floor": y})
				if i < xs.size():
					start = xs[i]
			if i < xs.size():
				prev = xs[i]


## True when every cell x in [x_from, x_to] on floor y already holds `def_id`.
func _bridged(now: Dictionary, def_id: String, y: int, x_from: int, x_to: int) -> bool:
	for x: int in range(x_from, x_to + 1):
		if str(now.get(Vector2i(x, y), "")) != def_id:
			return false
	return true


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


## Emits `quarter_settled` with the derived T12 fields (spec 4 T12). The sim's payload is only
## {quarter, ledger}, so they are computed here from public sim state at each settlement:
##   tracked facility = the lowest-scoring rated (non-grey) facility at the PREVIOUS settlement
##                      (the "lowest settled score" the player was told to fix);
##   score_gain       = its FacilityState.last_score now minus then (0.0 with no baseline or if it was removed,
##                      in which case the best gain among surviving rated facilities is used);
##   grade_improved   = its grade rank rose (red < amber < green), same fallback;
##   attempts         = settlements compared so far (the first settlement after the baseline is attempt 1).
## The retry/replay mechanism (spec 8.3 snapshot) is not built, so the first settlement after the baseline is
## accepted by `retry_max` and T12 never blocks (spec: "never block").
func _on_quarter(quarter: int, ledger: Ledger) -> void:
	var now: Dictionary = _rate_snapshot()
	var gain: float = 0.0
	var improved: bool = false
	if not _prev_ratings.is_empty():
		_settlements += 1
		var pick: Array = [_tracked_uid] if now.has(_tracked_uid) and _prev_ratings.has(_tracked_uid) else now.keys()
		var first: bool = true
		for uid: Variant in pick:
			if not _prev_ratings.has(uid):
				continue
			var before: Dictionary = _prev_ratings[uid]
			var after: Dictionary = now[uid]
			var g: float = float(after["score"]) - float(before["score"])
			gain = g if first else maxf(gain, g)
			first = false
			improved = improved or _grade_rank(int(after["grade"])) > _grade_rank(int(before["grade"]))
	emit_event("quarter_settled", {"quarter": quarter, "ledger": ledger, "score_gain": gain,
			"grade_improved": improved, "attempts": maxi(_settlements, quarter if not _prev_ratings.is_empty() else 0),
			"facility_uid": _tracked_uid})
	_prev_ratings = now
	_tracked_uid = -1
	var low: float = INF
	for uid: Variant in now:
		if float(now[uid]["score"]) < low:
			low = float(now[uid]["score"])
			_tracked_uid = int(uid)


## uid -> {score, grade} for every rated (non-grey) facility, read from Simulation.facility_state.
func _rate_snapshot() -> Dictionary:
	var out: Dictionary = {}
	if _sim == null or _model == null:
		return out
	for p: TowerModel.Placement in _model.placements():
		var fs: FacilityState = _sim.facility_state(p.uid)
		if fs != null and fs.grade != FacilityState.Grade.GREY:
			out[p.uid] = {"score": fs.last_score, "grade": int(fs.grade)}
	return out


static func _grade_rank(grade: int) -> int:
	match grade:
		FacilityState.Grade.GREEN:
			return 3
		FacilityState.Grade.AMBER:
			return 2
		FacilityState.Grade.RED:
			return 1
	return 0


func _on_tier(new_tier: int, grant: int) -> void:
	emit_event("tier_changed", {"tier": new_tier, "grant": grant})


func _on_lift_event(e: LiftEvent) -> void:
	if _sim == null:
		return
	var length: int = _sim.lifts.queue_length(e.shaft_uid, e.floor)
	if length > 0:
		emit_event("queue_seen", {"shaft": e.shaft_uid, "floor": e.floor, "length": length})
