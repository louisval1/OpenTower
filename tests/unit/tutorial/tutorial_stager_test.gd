extends GdUnitTestSuite
## TutorialStager: seed once, pause policy, stops, fast-forward, funds floor and re-grant, `needs`
## (stage with consent or skip), skip cascade (AC-7), extra_triggers. Fakes for the sim; the real
## TowerModel and facilities.json for tower staging.
## Covers design/quick-specs/tutorial-onboarding-design.md 6.2, 8.1, 8.2, 8.3, 10, AC-7.

const ALL_CAPS: Array[String] = ["problem_feed", "stress_overlay", "tenant_wishes"]
const MPD: int = 1440


class FakeClock extends RefCounted:
	var minute: int = 360


class FakeConfig extends RefCounted:
	var minutes_per_day: int = 1440
	var rng_seed: int = 1


class FakeSettlement extends RefCounted:
	var grants: int = 0

	func record_grant(amount: int) -> void:
		grants += amount


class FakeSim extends RefCounted:
	signal minute_ticked(minute: int)
	signal quarter_settled(quarter: int, ledger: Variant)
	var clock := FakeClock.new()
	var config := FakeConfig.new()
	var settlement := FakeSettlement.new()
	var _speed: int = 1
	var quarter_every_minute: int = -1  ## Emit quarter_settled(0) when the clock reaches this minute.
	var steps: int = 0
	var grades: Dictionary = {}  ## placement uid -> int grade

	func speed() -> int:
		return _speed

	func set_speed(v: int) -> bool:
		_speed = v
		return true

	func step_minute() -> void:
		clock.minute += 1
		steps += 1
		if clock.minute == quarter_every_minute:
			quarter_settled.emit(0, null)
		minute_ticked.emit(clock.minute)

	func facility_state(uid: int) -> Variant:
		if not grades.has(uid):
			return null
		var o := RefCounted.new()
		o.set_script(GradeHolder)
		o.grade = grades[uid]
		return o


class GradeHolder extends RefCounted:
	var grade: int = 0


## Probe that only counts the wait samples (no sim needed).
class CountingProbe extends TutorialProbe:
	var baselines: int = 0
	var reruns: int = 0

	func sample_wait_baseline() -> float:
		baselines += 1
		return 0.0

	func sample_wait_rerun() -> bool:
		reruns += 1
		return true


var _cfg: TutorialConfig
var _probe: TutorialProbe
var _model: TowerModel
var _sim: FakeSim
var _controller: TutorialController
var _stager: TutorialStager


func before_test() -> void:
	_cfg = TutorialConfig.load_from_file()
	_probe = TutorialProbe.new()
	_model = TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	_sim = FakeSim.new()
	_make(ALL_CAPS)


func _make(available: Array[String]) -> void:
	var caps := TutorialCapabilities.fixed(available, ALL_CAPS)
	_controller = TutorialController.new(_cfg, _probe, caps)
	_stager = TutorialStager.new(_cfg, _controller, _model, _sim)


## Completes the current step by feeding the first branch of its trigger.
func _complete_current() -> void:
	var step: Dictionary = _cfg.step(_controller.current_step())
	_emit_node(step["trigger"] as Dictionary)
	for extra: Dictionary in step.get("extra_triggers", []):
		_emit_node({"all": extra["all"]})


func _emit_node(node: Dictionary) -> void:
	if node.has("all"):
		for kid: Dictionary in node["all"]:
			_emit_node(kid)
		return
	if node.has("any"):
		_emit_node((node["any"] as Array)[0] as Dictionary)
		return
	var payload: Dictionary = (node.get("match", {}) as Dictionary).duplicate()
	for key: String in (node.get("min", {}) as Dictionary):
		payload[key] = 99999
	var id: String = _controller.current_step()
	if node.has("after_clock"):  # a clock_reached trigger needs the clock it is waiting for
		var ac: Dictionary = node["after_clock"] as Dictionary
		for key: String in ["day", "minute"]:
			payload[key] = int(_cfg.param(id, str(ac[key])) if ac[key] is String else ac[key])
	for i: int in range(int(_cfg.param(id, str(node["count"])) if node.get("count", 1) is String else node.get("count", 1))):
		_probe.emit_event(str(node["event"]), payload)


