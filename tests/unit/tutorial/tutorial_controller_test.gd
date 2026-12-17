extends GdUnitTestSuite
## TutorialController and tutorial.json data checks.
## Covers design/quick-specs/tutorial-onboarding-design.md AC-1 (gates), AC-7 (skip, resume), section 8.3.

var _cfg: TutorialConfig
var _probe: TutorialProbe


func before_test() -> void:
	_cfg = TutorialConfig.load_from_file()
	_probe = TutorialProbe.new()


func _controller(available: Array[String], saved: TutorialState = null) -> TutorialController:
	var caps := TutorialCapabilities.fixed(available, ["problem_feed", "stress_overlay", "tenant_wishes"])
	return TutorialController.new(_cfg, _probe, caps, saved)


## Emits events that satisfy the step's trigger tree (first branch of any `any`).
func _satisfy(id: String) -> void:
	_emit_node(_cfg.step(id)["trigger"] as Dictionary, id)
	for extra: Dictionary in _cfg.step(id).get("extra_triggers", []):  # harmless when the capability is absent
		_emit_node({"all": extra["all"]}, id)


func _emit_node(node: Dictionary, id: String) -> void:
	if node.has("all"):
		for kid: Dictionary in node["all"]:
			_emit_node(kid, id)
		return
	if node.has("any"):
		_emit_node((node["any"] as Array)[0] as Dictionary, id)
		return
	var payload: Dictionary = (node.get("match", {}) as Dictionary).duplicate()
	var mins: Dictionary = node.get("min", {}) as Dictionary
	for k: String in mins:
		var v: Variant = mins[k]
		payload[k] = float(_cfg.param(id, v) if v is String else v) + 1.0
	if node.has("after_clock"):
		var ac: Dictionary = node["after_clock"] as Dictionary
		for k: String in ac:
			var a: Variant = ac[k]
			payload[k] = int(_cfg.param(id, a) if a is String else a) + 1
	var cnt: Variant = node.get("count", 1)
	var n: int = int(_cfg.param(id, cnt) if cnt is String else cnt)
	for i: int in n:
		_probe.emit_event(str(node["event"]), payload)


func test_data_is_valid() -> void:
	assert_array(_cfg.validate(TutorialProbe.EVENTS)).is_empty()


func test_every_step_id_and_trigger_event_is_known() -> void:
	for id: String in _cfg.steps:
		assert_bool(_cfg.order.has(id)).is_true()
	for id: String in _cfg.order:
		assert_bool(_cfg.has_step(id)).is_true()
		for ev: String in _events(_cfg.step(id)["trigger"] as Dictionary):
			assert_bool(TutorialProbe.EVENTS.has(ev)).is_true()


func _events(node: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in ["all", "any"]:
		for kid: Dictionary in node.get(key, []):
			out.append_array(_events(kid))
	if node.has("event"):
		out.append(str(node["event"]))
	return out


func test_gating_skips_t14_when_wishes_missing() -> void:
	var c := _controller(["problem_feed", "stress_overlay"])
	var skipped: Array[String] = []
	c.step_skipped.connect(func(id: String, reason: String) -> void:
		if reason == "gated":
			skipped.append(id))
	c.start()
	for id: String in _cfg.order:
		if c.current_step() == id:
			_satisfy(id)
	assert_array(skipped).contains_exactly(["t14"])
	assert_array(c.state.completed).not_contains(["t14"])
	assert_array(c.state.skipped).contains(["t14"])
	assert_str(c.state.status).is_equal(TutorialState.COMPLETED)


func test_gating_skips_every_gated_step_with_no_capabilities() -> void:
	var c := _controller([])
	c.start()
	for id: String in _cfg.order:
		if c.current_step() == id:
			_satisfy(id)
	for id: String in ["t10", "t14"]:
		assert_array(c.state.skipped).contains([id])
	assert_str(c.state.status).is_equal(TutorialState.COMPLETED)


func test_start_enters_first_step_and_trigger_advances() -> void:
	var c := _controller(["problem_feed", "stress_overlay"])
	c.start()
	assert_str(c.current_step()).is_equal(_cfg.order[0])
	_satisfy(_cfg.order[0])
	assert_array(c.state.completed).contains_exactly([_cfg.order[0]])
	assert_str(c.current_step()).is_equal(_cfg.order[1])


func test_unrelated_event_does_not_advance() -> void:
	var c := _controller([])
	c.start()
	_probe.emit_event("lunch_served")
	assert_str(c.current_step()).is_equal(_cfg.order[0])


func test_skip_step_waits_for_skip_after_s() -> void:
	var c := _controller([])
	c.start()
	assert_bool(c.skip_step()).is_false()
	c.tick(float(_cfg.globals["skip_after_s"]))
	assert_bool(c.skip_step()).is_true()
	assert_array(c.state.skipped).contains_exactly([_cfg.order[0]])
	assert_str(c.current_step()).is_equal(_cfg.order[1])
	assert_bool(c.can_skip()).is_false()


func test_end_guide_marks_left_and_ignores_events() -> void:
	var c := _controller([])
	c.start()
	c.end_guide()
	assert_str(c.state.status).is_equal(TutorialState.LEFT)
	assert_str(c.current_step()).is_equal("")
	_satisfy(_cfg.order[0])
	assert_array(c.state.completed).is_empty()


func test_resume_continues_at_saved_step() -> void:
	var c1 := _controller([])
	c1.start()
	_satisfy(_cfg.order[0])
	var saved: TutorialState = TutorialState.from_dict(c1.state.to_dict())
	var c2 := _controller([], saved)
	assert_bool(c2.resume()).is_true()
	assert_str(c2.current_step()).is_equal(_cfg.order[1])
	assert_array(c2.state.completed).contains_exactly([_cfg.order[0]])


func test_resume_with_unknown_step_jumps_to_first_undone() -> void:
	var saved := TutorialState.new()
	saved.status = TutorialState.ACTIVE
	saved.step_id = "gone"
	saved.completed = [_cfg.order[0]] as Array[String]
	var c := _controller([], saved)
	assert_bool(c.resume()).is_true()
	assert_str(c.current_step()).is_equal(_cfg.order[1])


func test_resume_without_active_state_returns_false() -> void:
	assert_bool(_controller([]).resume()).is_false()


func test_replay_restarts_from_first_step() -> void:
	var c := _controller([])
	c.start()
	_satisfy(_cfg.order[0])
	c.end_guide()
	c.replay()
	assert_str(c.state.status).is_equal(TutorialState.ACTIVE)
	assert_str(c.current_step()).is_equal(_cfg.order[0])
	assert_array(c.state.completed).is_empty()


func test_replay_fast_passes_known_steps() -> void:
	_cfg.globals["replay_fast"] = true
	var c := _controller([])
	c.start()
	_satisfy(_cfg.order[0])
	c.replay()
	assert_str(c.current_step()).is_equal(_cfg.order[1])
