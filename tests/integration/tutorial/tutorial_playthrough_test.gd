extends GdUnitTestSuite
## Guided first session, played end to end with the REAL TutorialHost / Controller / Probe / Stager on a real
## Simulation and TowerModel (shipping facilities.json, simulation.json, tutorial.json).
## Spec: design/quick-specs/tutorial-onboarding-design.md section 4 (steps), 5 (stuck), 6 (triggers, pause),
## 8.3 (skip, replay), 9 (gates), 10 (edge cases). Story type: Integration (BLOCKING).
## Report: production/qa/tutorial-playthrough.md.
##
## The "player" acts only through public APIs: TowerModel place*/set_shaft_*, Simulation set_speed and
## step_minute (a frame loop stand-in), the Hud signals (FakeHud carries the same signal names, checked against
## the real Hud script) and the BuildController selection signal. Events whose signal does not exist yet are fed
## with probe.emit_event and listed in SYNTHETIC; those steps are "not provable in-game".
##
## A test whose name starts with test_bug_ asserts the INTENDED behaviour and fails today: it is the repro.

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const MPD: int = 1440
const ALL_CAPS: Array[String] = ["problem_feed", "stress_overlay", "tenant_wishes"]
const X0: int = 30  ## lobby x
const LOBBY_W: int = 60
const SHAFT_X: int = 80
const CORE_CLEAR_X: int = 22  ## offset past the starter core's Utility Shaft (x 50-51, floors -1..8)
const TOP: int = 6  ## t06_target_floor
## Order in tutorial.json (t16 sits between t09 and t11, t10 is gated).
const LIVE_ORDER: Array[String] = ["t01", "t02", "t03", "t04", "t05", "t06", "t07", "t08", "t09", "t16",
		"t11", "t12", "t13", "t15"]


class FakeHud extends Node:
	signal lift_overlay_toggled(on: bool)
	signal tower_report_toggled(on: bool)
	signal finance_report_toggled(on: bool)
	signal camera_moved(rect: Rect2)

	func get_ui_target(_id: StringName) -> Control:
		return null

	func get_reveal_path(_id: StringName) -> Array[StringName]:
		return [] as Array[StringName]


class FakeBuilder extends Node:
	signal selection_changed(p: TowerModel.Placement)


var _model: TowerModel
var _sim: Simulation
var _hud: FakeHud
var _builder: FakeBuilder
var _host: TutorialHost
var _log: Array[String] = []  ## "started:t01", "completed:t01", "skipped:t10:gated"
var _events: Array[String] = []
var _synthetic: Array[String] = []  ## step ids that needed probe.emit_event for a missing signal
var _autopauses: Array[String] = []
var _finished: Array[String] = []
var _rich: bool = false  ## true: the player has the money for a tower that really queues


func before_test() -> void:
	_model = TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	_sim = Simulation.new(_model, SimConfig.load_from_file(SIM_PATH))
	_hud = auto_free(FakeHud.new())
	_builder = auto_free(FakeBuilder.new())
	_log.clear()
	_events.clear()
	_synthetic.clear()
	_autopauses.clear()
	_finished.clear()
	_rich = false


## Host with the real capability probe paths (problem_feed, stress_overlay, tenant_wishes absent) unless `caps`.
func _make_host(caps: TutorialCapabilities = null) -> void:
	_host = auto_free(TutorialHost.new())
	add_child(_host)
	_host.setup(_hud, _model, _sim, _builder, null, caps)
	var c: TutorialController = _host.controller
	c.step_started.connect(func(id: String) -> void: _log.append("started:" + id))
	c.step_completed.connect(func(id: String) -> void: _log.append("completed:" + id))
	c.step_skipped.connect(func(id: String, r: String) -> void: _log.append("skipped:%s:%s" % [id, r]))
	c.finished.connect(func(s: String) -> void: _finished.append(s))
	_host.probe.event_emitted.connect(func(e: String, _p: Dictionary) -> void: _events.append(e))


## Help pressed: starts (or replays) the guide and listens to the stager's auto pause.
func _help() -> void:
	_host.on_help_requested()
	if _host.stager != null and not _host.stager.auto_paused.is_connected(_on_autopause):
		_host.stager.auto_paused.connect(_on_autopause)


func _on_autopause(id: String) -> void:
	_autopauses.append(id)


func _all_caps() -> TutorialCapabilities:
	return TutorialCapabilities.fixed(ALL_CAPS, ALL_CAPS)


func _step() -> String:
	return _host.controller.current_step()


func _expect_step(id: String) -> void:
	assert_str(_step()).override_failure_message("expected the guide on %s" % id).is_equal(id)


