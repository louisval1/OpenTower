class_name TutorialController
extends RefCounted
## Drives the guided first session: step order, triggers, gates, skip, end, resume and replay.
##
## Implements: design/quick-specs/tutorial-onboarding-design.md sections 4 (steps), 6.1 (events),
## 8.3 (skip, resume, replay) and 9 (gates). Pure logic: it reads events from an injected
## TutorialProbe and never touches the sim, the tower or any UI. The UI listens to the signals.
##
## Step transitions (the only legal ones):
##   (none) -> ACTIVE(step)            start(), resume()
##   ACTIVE(step) -> ACTIVE(next)      trigger satisfied, or skip_step()
##   ACTIVE(step) -> COMPLETED         last step done or skipped
##   ACTIVE -> LEFT                    end_guide()
##   any -> ACTIVE(first step)         replay()
## A step whose `requires` capability is unavailable is skipped on entry (reason "gated"), never shown.

signal step_started(step_id: String)
signal step_completed(step_id: String)
signal step_skipped(step_id: String, reason: String)  ## reason: "gated", "player", "known" or "needs:<precondition>"
signal finished(status: String)  ## TutorialState.COMPLETED or TutorialState.LEFT

var state: TutorialState
var _cfg: TutorialConfig
var _probe: TutorialProbe
var _caps: TutorialCapabilities
var _trigger: TutorialTrigger
var _step_elapsed_s: float = 0.0
## Events of this guide run that a later step may replay on entry (`replay_history` in the data), e.g. a
## report opened before T11 (spec 10). event name -> Array of payloads, in arrival order.
var _history: Dictionary = {}
var _known: Array[String] = []  ## Steps passed through without running on a fast replay.
## Optional Callable(step_id: String) -> String. Returns "" when the step's `needs` hold (the stager may
## build a missing one first) or a skip reason such as "needs:lift_shaft". Unset means no check.
var precondition_gate: Callable = Callable()


## Injects the config, the event probe, the capability registry and (optionally) a saved state.
func _init(cfg: TutorialConfig, probe: TutorialProbe, caps: TutorialCapabilities,
		saved: TutorialState = null) -> void:
	_cfg = cfg
	_probe = probe
	_caps = caps
	state = saved if saved != null else TutorialState.new()
	_probe.event_emitted.connect(_on_event)


## Id of the step being played ("" when not active).
func current_step() -> String:
	return state.step_id if state.status == TutorialState.ACTIVE else ""


## True once the current step has been on screen for skip_after_s real seconds.
func can_skip() -> bool:
	return state.status == TutorialState.ACTIVE and _step_elapsed_s >= float(_cfg.globals.get("skip_after_s", 10))


## Real seconds on the current step; call once per frame with the real delta.
func tick(delta: float) -> void:
	if state.status == TutorialState.ACTIVE:
		_step_elapsed_s += delta
		state.wait_used_s += delta if _cfg.step(state.step_id).get("pause", "") == "run_until" else 0.0


## Begins the guide at the first step that is not done. No-op when disabled in the data.
func start() -> void:
	if not _cfg.enabled or _cfg.order.is_empty():
		return
	state.status = TutorialState.ACTIVE
	state.data_version = _cfg.data_version
	state.step_id = ""
	_history.clear()
	_enter_next(-1)


## Resumes a loaded state at the start of its saved step (spec 8.3). Returns false when nothing to resume.
func resume() -> bool:
	state.reconcile(_cfg.order, _cfg.data_version)
	if state.status != TutorialState.ACTIVE:
		return false
	_enter(state.step_id)
	return true


## Skips the current step once can_skip() allows it. Returns true when a step was skipped.
func skip_step() -> bool:
	if not can_skip():
		return false
	_skip_current("player")
	return true


## Leaves the guide; the tower is kept (state LEFT).
func end_guide() -> void:
	if state.status != TutorialState.ACTIVE:
		return
	state.status = TutorialState.LEFT
	state.step_id = ""
	_trigger = null
	finished.emit(state.status)