## Jumps the controller to a step by completing earlier ones (steps in order, no gating of the test).
func _advance_to(id: String) -> void:
	_controller.start()
	var guard: int = 0
	while _controller.current_step() != id and guard < 40:
		_complete_current()
		guard += 1
	assert_str(_controller.current_step()).is_equal(id)


# --- 8.2 seed ---------------------------------------------------------------------------------

func test_seed_start_sets_funds_clock_and_pauses_from_data() -> void:
	assert_bool(_stager.seed_start()).is_true()
	assert_int(_model.funds).is_equal(int(_cfg.globals["tutorial_start_funds"]))
	assert_int(_sim.clock.minute).is_equal(int(_cfg.globals["tutorial_start_minute"]))
	assert_int(_sim.config.rng_seed).is_equal(int(_cfg.globals["tutorial_seed"]))
	assert_int(_sim.speed()).is_equal(0)
	assert_bool(_stager.scripted_log.all(func(e: Dictionary) -> bool: return e["scripted"])).is_true()


func test_seed_funds_follow_data_and_clamp_to_range() -> void:
	_cfg.globals["tutorial_start_funds"] = 999999999
	_stager.seed_start()
	assert_int(_model.funds).is_equal(int(_cfg.globals_array("tutorial_start_funds_range", [])[1]))


func test_seed_is_applied_once() -> void:
	_stager.seed_start()
	_model.credit(-1000)
	assert_bool(_stager.seed_start()).is_false()
	assert_int(_model.funds).is_equal(int(_cfg.globals["tutorial_start_funds"]) - 1000)


func test_seed_not_applied_to_a_built_tower() -> void:
	_model.place("floor", Vector2i(30, 1))
	var funds: int = _model.funds
	assert_bool(_stager.seed_start()).is_false()
	assert_int(_model.funds).is_equal(funds)
	assert_int(_sim.clock.minute).is_equal(360)


func test_resume_does_not_seed() -> void:
	var saved := TutorialState.new()
	saved.status = TutorialState.ACTIVE
	saved.step_id = "t03"
	saved.data_version = _cfg.data_version
	var caps := TutorialCapabilities.fixed(ALL_CAPS, ALL_CAPS)
	_controller = TutorialController.new(_cfg, _probe, caps, saved)
	_stager = TutorialStager.new(_cfg, _controller, _model, _sim)
	var funds: int = _model.funds
	assert_bool(_controller.resume()).is_true()
	assert_int(_model.funds).is_equal(funds)
	assert_int(_sim.clock.minute).is_equal(360)


# --- 6.2 pause policy ----------------------------------------------------------------------------

func test_paused_step_pauses_on_enter() -> void:
	_sim.set_speed(3)
	_stager.seed_start()
	_sim.set_speed(3)
	_controller.start()
	assert_str(_controller.current_step()).is_equal("t01")
	assert_int(_sim.speed()).is_equal(0)


func test_player_may_unpause_a_paused_step() -> void:
	_stager.seed_start()
	_controller.start()
	_sim.set_speed(1)
	_probe.emit_event("camera_moved")  # unrelated event must not re-pause
	assert_int(_sim.speed()).is_equal(1)


func test_run_until_pauses_once_at_stop_minute() -> void:
	_stager.seed_start()
	_advance_to("t05")
	assert_int(_sim.speed()).is_equal(0)  # still paused from the earlier steps: the player presses 10x
	_sim.set_speed(10)
	var stop: int = 1 * MPD + 540
	_sim.clock.minute = stop - 2
	var pauses: Array[String] = []
	_stager.auto_paused.connect(func(id: String) -> void: pauses.append(id))
	_sim.step_minute()
	assert_int(_sim.speed()).is_equal(10)
	_sim.step_minute()
	assert_int(_sim.speed()).is_equal(0)
	_sim.set_speed(10)  # the player resumes; the tutorial does not fight it
	_sim.step_minute()
	assert_int(_sim.speed()).is_equal(10)
	assert_array(pauses).contains_exactly(["t05"])