# --- player actions (public APIs only) -----------------------------------------------------------

func _row(def_id: String, y: int, x: int, count: int) -> int:
	var cells: Array[Vector2i] = []
	for i: int in range(count):
		cells.append(Vector2i(x + i, y))
	return _model.place_many(def_id, cells)


## Cells of a run not already built (the starter core pre-lays its shaft slab on floors 1..N).
func _unbuilt(def_id: String, y: int, x: int, count: int) -> int:
	var structs: Dictionary = _model.structure_cells()
	var n: int = 0
	for i: int in range(count):
		if str(structs.get(Vector2i(x + i, y), "")) != def_id:
			n += 1
	return n


func _floor_row(y: int) -> void:
	var expected: int = _unbuilt("floor", y, X0, LOBBY_W)
	assert_int(_row("floor", y, X0, LOBBY_W)).is_equal(expected)


func _place(def_id: String, cell: Vector2i) -> void:
	assert_int(_model.place(def_id, cell)).override_failure_message("place %s at %s" % [def_id, cell]) \
			.is_equal(TowerModel.Result.OK)


func _shaft_uid() -> int:
	return _model.placement_at(Vector2i(SHAFT_X, 0)).uid


func _office_uid(cell: Vector2i) -> int:
	return _model.placement_at(cell).uid


## The player presses a speed and the frame loop steps minutes until the sim is paused (the tutorial's auto
## pause, a paused step entry, or a reached stop) or `max_min` passed. Returns minutes stepped.
func _run_at(speed: int, max_min: int) -> int:
	_sim.set_speed(speed)
	var n: int = 0
	while _sim.speed() > 0 and n < max_min:
		_sim.step_minute()
		n += 1
	return n


## Steps minutes until the controller leaves `id` (or `max_min`). Does not look at the speed.
func _step_until_leaves(id: String, max_min: int) -> int:
	var n: int = 0
	while _step() == id and n < max_min:
		_sim.step_minute()
		n += 1
	return n


func _emit(event: String, payload: Dictionary = {}) -> void:
	_host.probe.emit_event(event, payload)


func _synth(id: String) -> void:
	if not _synthetic.has(id):
		_synthetic.append(id)


## Fastest rung of the speed ladder (read from simulation.json, two-clock pace: 16 = x4 on the HUD).
func _top_speed() -> int:
	return int(_sim.config.speeds[_sim.config.speeds.size() - 1])


## The ladder's default rung (HUD "Normal x1").
func _default_speed() -> int:
	return _sim.config.default_speed


func _minute() -> int:
	return int(_sim.clock.minute)


# --- one handler per step: do what the player does, assert the guide moved on at the right moment -------

func _do(id: String) -> void:
	call("_do_" + id)


func _do_t01() -> void:
	_expect_step("t01")
	assert_int(_model.funds).is_equal(int(_host.config.globals["tutorial_start_funds"]))
	assert_int(_minute()).is_equal(int(_host.config.globals["tutorial_start_minute"]))
	assert_int(_sim.speed()).is_equal(0)
	_host.camera_tick(1.0)  # past the camera settle window (the gate ignores layout settling)
	_hud.camera_moved.emit(Rect2(0, 0, 100, 100))  # real HUD signal
	_expect_step("t01")  # needs the numbers too
	_synth("t01")  # hud_numbers_inspected has no emitter yet
	_emit("hud_numbers_inspected", {"distinct": 1})
	_expect_step("t01")  # 2 of 5 numbers
	_emit("hud_numbers_inspected", {"distinct": 2})
	_expect_step("t02")


func _do_t02() -> void:
	# 29 cells is below t02_min_cells (30): the step must not accept it.
	# (the starter core's pre-built slab inside the run is bridged by the probe, so it still counts as 29.)
	var first: int = _unbuilt("floor", 1, X0, 29)
	assert_int(_row("floor", 1, X0, 29)).is_equal(first)
	_expect_step("t02")
	var rest: int = _unbuilt("floor", 1, X0 + 29, LOBBY_W - 29)
	assert_int(_row("floor", 1, X0 + 29, LOBBY_W - 29)).is_equal(rest)  # one drag of 31 more cells
	_expect_step("t03")


func _do_t03() -> void:
	_place("office", Vector2i(X0, 1))
	_expect_step("t04")


