extends GdUnitTestSuite
## TutorialLayer: controller wiring, UI-only Back, Done hold, hint pulse, targets, tick flag and data
## (tutorial-ux-spec sections 3, 4, 8, 13). Presentation only; the controller stays authoritative.

const ALL_CAPS: Array[String] = ["problem_feed", "stress_overlay", "tenant_wishes"]
## Ids from tutorial-ux-spec section 13 A (item and tab ids derive from the catalog).
const SPEC_ID_PREFIXES: Array[String] = ["hud.top.", "hud.dock.", "hud.minimap", "hud.floor_nav", "hud.tools.",
		"hud.build.tab.", "hud.build.item.", "hud.lift.button", "hud.window.", "hud.status", "hud.toast"]

var _cfg: TutorialConfig
var _probe: TutorialProbe
var _ctrl: TutorialController
var _layer: TutorialLayer
var _reg: TutorialTargetRegistry
var _stub: Button


func before_test() -> void:
	_cfg = TutorialConfig.load_from_file()
	_probe = TutorialProbe.new()
	_reg = TutorialTargetRegistry.new()
	_stub = Button.new()
	_stub.position = Vector2(600, 900)
	_stub.size = Vector2(120, 60)
	add_child(_stub)
	auto_free(_stub)
	for id: String in ["hud.top.funds", "hud.build.item.floor", "hud.build.item.office"]:
		_reg.register(StringName(id), _stub)
	_ctrl = TutorialController.new(_cfg, _probe, TutorialCapabilities.fixed(ALL_CAPS, ALL_CAPS))
	_layer = (load("res://src/tutorial/ui/tutorial_layer.tscn") as PackedScene).instantiate() as TutorialLayer
	add_child(_layer)
	auto_free(_layer)
	_layer.bind(_ctrl, _cfg, _reg)


func _complete_t01() -> void:
	_probe.emit_event("camera_moved")
	_probe.emit_event("hud_numbers_inspected", {"distinct": 5})


func _label_texts() -> Array[String]:
	var out: Array[String] = []
	for n: Node in _layer.panel().find_children("*", "Label", true, false):
		out.append((n as Label).text)
	return out


func test_every_step_has_a_target_id_in_the_spec_namespace() -> void:
	for id: String in _cfg.order:
		var t: String = str(_cfg.step(id).get("target_id", "<missing>"))
		assert_str(t).is_not_equal("<missing>")
		if t.is_empty():
			assert_str(id).is_equal("t15")  # hand-over has nothing to point at
			continue
		var ok: bool = false
		for p: String in SPEC_ID_PREFIXES:
			ok = ok or t.begins_with(p)
		assert_bool(ok).is_true()


func test_every_ui_copy_key_used_exists() -> void:
	for k: String in ["step_counter", "region", "next", "waiting", "done", "back", "skip", "hide", "show",
			"skip_step", "end_guide", "end_confirm", "end_confirm_yes", "keep_going", "skip_locked",
			"look_here", "review", "a11y_next", "a11y_back", "a11y_skip", "a11y_hide", "a11y_highlight"]:
		assert_bool(_cfg.copy.has("tutorial.ui." + k)).is_true()


func test_start_shows_first_step_text_counter_and_region() -> void:
	_ctrl.start()
	assert_bool(_layer.panel().visible).is_true()
	var texts: Array[String] = _label_texts()
	assert_array(texts).contains([_cfg.text("tutorial.t01.title"), _cfg.text("tutorial.t01.body"),
			_cfg.text("tutorial.t01.action"), "STEP 1 OF %d" % _cfg.order.size()])
	assert_str(_layer.panel().accessibility_name).is_equal("Guide, step 1 of %d" % _cfg.order.size())


func test_placeholders_resolve_from_step_data_and_text_vars() -> void:
	_ctrl.start()
	_complete_t01()
	_layer._end_done_hold()
	assert_str(_layer.shown_step()).is_equal("t02")
	assert_array(_label_texts()).contains(["Choose Floor and drag a run of at least 30 cells on floor 1."])
	_layer.set_text_vars({"cost": "$4,500"})
	_layer._end_done_hold()
	assert_str(_layer._t("tutorial.t02.done", "t02")).is_equal("Floor laid. It cost $4,500 in total.")


func test_done_is_held_before_the_next_step_then_advances() -> void:
	_ctrl.start()
	_complete_t01()
	assert_bool(_layer.is_holding_done()).is_true()
	assert_str(_layer.shown_step()).is_equal("t01")
	assert_array(_label_texts()).contains([_cfg.text("tutorial.t01.done")])
	_layer._process(1.3)
	assert_bool(_layer.is_holding_done()).is_false()
	assert_str(_layer.shown_step()).is_equal("t02")


