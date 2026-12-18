class_name TutorialStager
extends RefCounted
## Scripted staging for the guided session: opening funds and clock, per-step pause policy, the funds
## floor and re-grant, `needs` preconditions (stage or skip) and the headless fast-forward.
##
## Implements: design/quick-specs/tutorial-onboarding-design.md 6.2 (pause policy), 8.1 and 8.2 (seed
## funds, start minute, headless fast-forward), 8.3 and 10 (funds floor, skip cascade, edge cases).
## Reads numbers from TutorialConfig (tutorial.json); it never overrides a sim or catalog number.
## Everything it does to the tower or the money is recorded in `scripted_log` (flagged `scripted`).
##
## The model is a TowerModel. The sim is duck-typed (Simulation or a test fake): it needs `clock.minute`,
## `config.minutes_per_day`, `speed()`, `set_speed(int)`, `step_minute()`, and the signals `minute_ticked`
## and `quarter_settled`. Missing pieces degrade to a no-op.

signal funds_regranted(amount: int, step_id: String)  ## A tutorial_grant line was posted.
signal regrant_exhausted(funds: int)  ## Below the floor with no re-grants left: hint only.
signal auto_paused(step_id: String)  ## A run_until step reached its stop and paused the sim.
signal staged(need: String)  ## A missing precondition was built after the player agreed.

const GRANT_LINE: String = "tutorial_grant"

## Callable(need: String, description: String) -> bool. The tower is the player's: nothing is built for a
## precondition unless this is set and returns true (spec 8.1). Unset means "never stage; skip the step".
var confirm_stage: Callable = Callable()
## Callable(amount: int, line: String). Posts a grant to the books; default credits the model and records
## it in the quarter ledger through `sim.settlement.record_grant` when the sim has one.
var grant_sink: Callable = Callable()
## Every scripted change: {kind: "funds_seed"|"clock_seed"|"grant"|"stage", scripted: true, ...}.
var scripted_log: Array[Dictionary] = []
## Why a step was blocked: step id -> "<need>: <why>".
var block_reasons: Dictionary = {}

var _cfg: TutorialConfig
var _controller: TutorialController
var _model: TowerModel
var _sim: Variant
var _seeded: bool = false
var _saved_speed: int = -1  ## Speed the player had before the first paused step (-1 none).
var _target: Dictionary = {}  ## {step, minute, quarter, pause, hit}; empty when the step has no stop.
var _last_step_id: String = ""
var _window_armed: bool = false  ## A T08 re-run window start was seen; its end takes the wait sample.

## Tutorial probe that takes the lift wait samples (`on_end_sample`, `rerun_*_minute`). Unset = no sampling.
var probe: TutorialProbe = null


## Wires the stager to the controller (pause policy, funds floor, needs gate). Call before start().
func _init(cfg: TutorialConfig, controller: TutorialController, model: TowerModel, sim: Variant) -> void:
	_cfg = cfg
	_controller = controller
	_model = model
	_sim = sim
	_last_step_id = cfg.order[cfg.order.size() - 1] if not cfg.order.is_empty() else ""
	controller.precondition_gate = check_precondition
	controller.step_started.connect(_on_step_started)
	controller.step_completed.connect(_on_step_left)
	controller.step_skipped.connect(_on_step_left)
	controller.finished.connect(_on_finished)
	if sim != null:
		if sim.has_signal("minute_ticked"):
			sim.minute_ticked.connect(_on_minute)
		if sim.has_signal("quarter_settled"):
			sim.quarter_settled.connect(_on_quarter)


# --- 8.2 seed ----------------------------------------------------------------------------