func _do_t04() -> void:
	_floor_row(2)
	_place("office", Vector2i(X0, 2))
	_expect_step("t04")  # unreachable floor 2, no stairs
	var o2: int = _office_uid(Vector2i(X0, 2))
	assert_bool(_sim.is_facility_reachable(o2)).is_false()
	_place("stairs", Vector2i(60, 0))  # lobby -> floor 1
	_expect_step("t04")  # floor 1 reachable, floor 2 office is not
	assert_bool(_sim.is_facility_reachable(_office_uid(Vector2i(X0, 1)))).is_true()
	_place("stairs", Vector2i(66, 1))  # floor 1 -> floor 2
	assert_bool(_sim.is_facility_reachable(o2)).is_true()
	_expect_step("t05")


func _do_t05() -> void:
	# Player presses 10x; the stager pauses once at day 1 09:00 and the clock trigger completes the step.
	var stop: int = MPD + int(_host.config.param("t05", "stop_minute"))
	var used: int = _run_at(_top_speed(), 2000)
	assert_int(_minute()).is_equal(stop)
	assert_int(used).is_equal(stop - int(_host.config.globals["tutorial_start_minute"]))
	assert_int(_sim.speed()).is_equal(0)
	assert_int(_sim.population()).is_greater_equal(1)
	_expect_step("t06")


func _do_t06() -> void:
	for y: int in range(3, TOP + 1):
		_floor_row(y)
	assert_int(_model.place_shaft("lift", Vector2i(SHAFT_X, 0), TOP + 1)).is_equal(TowerModel.Result.OK)
	_expect_step("t06")  # lift is usable, no office on floor 5+ yet
	_place("office", Vector2i(X0, TOP))
	_expect_step("t07")


func _do_t07() -> void:
	assert_bool(_host.stager.is_met("lift_shaft")).is_true()
	if _rich:
		# What a tower needs for a queue of 4 at one lobby stop (measured: about 15 offices on one car).
		_model.credit(600000)
		for f: int in [TOP, TOP - 1, TOP - 2]:
			for i: int in range(5):
				_model.place("office", Vector2i(X0 + 9 * i + (4 if i >= 2 else 0), f))
	else:
		# tutorial_extra_floor_offices (2) are not scripted by any code, so the player adds them.
		_place("office", Vector2i(X0 + 9, TOP))
		_place("office", Vector2i(X0 + CORE_CLEAR_X, TOP))
	_hud.lift_overlay_toggled.emit(true)
	_expect_step("t07")  # overlay on, no queue yet
	var stop: int = MPD + int(_host.config.param("t07", "stop_minute"))
	_run_at(_top_speed(), 2000)
	if _rich and _step() != "t07":
		# New tenants now walk in within minutes of the offices being placed (first move-in delay), so the
		# real queue of 4 can form and complete T07 before its stop minute. That is the success path.
		assert_array(_synthetic).not_contains(["t07"])
		_log.append("note:t07_real_queue_completed_before_stop_minute")
		_expect_step("t08")
		return
	assert_int(_minute()).override_failure_message("T07 must auto-pause at its stop minute").is_equal(stop)
	assert_int(_sim.speed()).is_equal(0)
	assert_array(_autopauses).contains(["t07"])
	if _rich and _step() == "t07":
		# New offices fill on the next 06:00; the player resumes and watches mornings until a queue of 4 forms.
		var t0: int = _minute()
		_sim.set_speed(_top_speed())
		_step_until_leaves("t07", 12 * MPD)
		_sim.set_speed(0)
		_log.append("note:t07_queue_after_%d_game_minutes_resumed" % (_minute() - t0))
	elif _step() == "t07":
		# Spec 10 wants the step to complete at the stop minute when no queue formed. It does not, so the
		# player waits out skip_after_s and skips (the only exit); see test_bug_t07_*.
		_log.append("note:t07_no_queue_at_stop_player_skipped")
		_host.controller.tick(float(_host.config.globals["skip_after_s"]) + 0.1)
		assert_bool(_host.controller.skip_step()).is_true()
	_expect_step("t08")


func _do_t08() -> void:
	assert_bool(_host.stager.is_met("lift_shaft")).is_true()
	var waits: Array[Dictionary] = []
	_host.probe.event_emitted.connect(func(e: String, p: Dictionary) -> void:
		if e == "wait_improved":
			waits.append(p))
	assert_int(_model.set_shaft_cars(_shaft_uid(), 2)).is_equal(TowerModel.Result.OK)
	_expect_step("t08")  # the car alone is not enough: wait_improved or retry_max is also required
	_sim.set_speed(_top_speed())
	var guard: int = 0
	while _step() == "t08" and guard < 5 * MPD:
		_sim.step_minute()
		guard += 1
	assert_array(waits).override_failure_message("T08 needs at least one re-run verdict").is_not_empty()
	assert_int(waits.size()).override_failure_message("T08 may take at most retry_max (2) re-runs") \
			.is_less_equal(int(_host.config.param("t08", "retry_max")))
	_sim.set_speed(0)
	_expect_step("t09")


