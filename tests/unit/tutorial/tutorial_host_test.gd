extends GdUnitTestSuite
## TutorialHost: lazy start on Help, registry delegation, probe feeds, setting default.
## Fakes: FakeHud (signals + get_ui_target) and a FakeBuilder (selection_changed).

const ALL_CAPS: Array[String] = ["problem_feed", "stress_overlay", "tenant_wishes"]


class FakeHud extends Node:
	signal lift_overlay_toggled(on: bool)
	signal tower_report_toggled(on: bool)
	signal finance_report_toggled(on: bool)
	signal camera_moved(rect: Rect2)
	var target: Control

	func get_ui_target(id: StringName) -> Control:
		return target if id == &"hud.top.funds" else null

	func get_reveal_path(id: StringName) -> Array[StringName]:
		return [&"hud.top.report"] if id == &"hud.window.tower_report" else ([] as Array[StringName])


class FakeBuilder extends Node:
	signal selection_changed(p: TowerModel.Placement)


var _hud: FakeHud
var _builder: FakeBuilder
var _host: TutorialHost
var _events: Array[String] = []


func before_test() -> void:
	_hud = auto_free(FakeHud.new())
	_hud.target = auto_free(Button.new())
	_builder = auto_free(FakeBuilder.new())
	_host = auto_free(TutorialHost.new())
	add_child(_host)
	var caps := TutorialCapabilities.fixed(ALL_CAPS, ALL_CAPS)
	_host.setup(_hud, null, null, _builder, null, caps)
	_events.clear()
	_host.probe.event_emitted.connect(func(e: String, _p: Dictionary) -> void: _events.append(e))


func test_auto_start_setting_defaults_to_false() -> void:
	assert_bool(TutorialHost.auto_start_enabled()).is_false()


func test_not_started_until_help() -> void:
	assert_bool(_host.is_running()).is_false()
	assert_str(_host.controller.state.status).is_equal(TutorialState.UNSEEN)
	assert_bool(_host.layer.panel().visible).is_false()


func test_help_starts_guide_and_shows_panel() -> void:
	_host.on_help_requested()
	assert_bool(_host.is_running()).is_true()
	assert_str(_host.controller.current_step()).is_equal(_host.config.order[0])
	assert_bool(_host.layer.panel().visible).is_true()


func test_second_help_while_running_does_not_restart() -> void:
	_host.on_help_requested()
	_host.controller.end_guide()
	_host.on_help_requested()  # replays after leaving
	assert_bool(_host.is_running()).is_true()
	var step := _host.controller.current_step()
	_host.on_help_requested()
	assert_str(_host.controller.current_step()).is_equal(step)


func test_registry_delegates_to_hud() -> void:
	assert_object(_host.registry.get_target(&"hud.top.funds")).is_same(_hud.target)
	assert_object(_host.registry.get_target(&"hud.nope")).is_null()
	assert_array(_host.registry.get_reveal_path(&"hud.window.tower_report")).contains_exactly([&"hud.top.report"])


func test_probe_is_inert_until_help() -> void:
	_hud.camera_moved.emit(Rect2())
	assert_array(_events).is_empty()


func test_hud_signals_feed_probe() -> void:
	_host.on_help_requested()
	_events.clear()
	_settle_camera()
	_hud.camera_moved.emit(Rect2(0, 0, 100, 100))
	_hud.lift_overlay_toggled.emit(true)
	_hud.tower_report_toggled.emit(true)
	assert_array(_events).contains_exactly(["camera_moved", "lift_overlay_toggled", "tower_report_toggled"])


func test_selection_feeds_panel_event_only_for_a_placement() -> void:
	_host.on_help_requested()
	_events.clear()
	_builder.selection_changed.emit(null)
	assert_array(_events).is_empty()
	_builder.selection_changed.emit(TowerModel.Placement.new())
	assert_array(_events).contains_exactly(["facility_panel_opened"])


func test_build_controller_emits_placement_signals() -> void:
	var cat := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var m := TowerModel.new(cat)
	var bc: BuildController = auto_free(BuildController.new())
	bc.model = m  # setup() now needs a camera (touch router); _report_place only emits signals
	bc.catalog = cat
	var got: Array = []
	bc.placement_committed.connect(func(d: String, c: Vector2i, f: int) -> void: got.append([d, c, f]))
	bc.placement_rejected.connect(func(d: String, r: String) -> void: got.append([d, r]))
	var floor_def := cat.get_def("floor")
	bc._report_place(floor_def, TowerModel.Result.OK, 2, Vector2i(5, 3))
	bc._report_place(floor_def, TowerModel.Result.NOTHING_THERE, 0, Vector2i(5, 3))
	assert_array(got).has_size(2)
	assert_array(got[0]).contains_exactly(["floor", Vector2i(5, 3), 3])
	assert_array(got[1]).contains_exactly(["floor", TowerModel.result_text(TowerModel.Result.NOTHING_THERE)])


# --- camera gate -----------------------------------------------------------------------------------

func _settle_camera() -> void:
	_host.camera_tick(float(_host.config.globals["camera_settle_s"]) + 0.1)


func test_camera_layout_settle_is_ignored() -> void:
	_host.on_help_requested()
	_events.clear()
	_hud.camera_moved.emit(Rect2(0, 0, 100, 100))  # first-frame layout
	_host.camera_tick(0.3)
	_hud.camera_moved.emit(Rect2(0, 0, 120, 100))  # zoom settling restarts the window
	_host.camera_tick(0.3)
	assert_bool(_host.is_camera_armed()).is_false()
	_hud.camera_moved.emit(Rect2(0, 0, 130, 100))
	assert_array(_events).is_empty()


func test_camera_real_pan_after_settle_is_forwarded() -> void:
	_host.on_help_requested()
	_hud.camera_moved.emit(Rect2(0, 0, 100, 100))
	_settle_camera()
	assert_bool(_host.is_camera_armed()).is_true()
	_events.clear()
	_hud.camera_moved.emit(Rect2(1, 0, 100, 100))  # within epsilon
	assert_array(_events).is_empty()
	_hud.camera_moved.emit(Rect2(200, 0, 100, 100))
	assert_array(_events).contains_exactly(["camera_moved"])


func test_camera_suppressed_pan_is_ignored_and_window_restarts() -> void:
	_host.on_help_requested()
	_hud.camera_moved.emit(Rect2(0, 0, 100, 100))
	_settle_camera()
	_events.clear()
	_host.suppress_camera(true)
	_hud.camera_moved.emit(Rect2(500, 0, 100, 100))  # the layer's own pan
	_host.suppress_camera(false)
	_hud.camera_moved.emit(Rect2(510, 0, 100, 100))  # tail of the pan, window not yet re-settled
	assert_array(_events).is_empty()
	_settle_camera()
	_hud.camera_moved.emit(Rect2(515, 0, 100, 100))  # within epsilon of the new settled rect
	assert_array(_events).is_empty()
	_hud.camera_moved.emit(Rect2(900, 0, 100, 100))
	assert_array(_events).contains_exactly(["camera_moved"])


func test_camera_not_armed_until_step_shown() -> void:
	_settle_camera()  # guide not started: no step shown
	assert_bool(_host.is_camera_armed()).is_false()