## Starts over. With `replay_fast` in the data, steps completed before are passed through as known.
func replay() -> void:
	_known.clear()
	if bool(_cfg.globals.get("replay_fast", false)):
		_known = state.completed.duplicate()
	_history.clear()
	var fresh := TutorialState.new()
	fresh.seen_tips = state.seen_tips
	state = fresh
	start()


func _on_event(event: String, payload: Dictionary) -> void:
	if state.status != TutorialState.ACTIVE:
		return
	_record(event, payload)
	if _trigger == null:  # also true while a step is being left: re-entrant events (TP-9) are ignored
		return
	if _trigger.feed(event, payload):
		_complete_current()


## Completes the current step exactly once. The trigger is dropped first so that anything the
## step_completed handlers do (a funds re-grant fires funds_changed) cannot complete the step again.
func _complete_current() -> void:
	var done: String = state.step_id
	_trigger = null
	state.completed.append(done)
	step_completed.emit(done)
	if state.status == TutorialState.ACTIVE and state.step_id == done:
		_enter_next(_cfg.order.find(done))


## Keeps the events some step asked to replay (`replay_history`), for this guide run only.
func _record(event: String, payload: Dictionary) -> void:
	for id: String in _cfg.order:
		if (_cfg.step(id).get("replay_history", []) as Array).has(event):
			if not _history.has(event):
				_history[event] = []
			(_history[event] as Array).append(payload)
			return


## Feeds the step's `replay_history` events to its fresh trigger. Returns true when that completed it.
func _replay_history(id: String) -> bool:
	for event: Variant in _cfg.step(id).get("replay_history", []):
		for payload: Variant in _history.get(str(event), []):
			if _trigger.feed(str(event), payload as Dictionary):
				_complete_current()
				return true
	return false


func _skip_current(reason: String) -> void:
	var id: String = state.step_id
	_trigger = null
	state.skipped.append(id)
	step_skipped.emit(id, reason)
	_enter_next(_cfg.order.find(id))


## Moves to the first step after index `from` that is not done; gated steps are skipped on the way.
func _enter_next(from: int) -> void:
	for i: int in range(from + 1, _cfg.order.size()):
		var id: String = _cfg.order[i]
		if state.is_done(id):
			continue
		if _known.has(id):
			state.completed.append(id)
			step_skipped.emit(id, "known")
			continue
		if not _caps.has_all(_cfg.step(id).get("requires", []) as Array):
			state.skipped.append(id)
			step_skipped.emit(id, "gated")
			continue
		var blocked: String = _unmet_needs(id)
		if not blocked.is_empty():
			state.skipped.append(id)
			step_skipped.emit(id, blocked)
			continue
		_enter(id)
		return
	state.status = TutorialState.COMPLETED
	state.step_id = ""
	_trigger = null
	finished.emit(state.status)


## "" when the step may start, else the skip reason from the precondition gate (e.g. "needs:lift_shaft").
func _unmet_needs(id: String) -> String:
	if not precondition_gate.is_valid() or (_cfg.step(id).get("needs", []) as Array).is_empty():
		return ""
	return str(precondition_gate.call(id))


func _enter(id: String) -> void:
	state.step_id = id
	state.snapshot_id = ""
	_step_elapsed_s = 0.0
	var resolver: Callable = func(name: String) -> Variant: return _cfg.param(id, name)
	_trigger = TutorialTrigger.build(_with_extra_triggers(id), resolver)
	step_started.emit(id)
	if _trigger != null and state.step_id == id:
		_replay_history(id)


## The step's trigger tree with every `extra_triggers` entry whose capability is available added as one
## more required branch (spec 4, T09: "also toggle the Stress overlay"; without the capability the base
## trigger alone completes the step).
func _with_extra_triggers(id: String) -> Dictionary:
	var s: Dictionary = _cfg.step(id)
	var base: Dictionary = s.get("trigger", {}) as Dictionary
	var kids: Array = []
	for extra: Variant in s.get("extra_triggers", []):
		var e: Dictionary = extra as Dictionary
		if _caps.has(str(e.get("capability", ""))) and not (e.get("all", []) as Array).is_empty():
			kids.append({"all": (e["all"] as Array).duplicate(true)})
	if kids.is_empty():
		return base
	return {"all": [base] + kids}