func _do_t09() -> void:
	_synth("t09")  # person_selected has no emitter; the host's panel event carries no visible_s
	if _host.capabilities.has("stress_overlay"):
		_emit("stress_overlay_toggled", {"on": true})  # no overlay is built; capability forced on by the test
	_emit("person_selected", {"uid": 1, "tint": 1})
	_expect_step("t09")
	_emit("facility_panel_opened", {"uid": _office_uid(Vector2i(X0, TOP)), "visible_s": 3.0})
	_expect_step("t16")


func _do_t16() -> void:
	_place("snack_bar", Vector2i(X0 + 8, 0))
	_synth("t16")  # no lunch_served signal in the sim
	_emit("lunch_served", {"uid": 1})
	_expect_step("t10" if _host.capabilities.has("problem_feed") else "t11")


func _do_t10() -> void:
	_emit("feed_row_jumped", {"row": "x"})


func _do_t11() -> void:
	var settled: Array[int] = []
	_host.probe.event_emitted.connect(func(e: String, p: Dictionary) -> void:
		if e == "quarter_settled":
			settled.append(int(p["quarter"])))
	var q0_pending: bool = _minute() < _sim.config.days_per_quarter * MPD  # quarter 0 settles at the quarter-end midnight
	var stepped: int = _host.stager.fast_forward()  # the "Skip ahead" button
	assert_int(stepped).is_greater(0)
	assert_int(stepped).is_less_equal(int(_host.config.param("t11", "ff_max_minutes")))
	assert_int(_sim.speed()).is_equal(0)
	assert_bool(_host.stager.stop_reached()).is_true()
	if q0_pending:
		assert_array(settled).contains([0])
	_expect_step("t11")  # reports not opened yet
	_hud.finance_report_toggled.emit(true)
	_expect_step("t11")
	_hud.tower_report_toggled.emit(true)
	if _step() == "t11":
		# Quarter 0 settled before T11 began (a slow T07): nothing can complete the step any more.
		_log.append("note:t11_quarter_0_already_settled")
		_synth("t11")
		_emit("quarter_settled", {"quarter": 0})
	_expect_step("t12")


func _do_t12() -> void:
	# The fix: one more car on the lift (what hint 3 offers).
	assert_int(_model.set_shaft_cars(_shaft_uid(), 3)).is_equal(TowerModel.Result.OK)
	_host.stager.fast_forward()  # quarter 1
	if _step() == "t12":
		_log.append("note:t12_real_settlement_did_not_complete")
		_synth("t12")
		_emit("quarter_settled", {"quarter": 1, "score_gain": 4})  # what a score-diff emitter would send
	_expect_step("t13")


func _do_t13() -> void:
	_synth("t13")  # tower_report_tab and requirement_row_inspected have no emitter
	_emit("tower_report_tab", {"tab": "requirements"})
	_emit("requirement_row_inspected", {"row": "size"})
	_expect_step("t13")  # two rows are needed
	_emit("requirement_row_inspected", {"row": "build"})


func _do_t14() -> void:
	_emit("wish_opened", {})
	_emit("wish_granted", {})


func _do_t15() -> void:
	_synth("t15")  # continue_pressed has no emitter
	_emit("continue_pressed")


## Plays from the current step until the guide is on `target` (or finished when target is "").
func _play_until(target: String) -> void:
	var guard: int = 0
	while _step() != target and _step() != "" and guard < 40:
		var before: String = _step()
		_do(before)
		assert_str(_step()).override_failure_message("step %s did not advance" % before).is_not_equal(before)
		guard += 1


func _started() -> Array[String]:
	return _log.filter(func(s: String) -> bool: return s.begins_with("started:")).map(
			func(s: String) -> String: return s.substr(8))


func _completed() -> Array[String]:
	return _log.filter(func(s: String) -> bool: return s.begins_with("completed:")).map(
			func(s: String) -> String: return s.substr(10))


# --- the playthrough --------------------------------------------------------------------------------