## Seeds the opening funds, start minute and RNG seed (seed `s_start`) once per tutorial tower. Call it
## when the guide starts or replays, never on resume. Refuses (returns false) when already seeded or when
## the tower is not pristine (anything built, or the clock past day 0), so Help in a played game never
## wipes the player's money or time.
func seed_start() -> bool:
	var seed_def: Dictionary = _cfg.seeds.get("s_start", {}) as Dictionary
	if _seeded or seed_def.is_empty() or _model == null or not _is_pristine():
		return false
	_seeded = true
	var ucfg: UtilityConfig = _sim.utilities.cfg if _sim != null and _sim.get("utilities") != null else UtilityConfig.load_default()
	if StarterCore.apply(_model, ucfg):  # pre-wired tutorial tower; funds are untouched, the seed below sets them
		scripted_log.append({"kind": "stage", "scripted": true, "need": "starter_core"})
	var funds: int = int(_cfg.globals.get(str(seed_def.get("funds_key", "")), _model.funds))
	var rng: Array = _cfg.globals_array("tutorial_start_funds_range", [])
	if rng.size() == 2:
		funds = clampi(funds, int(rng[0]), int(rng[1]))
	if funds != _model.funds:
		_model.credit(funds - _model.funds)
	scripted_log.append({"kind": "funds_seed", "scripted": true, "funds": funds})
	if _sim != null:
		var minute: int = int(_cfg.globals.get(str(seed_def.get("start_minute_key", "")), -1))
		var mpd: int = int(_sim.config.minutes_per_day)
		if minute >= 0 and minute < mpd:
			_sim.clock.minute = minute  # public field; a Simulation setter would be cleaner (see report)
			scripted_log.append({"kind": "clock_seed", "scripted": true, "minute": minute})
		var seed_key: String = str(seed_def.get("rng_key", ""))
		if _cfg.globals.has(seed_key) and _sim.config.get("rng_seed") != null:
			_sim.config.rng_seed = int(_cfg.globals[seed_key])
		if bool(seed_def.get("paused", false)):
			_sim.set_speed(0)
	return true


## True once seed_start() has applied (reset by forget_seed() for a replay on a new tower).
func is_seeded() -> bool:
	return _seeded


## Allows seed_start() again (replay starts a new tutorial tower).
func forget_seed() -> void:
	_seeded = false


func _is_pristine() -> bool:
	for pl: TowerModel.Placement in _model.placements():
		if not StarterCore.is_core_def(pl.def_id):
			return false
	var structs: Dictionary = _model.structure_cells()
	for cell: Variant in structs:
		var def_id: String = str(structs[cell])
		if def_id != "lobby" and not (def_id == "floor" and (cell as Vector2i).y == StarterCore.BASEMENT):
			return false
	return _sim == null or int(_sim.clock.minute) < int(_sim.config.minutes_per_day)


# --- 6.2 pause policy and stops -----------------------------------------------------------

func _on_step_started(id: String) -> void:
	_target = {}
	_window_armed = false
	var s: Dictionary = _cfg.step(id)
	var policy: String = str(s.get("pause", "free"))
	if _sim != null:
		match policy:
			"paused":
				if _saved_speed < 0:
					_saved_speed = int(_sim.speed())
				if int(_sim.speed()) != 0:
					_sim.set_speed(0)
			"free":
				_restore_speed()
		if policy != "free":
			_arm_target(id, s, policy == "run_until")
	check_funds_floor(id)


## Stop minute (absolute) and/or quarter the step waits for. A stop already behind the clock counts as hit
## (no instant pause).
func _arm_target(id: String, s: Dictionary, pause: bool) -> void:
	var minute: int = -1
	if s.has("stop_day") and s.has("stop_minute"):
		minute = int(s["stop_day"]) * int(_sim.config.minutes_per_day) + int(s["stop_minute"])
	var quarter: int = int(s["quarter"]) if s.has("quarter") else -1
	if minute < 0 and quarter < 0:
		return
	_target = {"step": id, "minute": minute, "quarter": quarter, "pause": pause,
			"hit": minute >= 0 and int(_sim.clock.minute) >= minute}


func _on_minute(minute: int) -> void:
	_tick_rerun_window(minute)
	if _target.is_empty() or bool(_target["hit"]):
		return
	if int(_target["minute"]) >= 0 and minute >= int(_target["minute"]):
		_reach_target()


func _on_quarter(quarter: int, _ledger: Variant) -> void:
	if _target.is_empty() or bool(_target["hit"]):
		return
	if int(_target["quarter"]) >= 0 and quarter >= int(_target["quarter"]):
		_reach_target()


func _reach_target() -> void:
	_target["hit"] = true
	if bool(_target["pause"]):
		_sim.set_speed(0)  # once; the player may unpause and the tutorial does not fight it
		auto_paused.emit(str(_target["step"]))


## Spec T08 / 10: a step with `rerun_start_minute` and `rerun_end_minute` (minute of day) is a re-run of the
## peak window. Crossing the start arms it; crossing the end takes one wait sample through the probe, which
## emits `wait_improved` (a real verdict, or `no_data` when nobody boarded, so retry_max always ends it).
func _tick_rerun_window(minute: int) -> void:
	if probe == null or _controller == null:
		return
	var id: String = _controller.current_step()
	var s: Dictionary = _cfg.step(id)
	if id.is_empty() or not s.has("rerun_start_minute") or not s.has("rerun_end_minute"):
		return
	var tod: int = minute % int(_sim.config.minutes_per_day)
	if tod == int(s["rerun_start_minute"]):
		_window_armed = true
	elif tod == int(s["rerun_end_minute"]) and _window_armed:
		_window_armed = false
		probe.sample_wait_rerun()
		# run_until step: the re-run window is the stop. Pause once at its end (the player may resume).
		if str(s.get("pause", "")) == "run_until":
			_sim.set_speed(0)
			auto_paused.emit(id)