func test_stop_already_passed_does_not_pause_immediately() -> void:
	_stager.seed_start()
	_advance_to("t04")
	_sim.clock.minute = MPD + 600  # already past t05's stop minute when t05 begins
	_complete_current()
	assert_str(_controller.current_step()).is_equal("t05")
	_sim.set_speed(10)
	_sim.step_minute()
	assert_int(_sim.speed()).is_equal(10)


func test_previous_speed_restored_when_guide_ends() -> void:
	_sim.set_speed(3)
	_controller.start()  # not pristine-seeded: only the pause policy is under test
	assert_int(_sim.speed()).is_equal(0)
	_controller.end_guide()
	assert_int(_sim.speed()).is_equal(3)


# --- 8.2 headless fast-forward ------------------------------------------------------------------

func test_fast_forward_stops_at_the_step_stop_minute() -> void:
	_stager.seed_start()
	_advance_to("t05")
	var steps: int = _stager.fast_forward()
	var stop: int = 1 * MPD + 540
	assert_int(_sim.clock.minute).is_equal(stop)
	assert_int(steps).is_equal(stop - int(_cfg.globals["tutorial_start_minute"]))
	assert_bool(_stager.stop_reached()).is_true()
	assert_int(_stager.fast_forward()).is_equal(0)


func test_fast_forward_is_capped_by_ff_max_minutes_per_press() -> void:
	_stager.seed_start()
	_advance_to("t11")
	_sim.quarter_every_minute = 99999999
	var cap: int = int(_cfg.param("t11", "ff_max_minutes"))
	assert_int(_stager.fast_forward()).is_equal(cap)
	assert_bool(_stager.stop_reached()).is_false()


func test_fast_forward_stops_at_quarter_settlement() -> void:
	_stager.seed_start()
	_advance_to("t11")
	_sim.quarter_every_minute = _sim.clock.minute + 100
	assert_int(_stager.fast_forward()).is_equal(100)
	assert_bool(_stager.stop_reached()).is_true()
	assert_int(_sim.speed()).is_equal(0)


func test_fast_forward_without_a_stop_does_nothing() -> void:
	_controller.start()
	assert_int(_stager.fast_forward()).is_equal(0)
	assert_int(_sim.steps).is_equal(0)


# --- 5 funds floor ---------------------------------------------------------------------------------

func test_no_regrant_at_or_above_floor() -> void:
	_model.credit(int(_cfg.globals["tutorial_funds_floor"]) - _model.funds)
	assert_bool(_stager.check_funds_floor("t02")).is_false()


func test_regrant_below_floor_once_per_check_and_capped() -> void:
	var grants: Array[int] = []
	_stager.funds_regranted.connect(func(a: int, _s: String) -> void: grants.append(a))
	var exhausted: Array[int] = []
	_stager.regrant_exhausted.connect(func(f: int) -> void: exhausted.append(f))
	var amount: int = int(_cfg.globals["tutorial_regrant_amount"])
	var max_n: int = int(_cfg.globals["tutorial_regrant_max"])
	for i: int in range(max_n + 1):
		_model.credit(1000 - _model.funds)
		_stager.check_funds_floor("t03")
	assert_array(grants).has_size(max_n)
	assert_int(_controller.state.regrants).is_equal(max_n)
	assert_array(exhausted).has_size(1)
	assert_int(_model.funds).is_equal(1000)  # the capped check granted nothing
	assert_int(_stager.scripted_log.filter(func(e: Dictionary) -> bool: return e["kind"] == "grant").size()).is_equal(max_n)
	assert_int(amount).is_greater(0)


func test_regrant_is_a_tutorial_grant_line_in_the_quarter_ledger() -> void:
	_model.credit(1000 - _model.funds)
	_stager.check_funds_floor("t03")
	assert_int(_model.funds).is_equal(1000 + int(_cfg.globals["tutorial_regrant_amount"]))
	assert_int(_sim.settlement.grants).is_equal(int(_cfg.globals["tutorial_regrant_amount"]))
	assert_str(_stager.scripted_log.back()["line"]).is_equal("tutorial_grant")


func test_grant_sink_replaces_the_default_posting() -> void:
	var seen: Array = []
	_stager.grant_sink = func(a: int, line: String) -> void: seen.append([a, line])
	_model.credit(1000 - _model.funds)
	_stager.check_funds_floor("t03")
	assert_array(seen).has_size(1)
	assert_int(_model.funds).is_equal(1000)