func test_full_playthrough_default_capabilities_skips_gated_steps() -> void:
	_make_host()
	_help()
	assert_str(_step()).is_equal("t01")
	_play_until("")
	assert_str(_host.controller.state.status).is_equal(TutorialState.COMPLETED)
	assert_array(_finished).contains_exactly([TutorialState.COMPLETED])
	assert_array(_started()).contains_exactly(LIVE_ORDER)
	# t07 completes at its stop minute with the t07.noqueue fallback on the player-affordable tower (spec 10).
	assert_array(_completed()).contains_exactly(LIVE_ORDER)
	assert_array(_log).contains(["skipped:t10:gated", "skipped:t14:gated"])
	assert_array(_host.controller.state.skipped).contains_exactly(["t10", "t14"])
	assert_bool(_host.is_running()).is_false()
	print("TUTORIAL_PLAYTHROUGH synthetic=%s notes=%s funds=%d regrants=%d minute=%d pop=%d" % [_synthetic,
			_log.filter(func(s: String) -> bool: return s.begins_with("note:")), _model.funds,
			_host.controller.state.regrants, _minute(), _sim.population()])
	assert_int(_host.controller.state.regrants).is_less_equal(int(_host.config.globals["tutorial_regrant_max"]))
	assert_int(_model.funds).is_greater(0)


func test_full_playthrough_with_capabilities_and_a_real_queue_completes_every_step() -> void:
	_rich = true
	_make_host(_all_caps())
	_help()
	_play_until("")
	var all: Array[String] = ["t01", "t02", "t03", "t04", "t05", "t06", "t07", "t08", "t09", "t16", "t10",
			"t11", "t12", "t13", "t14", "t15"]
	assert_array(_started()).contains_exactly(all)
	assert_array(_completed()).contains_exactly(all)
	assert_array(_host.controller.state.skipped).is_empty()
	assert_str(_host.controller.state.status).is_equal(TutorialState.COMPLETED)


func test_t09_waits_for_stress_overlay_toggle_when_that_capability_exists() -> void:
	var caps := TutorialCapabilities.fixed(["stress_overlay"], ALL_CAPS)
	_make_host(caps)
	_help()
	_play_until("t09")
	_emit("person_selected", {"uid": 1, "tint": 1})
	_emit("facility_panel_opened", {"uid": 1, "visible_s": 3.0})
	_expect_step("t09")  # also needs the overlay toggle
	_emit("stress_overlay_toggled", {"on": true})
	_expect_step("t16")


func test_gated_steps_are_never_started_without_capability() -> void:
	_make_host()
	_help()
	_play_until("")
	assert_array(_started()).not_contains(["t10", "t14"])
	assert_array(_completed()).not_contains(["t10", "t14"])


# --- skip, end, replay mid-run ------------------------------------------------------------------------

func test_skip_is_locked_for_skip_after_s_then_works_on_every_step_kind() -> void:
	_make_host()
	_help()
	var c: TutorialController = _host.controller
	var lock: float = float(_host.config.globals["skip_after_s"])
	c.tick(lock - 0.1)
	assert_bool(c.can_skip()).is_false()
	assert_bool(c.skip_step()).is_false()
	_expect_step("t01")
	c.tick(0.2)
	assert_bool(c.skip_step()).is_true()
	_expect_step("t02")
	assert_bool(c.can_skip()).is_false()  # the timer restarts on each step
	assert_array(_log).contains(["skipped:t01:player"])


func test_skipping_every_step_after_the_timeout_never_gets_stuck() -> void:
	_make_host()
	_help()
	var guard: int = 0
	while _step() != "" and guard < 30:
		_host.controller.tick(float(_host.config.globals["skip_after_s"]) + 0.1)
		assert_bool(_host.controller.skip_step()).override_failure_message("cannot skip " + _step()).is_true()
		guard += 1
	assert_str(_host.controller.state.status).is_equal(TutorialState.COMPLETED)
	var skipped: Array[String] = _host.controller.state.skipped
	assert_int(skipped.size()).is_equal(_host.config.order.size())
	# Nothing was built, so every step that needs a lift or a rated facility cascades, t10 and t14 are gated.
	assert_array(_log).contains(["skipped:t10:gated", "skipped:t14:gated", "skipped:t07:needs:lift_shaft",
			"skipped:t08:needs:lift_shaft", "skipped:t12:needs:rated_facility"])
	assert_array(_completed()).is_empty()


func test_skipping_the_lift_step_with_consent_stages_a_lift_for_t07() -> void:
	_make_host()
	_help()
	_host.stager.confirm_stage = func(_need: String, _why: String) -> bool: return true
	_play_until("t06")
	var funds_before: int = _model.funds
	_host.controller.tick(11.0)
	assert_bool(_host.controller.skip_step()).is_true()
	_expect_step("t07")  # needs lift_shaft: staged because the player agreed
	assert_bool(_host.stager.is_met("lift_shaft")).is_true()
	assert_int(_model.funds).is_less(funds_before)
	assert_array(_host.stager.scripted_log.filter(func(e: Dictionary) -> bool: return e["kind"] == "stage" and e.get("need") != "starter_core"))  \
			.has_size(1)