## True when the current step has a stop (minute or quarter) that was reached.
func stop_reached() -> bool:
	return not _target.is_empty() and bool(_target["hit"])


func _restore_speed() -> void:
	if _sim != null and _saved_speed > 0 and int(_sim.speed()) == 0:
		_sim.set_speed(_saved_speed)
	_saved_speed = -1


func _on_finished(_status: String) -> void:
	_target = {}
	_restore_speed()


# --- 8.2 headless fast-forward --------------------------------------------------------------

## Steps the sim without waiting, at most `ff_max_minutes` of the current step per call, stopping at the
## step's stop minute or quarter. Deterministic: it calls the same step_minute() as real time. Returns the
## game minutes stepped (0 when the step has no stop, no sim, or the stop was reached already).
func fast_forward() -> int:
	var id: String = _controller.current_step()
	if _sim == null or id.is_empty() or _target.is_empty() or bool(_target["hit"]):
		return 0
	var cap: Variant = _cfg.param(id, "ff_max_minutes")
	var limit: int = int(cap) if cap != null else 0
	if cap == null and int(_target["minute"]) >= 0:
		# No per-press cap in the data: a minute stop is a finite distance, so go all the way to it.
		limit = int(_target["minute"]) - int(_sim.clock.minute)
	var stepped: int = 0
	# The step may complete mid-loop (a settlement satisfies its trigger), which clears _target.
	while stepped < limit and not _target.is_empty() and not bool(_target["hit"]):
		_sim.step_minute()
		stepped += 1
	return stepped


# --- 5 / 10 funds floor ----------------------------------------------------------------------

func _on_step_left(id: String, _reason: String = "") -> void:
	# A step whose trigger completes on its stop minute (T07 `noqueue`) can leave before this stager's own
	# minute handler runs; the run_until pause at that stop still happens, once.
	if not _target.is_empty() and not bool(_target["hit"]) and int(_target["minute"]) >= 0 \
			and _sim != null and int(_sim.clock.minute) >= int(_target["minute"]):
		_reach_target()
	_target = {}
	_window_armed = false
	if probe != null and str(_cfg.step(id).get("on_end_sample", "")) == "wait_baseline":
		probe.sample_wait_baseline()  # T07's peak window is measured: the T08 comparison base
	if id != _last_step_id:  # the hand-over card is not a build step
		check_funds_floor(id)
	else:
		top_up_handover()


## Spec 5: below `tutorial_funds_floor` the script grants `tutorial_regrant_amount` through a
## `tutorial_grant` line, at most `tutorial_regrant_max` times (counted in the saved tutorial state).
## Past the cap it only emits regrant_exhausted. Returns true when a grant was posted.
func check_funds_floor(step_id: String) -> bool:
	if _model == null:
		return false
	var floor_funds: int = int(_cfg.globals.get("tutorial_funds_floor", 0))
	if _model.funds >= floor_funds:
		return false
	var st: TutorialState = _controller.state
	if st.regrants >= int(_cfg.globals.get("tutorial_regrant_max", 0)):
		regrant_exhausted.emit(_model.funds)
		return false
	var amount: int = int(_cfg.globals.get("tutorial_regrant_amount", 0))
	if amount <= 0:
		return false
	st.regrants += 1
	if grant_sink.is_valid():
		grant_sink.call(amount, GRANT_LINE)
	else:
		_default_grant(amount)
	scripted_log.append({"kind": "grant", "scripted": true, "line": GRANT_LINE, "amount": amount, "step": step_id})
	funds_regranted.emit(amount, step_id)
	return true


## Spec T15: the player takes the tower over with at least `handover_min_funds`; the difference is posted
## as a `tutorial_grant` line (not counted against the re-grant cap). Returns true when a grant was posted.
func top_up_handover() -> bool:
	if _model == null:
		return false
	var missing: int = int(_cfg.globals.get("handover_min_funds", 0)) - _model.funds
	if missing <= 0:
		return false
	if grant_sink.is_valid():
		grant_sink.call(missing, GRANT_LINE)
	else:
		_default_grant(missing)
	scripted_log.append({"kind": "grant", "scripted": true, "line": GRANT_LINE, "amount": missing, "step": _last_step_id})
	funds_regranted.emit(missing, _last_step_id)
	return true