func test_next_press_ends_the_done_hold_early() -> void:
	_ctrl.start()
	_complete_t01()
	_layer.panel().next_pressed.emit()
	assert_str(_layer.shown_step()).is_equal("t02")


func test_back_is_ui_only_and_never_touches_the_controller() -> void:
	_ctrl.start()
	_complete_t01()
	_layer._process(1.3)
	var before: Dictionary = _ctrl.state.to_dict()
	var steps_started: Array[String] = []
	_ctrl.step_started.connect(func(id: String) -> void: steps_started.append(id))
	_layer.panel().back_pressed.emit()
	assert_str(_layer.shown_step()).is_equal("t01")
	assert_int(_layer.panel().mode).is_equal(TutorialCoachPanel.Mode.REVIEW)
	assert_bool(_layer.highlight().has_target()).is_false()
	assert_str(_ctrl.current_step()).is_equal("t02")
	assert_dict(_ctrl.state.to_dict()).is_equal(before)
	assert_array(steps_started).is_empty()
	_layer.panel().next_pressed.emit()
	assert_str(_layer.shown_step()).is_equal("t02")
	assert_int(_layer.panel().mode).is_equal(TutorialCoachPanel.Mode.LIVE)


func test_highlight_follows_the_step_target_and_clears_on_done() -> void:
	_ctrl.start()
	assert_bool(_layer.highlight().has_target()).is_true()  # t01 -> hud.top.funds stub
	_complete_t01()
	assert_bool(_layer.highlight().has_target()).is_false()


func test_unresolvable_target_shows_panel_without_highlight() -> void:
	var reg := TutorialTargetRegistry.new()
	_layer.bind(_ctrl, _cfg, reg)
	_ctrl.start()
	assert_bool(_layer.panel().visible).is_true()
	assert_bool(_layer.highlight().has_target()).is_false()


func test_hint_levels_pulse_and_show_hint_text() -> void:
	_ctrl.start()
	_layer.note_idle(float(_cfg.step("t01")["stuck_s"]) + 0.1)
	assert_int(_layer.hint_level()).is_equal(1)
	assert_array(_label_texts()).contains([_cfg.text("tutorial.t01.hint1")])
	_layer.note_idle(float(_cfg.step("t01")["stuck_s"]))
	assert_array(_label_texts()).contains([_cfg.text("tutorial.t01.hint2")])


func test_reduce_motion_is_forwarded_to_the_highlight() -> void:
	_layer.reduce_motion = true
	assert_bool(_layer.highlight().reduce_motion).is_true()


func test_skip_is_disabled_until_can_skip_then_calls_controller() -> void:
	_ctrl.start()
	_layer._process(0.0)
	assert_bool(_skip_button().disabled).is_true()
	_ctrl.tick(11.0)
	_layer._process(0.0)
	assert_bool(_skip_button().disabled).is_false()
	_layer.panel().skip_step_pressed.emit()
	assert_str(_ctrl.current_step()).is_equal("t02")
	assert_array(_ctrl.state.skipped).contains(["t01"])


func test_end_guide_calls_controller_and_closes_panel() -> void:
	_ctrl.start()
	_layer.panel().end_guide_pressed.emit()
	assert_str(_ctrl.state.status).is_equal(TutorialState.LEFT)
	assert_bool(_layer.panel().visible).is_false()


func test_tick_controller_flag_defaults_false_and_gates_ticking() -> void:
	assert_bool(_layer.tick_controller).is_false()
	_ctrl.start()
	_layer._process(11.0)
	assert_bool(_ctrl.can_skip()).is_false()
	_layer.tick_controller = true
	_layer._process(11.0)
	assert_bool(_ctrl.can_skip()).is_true()


func test_hide_is_stored_in_state_and_restored_on_next_step() -> void:
	_ctrl.start()
	_layer.panel().set_hidden(true)
	assert_bool(_ctrl.state.hidden).is_true()
	_complete_t01()
	_layer._process(1.3)
	assert_bool(_layer.panel().is_collapsed).is_true()


func test_finish_after_done_hold_closes_the_panel() -> void:
	_ctrl.start()
	_ctrl.end_guide()
	assert_bool(_layer.panel().visible).is_false()


func test_highlight_accessibility_description_is_set_and_restored() -> void:
	_stub.accessibility_description = "orig"
	_ctrl.start()
	assert_str(_stub.accessibility_description).is_equal(_cfg.text("tutorial.ui.a11y_highlight"))
	_complete_t01()
	assert_str(_stub.accessibility_description).is_equal("orig")


func _skip_button() -> Button:
	for b: Node in _layer.panel().find_children("*", "Button", true, false):
		if (b as Button).text == _cfg.text("tutorial.ui.skip"):
			return b as Button
	return null