func test_end_guide_mid_run_keeps_the_tower_and_stops_listening() -> void:
	_make_host()
	_help()
	_play_until("t06")
	var funds: int = _model.funds
	var count: int = _model.placements().size()
	_sim.set_speed(_default_speed())
	_host.controller.end_guide()
	assert_str(_host.controller.state.status).is_equal(TutorialState.LEFT)
	assert_array(_finished).contains_exactly([TutorialState.LEFT])
	assert_str(_step()).is_equal("")
	assert_bool(_host.is_running()).is_false()
	assert_int(_model.funds).is_equal(funds)
	assert_int(_model.placements().size()).is_equal(count)
	# Building on after leaving never advances or completes anything.
	var done_before: int = _completed().size()
	_floor_row(3)
	_emit("shaft_usable", {})
	assert_int(_completed().size()).is_equal(done_before)
	assert_str(_step()).is_equal("")
	assert_int(_sim.speed()).override_failure_message("the player's speed is kept after End guide").is_equal(_default_speed())


func test_help_after_end_guide_replays_from_t01_on_the_same_tower() -> void:
	_make_host()
	_help()
	_play_until("t06")
	_host.controller.end_guide()
	var funds: int = _model.funds
	_help()
	_expect_step("t01")
	assert_str(_host.controller.state.status).is_equal(TutorialState.ACTIVE)
	assert_array(_host.controller.state.completed).is_empty()
	assert_int(_model.funds).override_failure_message("replay on a built tower must not reseed funds").is_equal(funds)
	# A second Help while running does nothing.
	_help()
	_expect_step("t01")
	# And the replayed guide really plays: t01..t05 again complete on the existing tower events.
	_host.layer._process(10.0)  # let the coach's Done hold from the earlier run end so it shows t01
	_host.camera_tick(1.0)
	_hud.camera_moved.emit(Rect2(300, 0, 100, 100))  # a real pan away from the rect settled at replay start
	_emit("hud_numbers_inspected", {"distinct": 2})
	_expect_step("t02")


func test_replay_after_completion_restarts_at_t01() -> void:
	_make_host()
	_help()
	_play_until("")
	assert_str(_host.controller.state.status).is_equal(TutorialState.COMPLETED)
	_help()
	_expect_step("t01")
	assert_array(_host.controller.state.completed).is_empty()
	assert_array(_host.controller.state.skipped).is_empty()


func test_mid_run_skip_then_continue_still_reaches_the_end() -> void:
	_make_host()
	_help()
	_play_until("t05")
	_host.controller.tick(11.0)
	assert_bool(_host.controller.skip_step()).is_true()  # skip the first-morning step
	_expect_step("t06")
	_play_until("")
	assert_str(_host.controller.state.status).is_equal(TutorialState.COMPLETED)
	assert_array(_host.controller.state.skipped).contains(["t05"])


# --- stuck handling ---------------------------------------------------------------------------------------

func test_hint_ladder_reaches_level_3_on_a_running_step() -> void:
	_make_host()
	_help()
	_play_until("t05")  # run_until step: the player has pressed a speed
	_host.layer._process(2.0)  # let the done-hold of the previous step end, as frames would
	_sim.set_speed(int(_sim.config.speeds[1]))
	var stuck: float = float(_host.config.step("t05")["stuck_s"])
	_host._process(stuck * 1.0 + 0.1)
	assert_int(_host.layer.hint_level()).is_equal(1)
	_host._process(stuck + 0.1)
	assert_int(_host.layer.hint_level()).is_equal(2)
	_host._process(stuck + 0.1)
	assert_int(_host.layer.hint_level()).is_equal(3)


func test_bug_hint_ladder_climbs_on_a_paused_build_step() -> void:
	# Spec 5: "Hints: 20 s Open the Structure tab ..." on T02, a `paused` step. The host feeds idle time only
	# while the sim runs, and the stager keeps the sim at speed 0 for the whole step.
	_make_host()
	_help()
	_play_until("t02")
	assert_int(_sim.speed()).is_equal(0)
	_host.layer._process(2.0)  # let the done-hold of the previous step end, as frames would
	var stuck: float = float(_host.config.step("t02")["stuck_s"])
	_host._process(stuck * 3.0 + 1.0)
	assert_int(_host.layer.hint_level()).override_failure_message(
			"idle player on paused step t02 for 3x stuck_s still sees hint level 0").is_equal(3)


# --- edge cases from spec 10 and the event contract ----------------------------------------------------------