func _default_grant(amount: int) -> void:
	_model.credit(amount)
	# No dedicated ledger line exists yet: the quarter's `grants` line is the closest place (see report).
	if _sim != null and _sim.get("settlement") != null:
		_sim.settlement.record_grant(amount)


# --- 8.3 / 10 preconditions --------------------------------------------------------------------

## Controller gate. Returns "" when every `needs` of the step holds (after staging a missing one with the
## player's consent) or "needs:<name>" to skip the step. A step skipped here leaves the precondition
## unmet, so a later step needing the same thing is skipped too (skip_cascade, AC-7).
func check_precondition(step_id: String) -> String:
	for need: Variant in _cfg.step(step_id).get("needs", []):
		var name: String = str(need)
		if is_met(name):
			continue
		var why: String = _try_stage(name)
		if why.is_empty() and is_met(name):
			continue
		block_reasons[step_id] = "%s: %s" % [name, why if not why.is_empty() else "not met"]
		return "needs:" + name
	return ""


## True when the named precondition holds in the live tower and sim.
func is_met(need: String) -> bool:
	match need:
		"lift_shaft":
			return _usable_shaft_exists()
		"rated_facility":
			return _rated_facility_exists()
	return false  # an unknown name never passes silently


func _usable_shaft_exists() -> bool:
	if _model == null:
		return false
	for p: TowerModel.Placement in _model.placements_cached():
		if not p.config.is_empty() and p.floors_tall >= 2 and int(p.config.get("cars", 0)) >= 1:
			return true
	return false


func _rated_facility_exists() -> bool:
	if _model == null or _sim == null or not _sim.has_method("facility_state"):
		return false
	for p: TowerModel.Placement in _model.placements_cached():
		var fs: Variant = _sim.facility_state(p.uid)
		if fs != null and int(fs.grade) != int(FacilityState.Grade.GREY):
			return true
	return false


## Builds the precondition when staging data exists and the player agrees. Returns "" on success, else why not.
func _try_stage(need: String) -> String:
	var rule: Dictionary = _cfg.staging.get(need, {}) as Dictionary
	if rule.is_empty():
		return "cannot be staged"
	if not confirm_stage.is_valid():
		return "no confirmation available"
	if not bool(confirm_stage.call(need, str(_cfg.preconditions.get(need, need)))):
		return "declined"
	match need:
		"lift_shaft":
			return _stage_lift(rule)
	return "cannot be staged"


## Builds a usable lift: slabs for the floors above the lobby, then the shaft and its car(s), in the
## first free column. Checks cost and layout first so a failure changes nothing.
func _stage_lift(rule: Dictionary) -> String:
	var cat: FacilityCatalog = _model.catalog
	var def: FacilityDef = cat.get_def(str(rule.get("def_id", "")))
	var slab: FacilityDef = cat.get_def(str(rule.get("slab_def_id", "")))
	if def == null or slab == null:
		return "unknown item"
	var floors: int = maxi(int(rule.get("floors", 2)), 2)
	var cars: int = maxi(int(rule.get("cars", 1)), 1)
	var x_from: int = cat.start_lobby_x
	var x_to: int = cat.start_lobby_x + cat.start_lobby_width - def.width
	for x: int in range(x_from, x_to + 1):
		var slabs: Array[Vector2i] = []
		var ok: bool = true
		for y: int in range(0, floors):
			for cx: int in range(x, x + def.width):
				var c := Vector2i(cx, y)
				if _model.placement_at(c) != null:
					ok = false
				elif _model.structure_at(c).is_empty():
					if y == 0:
						ok = false  # no lobby here
					else:
						slabs.append(c)
		if not ok:
			continue
		var cost: int = slabs.size() * slab.cost + _model.shaft_cost(def, floors, cars)
		if _model.funds < cost:
			return "not enough funds"
		return _build_lift(def.id, slab.id, Vector2i(x, 0), floors, cars, slabs, cost)
	return "no free column"


func _build_lift(def_id: String, slab_id: String, origin: Vector2i, floors: int, cars: int,
		slabs: Array[Vector2i], cost: int) -> String:
	if not slabs.is_empty() and _model.place_many(slab_id, slabs) != slabs.size():
		return "floor slab refused"
	var r: TowerModel.Result = _model.place_shaft(def_id, origin, floors)
	if r != TowerModel.Result.OK:
		return TowerModel.result_text(r)
	if cars > 1:
		var shaft: TowerModel.Placement = _model.shaft_at(origin)
		if shaft != null:
			_model.set_shaft_cars(shaft.uid, cars)
	scripted_log.append({"kind": "stage", "scripted": true, "need": "lift_shaft", "cell": origin, "cost": cost})
	staged.emit("lift_shaft")
	return ""