func test_funds_floor_checked_when_a_step_completes() -> void:
	_stager.seed_start()
	_controller.start()
	_model.credit(500 - _model.funds)
	_complete_current()  # t01 done
	assert_int(_controller.state.regrants).is_equal(1)


func test_no_regrant_check_at_the_hand_over_card() -> void:
	_stager.seed_start()
	_advance_to("t15")
	_model.credit(500 - _model.funds)
	_complete_current()
	assert_int(_controller.state.regrants).is_equal(0)


# --- 8.3 needs ---------------------------------------------------------------------------------------

func test_step_with_unmet_need_is_skipped_with_reason() -> void:
	var reasons: Dictionary = {}
	_controller.step_skipped.connect(func(id: String, r: String) -> void: reasons[id] = r)
	_advance_to("t06")
	_complete_current()  # t06 done without any lift in the model
	assert_str(str(reasons.get("t07", ""))).is_equal("needs:lift_shaft")
	assert_str(str(reasons.get("t08", ""))).is_equal("needs:lift_shaft")  # skip cascade
	assert_bool(_controller.state.skipped.has("t07")).is_true()
	assert_bool(_controller.state.skipped.has("t08")).is_true()
	assert_str(_controller.current_step()).is_equal("t09")  # first step without the need
	assert_str(str(_stager.block_reasons["t07"])).contains("no confirmation")


func test_no_step_ever_runs_with_an_unmet_need_after_skips() -> void:
	var entered: Array[String] = []
	_controller.step_started.connect(func(id: String) -> void: entered.append(id))
	_advance_to("t06")
	_complete_current()
	for i: int in range(30):
		if _controller.current_step().is_empty():
			break
		_complete_current()
	for id: String in entered:
		for need: Variant in _cfg.step(id).get("needs", []):
			assert_bool(_stager.is_met(str(need))).override_failure_message("%s ran without %s" % [id, need]).is_true()


func test_need_met_when_a_usable_lift_exists() -> void:
	_model.place_many("floor", [Vector2i(30, 1), Vector2i(31, 1), Vector2i(32, 1), Vector2i(33, 1)] as Array[Vector2i])
	assert_bool(_stager.is_met("lift_shaft")).is_false()
	assert_int(_model.place_shaft("lift", Vector2i(30, 0), 2)).is_equal(TowerModel.Result.OK)
	assert_bool(_stager.is_met("lift_shaft")).is_true()
	assert_str(_stager.check_precondition("t07")).is_equal("")


func test_single_segment_lift_is_not_usable() -> void:
	assert_int(_model.place_shaft("lift", Vector2i(30, 0), 1)).is_equal(TowerModel.Result.OK)
	assert_bool(_stager.is_met("lift_shaft")).is_false()


func test_missing_need_is_staged_after_consent() -> void:
	var asked: Array[String] = []
	_stager.confirm_stage = func(need: String, _desc: String) -> bool:
		asked.append(need)
		return true
	var staged_needs: Array[String] = []
	_stager.staged.connect(func(n: String) -> void: staged_needs.append(n))
	var funds: int = _model.funds
	assert_str(_stager.check_precondition("t07")).is_equal("")
	assert_array(asked).contains_exactly(["lift_shaft"])
	assert_array(staged_needs).contains_exactly(["lift_shaft"])
	assert_bool(_stager.is_met("lift_shaft")).is_true()
	assert_int(_model.funds).is_less(funds)
	var entry: Dictionary = _stager.scripted_log.back()
	assert_bool(entry["scripted"]).is_true()
	assert_int(funds - _model.funds).is_equal(int(entry["cost"]))
	assert_str(_stager.check_precondition("t08")).is_equal("")  # already met: not asked again
	assert_array(asked).has_size(1)


func test_declined_staging_skips_and_changes_nothing() -> void:
	_stager.confirm_stage = func(_n: String, _d: String) -> bool: return false
	var funds: int = _model.funds
	var version: int = _model.version
	assert_str(_stager.check_precondition("t07")).is_equal("needs:lift_shaft")
	assert_int(_model.funds).is_equal(funds)
	assert_int(_model.version).is_equal(version)
	assert_str(str(_stager.block_reasons["t07"])).contains("declined")