func test_lone_lift_segment_is_not_usable_and_does_not_fire_shaft_usable() -> void:
	_make_host()
	_help()
	_play_until("t06")
	_floor_row(3)
	_events.clear()
	assert_int(_model.place_shaft("lift", Vector2i(SHAFT_X, 0), 1)).is_equal(TowerModel.Result.OK)
	assert_array(_events).not_contains(["shaft_usable"])
	_expect_step("t06")


func test_t08_extra_car_on_a_shaft_without_a_verdict_does_not_complete() -> void:
	_make_host()
	_help()
	_play_until("t08")
	assert_int(_model.set_shaft_cars(_shaft_uid(), 2)).is_equal(TowerModel.Result.OK)
	_expect_step("t08")
	assert_int(_model.set_shaft_cars(_shaft_uid(), 1)).is_equal(TowerModel.Result.OK)  # fewer cars: not "increased"
	_expect_step("t08")


func test_t10_fallback_is_not_offered_when_feed_exists_and_step_waits_for_jump() -> void:
	_make_host(_all_caps())
	_help()
	_play_until("t10")
	_expect_step("t10")
	_emit("feed_row_jumped", {"row": "r1"})
	_expect_step("t11")


func test_bug_step_completes_once_when_a_funds_regrant_fires_inside_the_completion() -> void:
	# check_funds_floor() credits the model from the step_completed handler; the probe turns that into a
	# funds_changed event that re-enters the controller while the old trigger is still satisfied.
	_make_host()
	_help()
	_play_until("t03")
	_model.credit(50000 - _model.funds)  # an office (18,000) leaves 32,000, below tutorial_funds_floor
	_place("office", Vector2i(X0, 1))
	assert_int(_host.controller.state.regrants).is_equal(1)
	_expect_step("t04")
	assert_array(_completed()).contains_exactly(["t01", "t02", "t03"])
	assert_array(_started()).contains_exactly(["t01", "t02", "t03", "t04"])
	assert_array(_host.controller.state.completed).contains_exactly(["t01", "t02", "t03"])


func test_bug_t07_completes_at_its_stop_minute_when_no_queue_formed() -> void:
	# Spec 4 T07 and 10: no queue by the stop minute -> `t07.noqueue` copy and the step continues. The player
	# tower here is the affordable one (3 offices on the lift floor): the queue never reaches min_queued (4).
	_make_host()
	_help()
	_play_until("t07")
	_place("office", Vector2i(X0 + 9, TOP))
	_place("office", Vector2i(X0 + CORE_CLEAR_X, TOP))
	_hud.lift_overlay_toggled.emit(true)
	_run_at(_top_speed(), 2000)
	assert_int(_sim.speed()).is_equal(0)
	assert_str(_step()).override_failure_message("T07 sits on its stop minute with no way forward but Skip") \
			.is_not_equal("t07")


func test_bug_t12_completes_on_the_real_quarter_1_settlement() -> void:
	# Spec T12: complete on quarter_settled(1) with a score gain, a better grade, or after retry_max attempts.
	# The probe's quarter_settled payload is {quarter, ledger}: score_gain, grade_improved and attempts exist
	# nowhere in src, so every branch of the trigger is unsatisfiable from the real sim.
	_make_host()
	_help()
	_play_until("t12")
	assert_int(_model.set_shaft_cars(_shaft_uid(), 3)).is_equal(TowerModel.Result.OK)
	_host.stager.fast_forward()
	_expect_step("t13")


func test_bug_t11_completes_when_quarter_0_settled_before_the_step_began() -> void:
	# Player lets the clock run through T09 and T16 (unpausing is allowed): quarter 0 settles at the quarter end.
	_make_host()
	_help()
	_play_until("t09")
	_sim.set_speed(_top_speed())
	var n: int = 0
	while int(_sim.clock.minute) < _sim.config.days_per_quarter * MPD + 2 * 60 and n < (_sim.config.days_per_quarter + 2) * MPD:
		_sim.step_minute()
		n += 1
	_sim.set_speed(0)
	_do("t09")
	_do("t16")
	_expect_step("t11")
	_hud.finance_report_toggled.emit(true)
	_hud.tower_report_toggled.emit(true)
	_host.stager.fast_forward()
	assert_str(_step()).override_failure_message(
			"T11 waits for quarter_settled(0) that already happened; only Skip can end it").is_not_equal("t11")