func test_staging_without_funds_changes_nothing() -> void:
	_stager.confirm_stage = func(_n: String, _d: String) -> bool: return true
	_model.credit(100 - _model.funds)
	var version: int = _model.version
	assert_str(_stager.check_precondition("t07")).is_equal("needs:lift_shaft")
	assert_int(_model.version).is_equal(version)
	assert_str(str(_stager.block_reasons["t07"])).contains("funds")


func test_rated_facility_need_is_read_from_the_sim_and_never_staged() -> void:
	_stager.confirm_stage = func(_n: String, _d: String) -> bool: return true
	assert_str(_stager.check_precondition("t12")).is_equal("needs:rated_facility")
	_model.place_many("floor", [Vector2i(30, 1)] as Array[Vector2i])
	_sim.grades[1] = int(FacilityState.Grade.GREEN)
	# no placement with uid 1 yet: still unmet
	assert_bool(_stager.is_met("rated_facility")).is_false()


func test_unknown_need_never_passes() -> void:
	assert_bool(_stager.is_met("something_else")).is_false()


# --- extra_triggers (controller) ---------------------------------------------------------------------

func test_extra_trigger_required_when_its_capability_is_available() -> void:
	_advance_to("t09")
	_probe.emit_event("person_selected", {"tint": 5})
	_probe.emit_event("facility_panel_opened", {"visible_s": 9})
	assert_str(_controller.current_step()).is_equal("t09")  # also needs the stress overlay
	_probe.emit_event("stress_overlay_toggled", {"on": true})
	assert_str(_controller.current_step()).is_not_equal("t09")


func test_extra_trigger_ignored_without_its_capability() -> void:
	_make(["problem_feed", "tenant_wishes"])
	_advance_to("t09")
	_probe.emit_event("person_selected", {"tint": 5})
	_probe.emit_event("facility_panel_opened", {"visible_s": 9})
	assert_str(_controller.current_step()).is_not_equal("t09")


# --- touch: placed completes only after Confirm -------------------------------------------------------

func test_placed_is_emitted_by_the_committed_model_change_only() -> void:
	var placed: Array[Dictionary] = []
	_probe.event_emitted.connect(func(e: String, p: Dictionary) -> void:
		if e == "placed":
			placed.append(p))
	_probe.bind_tower(_model)
	# A touch ghost never touches the model, so nothing is emitted until Confirm applies the run.
	assert_array(placed).is_empty()
	_model.place_many("floor", [Vector2i(30, 1), Vector2i(31, 1)] as Array[Vector2i])
	assert_bool(placed.any(func(p: Dictionary) -> bool: return p.get("def_id", "") == "floor")).is_true()


# --- data ----------------------------------------------------------------------------------------------

func test_staging_and_preconditions_are_consistent_in_the_data() -> void:
	for id: String in _cfg.staging:
		assert_bool(_cfg.preconditions.has(id)).is_true()
	assert_array(_cfg.validate(TutorialProbe.EVENTS)).is_empty()


# --- T07 baseline and T08 re-run wait samples ---------------------------------------------------

## A usable lift so T07 and T08 are not skipped by their `needs`.
func _give_lift() -> void:
	_model.place_many("floor", [Vector2i(30, 1), Vector2i(31, 1), Vector2i(32, 1), Vector2i(33, 1)] as Array[Vector2i])
	assert_int(_model.place_shaft("lift", Vector2i(30, 0), 2)).is_equal(TowerModel.Result.OK)


func _counting() -> CountingProbe:
	_give_lift()
	_probe = CountingProbe.new()
	_make(ALL_CAPS)
	_stager.probe = _probe as CountingProbe
	return _probe as CountingProbe


func _tick_day(from_minute: int, to_minute: int, day: int = 1) -> void:
	for m: int in range(from_minute, to_minute + 1):
		_sim.minute_ticked.emit(day * MPD + m)


func test_baseline_is_sampled_when_t07_ends() -> void:
	var p: CountingProbe = _counting()
	_advance_to("t07")
	assert_int(p.baselines).is_equal(0)
	_complete_current()
	assert_int(p.baselines).is_equal(1)
	assert_int(p.reruns).is_equal(0)