func test_bug_reports_opened_before_t11_count_when_it_starts() -> void:
	# Spec 10: "Player opens Tower report before it is taught: counts toward the trigger when T11 starts."
	_make_host()
	_help()
	_play_until("t09")
	_hud.finance_report_toggled.emit(true)
	_hud.tower_report_toggled.emit(true)
	_do("t09")
	# t16 by hand (not _do_t16): its trailing expectation is t11, which here completes on the spot.
	_place("snack_bar", Vector2i(X0 + 8, 0))
	_synth("t16")
	_emit("lunch_served", {"uid": 1})
	# Real-time pace (quarter = 2 days): quarter 0 has already settled during the earlier steps, and the probe
	# replays it with the two early report toggles when T11 starts, so T11 completes at once without any
	# further report toggle. If the early toggles were forgotten the guide would still sit on t11.
	assert_str(_step()).override_failure_message("reports opened earlier were forgotten").is_not_equal("t11")
	assert_array(_completed()).contains(["t11"])


func test_bug_t04_completes_when_floor_2_office_is_reachable_by_any_route() -> void:
	# Spec 10: "Player builds the lift before stairs: Allowed; T04 trigger is floor-2 office reachable by any
	# route." tutorial.json also requires a `placed stairs` leaf.
	_make_host()
	_help()
	_play_until("t04")
	_floor_row(2)
	_place("office", Vector2i(X0, 2))
	assert_int(_model.place_shaft("lift", Vector2i(SHAFT_X, 0), 3)).is_equal(TowerModel.Result.OK)
	assert_bool(_sim.is_facility_reachable(_office_uid(Vector2i(X0, 2)))).is_true()
	_expect_step("t05")


func test_bug_t15_tops_funds_up_to_handover_min_funds() -> void:
	# Spec T15: below handover_min_funds (60,000) the tutorial grants the difference as `tutorial_grant`.
	_make_host()
	_help()
	_play_until("t15")
	var floor_funds: int = int(_host.config.globals["handover_min_funds"])
	_model.credit(30000 - _model.funds)
	_emit("continue_pressed")
	assert_int(_model.funds).override_failure_message("funds %d below handover_min_funds" % _model.funds) \
			.is_greater_equal(floor_funds)


func test_real_builder_selection_signal_feeds_facility_panel_opened_without_read_time() -> void:
	# Pins the contract gap behind T09: the host's real emitter sends {uid, def_id} only, while the trigger
	# needs visible_s >= read_s on the same event.
	_make_host()
	_help()
	_play_until("t09")
	_place("office", Vector2i(X0 + 31, TOP))
	var p: TowerModel.Placement = _model.placement_at(Vector2i(X0 + 31, TOP))
	var payloads: Array[Dictionary] = []
	_host.probe.event_emitted.connect(func(e: String, pl: Dictionary) -> void:
		if e == "facility_panel_opened":
			payloads.append(pl))
	_builder.selection_changed.emit(p)
	assert_array(payloads).has_size(1)
	assert_bool(payloads[0].has("visible_s")).is_false()
	_emit("person_selected", {"uid": 1, "tint": 2})
	_expect_step("t09")  # still waiting: no read-time on the real event


# --- contracts the fakes rely on ---------------------------------------------------------------------------

func test_fake_hud_and_builder_signals_exist_on_the_real_classes() -> void:
	var hud_signals: Array[String] = []
	for s: Dictionary in (load("res://src/ui/hud.gd") as GDScript).get_script_signal_list():
		hud_signals.append(str(s["name"]))
	for name: String in ["lift_overlay_toggled", "tower_report_toggled", "finance_report_toggled", "camera_moved"]:
		assert_array(hud_signals).contains([name])
	var bc_signals: Array[String] = []
	for s: Dictionary in (load("res://src/tower/build_controller.gd") as GDScript).get_script_signal_list():
		bc_signals.append(str(s["name"]))
	assert_array(bc_signals).contains(["selection_changed"])


func test_every_trigger_event_is_a_known_probe_event_and_provability_table() -> void:
	var cfg := TutorialConfig.load_from_file()
	var rows: Array[String] = []
	for id: String in cfg.order:
		var evs: Array[String] = []
		_collect_events(cfg.step(id).get("trigger", {}), evs)
		var kinds: Array[String] = []
		for e: String in evs:
			assert_bool(TutorialProbe.EVENTS.has(e)).override_failure_message("unknown event " + e).is_true()
			kinds.append("%s(%s)" % [e, TutorialProbe.EVENTS[e]])
		rows.append("%s: %s" % [id, ", ".join(kinds)])
	print("TRIGGER_EVENTS\n" + "\n".join(rows))


func _collect_events(node: Variant, out: Array[String]) -> void:
	var d: Dictionary = node as Dictionary
	for k: String in ["all", "any"]:
		for kid: Variant in d.get(k, []):
			_collect_events(kid, out)
	if d.has("event"):
		out.append(str(d["event"]))