func test_baseline_is_sampled_when_t07_is_skipped() -> void:
	var p: CountingProbe = _counting()
	_advance_to("t07")
	_controller._skip_current("player")
	assert_int(p.baselines).is_equal(1)


func test_rerun_sample_is_taken_once_at_each_window_end() -> void:
	var p: CountingProbe = _counting()
	_advance_to("t07")
	_complete_current()
	assert_str(_controller.current_step()).is_equal("t08")
	var a: int = int(_cfg.param("t08", "rerun_start_minute"))
	var b: int = int(_cfg.param("t08", "rerun_end_minute"))
	_tick_day(a, b - 1)
	assert_int(p.reruns).is_equal(0)
	_tick_day(b, b)
	assert_int(p.reruns).is_equal(1)
	_tick_day(b, b)  # the end again without a new start is not a second window
	assert_int(p.reruns).is_equal(1)
	_tick_day(a, b, 2)  # next day's window
	assert_int(p.reruns).is_equal(2)


## T08 uses run_until (spec 6.2): it does not force the sim paused, the window runs, the sample fires at the
## window end and the sim auto-pauses there.
func test_t08_runs_and_pauses_at_window_end_after_sampling() -> void:
	var p: CountingProbe = _counting()
	_advance_to("t07")
	_complete_current()
	assert_str(_controller.current_step()).is_equal("t08")
	assert_str(str(_cfg.step("t08").get("pause"))).is_equal("run_until")
	_sim.set_speed(10)
	_probe.emit_event("camera_moved")  # unrelated event must not re-pause
	assert_int(_sim.speed()).is_equal(10)
	var pauses: Array[String] = []
	_stager.auto_paused.connect(func(id: String) -> void: pauses.append(id))
	var a: int = int(_cfg.param("t08", "rerun_start_minute"))
	var b: int = int(_cfg.param("t08", "rerun_end_minute"))
	_tick_day(a, b - 1)
	assert_int(_sim.speed()).is_equal(10)
	assert_int(p.reruns).is_equal(0)
	_tick_day(b, b)
	assert_int(p.reruns).is_equal(1)
	assert_int(_sim.speed()).is_equal(0)
	assert_array(pauses).contains_exactly(["t08"])


func test_window_end_without_a_start_takes_no_sample() -> void:
	var p: CountingProbe = _counting()
	_advance_to("t08")
	_tick_day(int(_cfg.param("t08", "rerun_end_minute")), int(_cfg.param("t08", "rerun_end_minute")))
	assert_int(p.reruns).is_equal(0)


func test_no_sample_on_steps_without_a_window() -> void:
	var p: CountingProbe = _counting()
	_advance_to("t05")
	_tick_day(0, MPD - 1)
	assert_int(p.reruns).is_equal(0)


func test_no_probe_is_inert() -> void:
	_give_lift()
	_advance_to("t08")
	_tick_day(0, MPD - 1)  # no probe set: nothing to call, nothing breaks
	assert_str(_controller.current_step()).is_equal("t08")


## Real probe and a sim with no boardings: the windows alone drive T08 to the t08.nogain fallback.
func test_empty_windows_end_t08_after_retry_max() -> void:
	_give_lift()
	var stub := NoBoardProbe.new()
	_probe = stub
	_make(ALL_CAPS)
	_stager.probe = stub
	_advance_to("t07")
	_complete_current()
	_probe.emit_event("lift_config_changed", {"cars_increased": true})
	var a: int = int(_cfg.param("t08", "rerun_start_minute"))
	var b: int = int(_cfg.param("t08", "rerun_end_minute"))
	_tick_day(a, b, 1)
	assert_str(_controller.current_step()).is_equal("t08")  # one try of retry_max
	_tick_day(a, b, 2)
	assert_str(_controller.current_step()).is_not_equal("t08")


## Real emit path with no boardings (0.0 samples), without a Simulation.
class NoBoardProbe extends TutorialProbe:
	var _tries: int = 0

	func sample_wait_baseline() -> float:
		_tries = 0
		return 0.0

	func sample_wait_rerun() -> bool:
		_tries += 1
		return emit_event("wait_improved", {"gain_pct": 0.0, "tries": _tries, "reason": "no_data"})
