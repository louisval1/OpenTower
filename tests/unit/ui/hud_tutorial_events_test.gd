extends GdUnitTestSuite
## HUD -> TutorialProbe inspection events: hud_numbers_inspected, person_selected, facility_panel_opened
## (visible_s), tower_report_tab, requirement_row_inspected, continue_pressed. Story type: UI/Logic.

var _hud: Hud
var _model: TowerModel
var _catalog: FacilityCatalog
var _sim: Simulation
var _probe: TutorialProbe
var _events: Array[Dictionary] = []
var _now_ms: int = 0


func before_test() -> void:
	_catalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	_model = TowerModel.new(_catalog)
	_hud = auto_free(Hud.new())
	add_child(_hud)
	_hud.setup(_model, _catalog)
	_sim = auto_free(Simulation.new(_model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))
	_hud.bind_simulation(_sim)
	_probe = auto_free(TutorialProbe.new())
	_events.clear()
	_probe.event_emitted.connect(func(e: String, p: Dictionary) -> void: _events.append({"e": e, "p": p}))
	_probe.bind_hud(_hud)


func _named(event: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in _events:
		if r["e"] == event:
			out.append(r["p"] as Dictionary)
	return out


func _click(c: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	c.gui_input.emit(ev)


func test_numbers_click_reports_which_and_distinct_count() -> void:
	_click(_hud.get_ui_target(&"hud.top.funds").get_parent().get_parent() as Control)
	_click(_hud.get_ui_target(&"hud.top.funds").get_parent().get_parent() as Control)
	var got := _named("hud_numbers_inspected")
	assert_int(got.size()).is_equal(2)
	assert_str(got[0]["which"]).is_equal("funds")
	assert_int(got[1]["distinct"]).is_equal(1)
	_click(_hud.get_ui_target(&"hud.top.population").get_parent().get_parent() as Control)
	assert_int(_named("hud_numbers_inspected")[2]["distinct"]).is_equal(2)


func test_person_selected_payload_defaults_to_calm_for_unknown_person() -> void:
	_hud.notify_person_selected(999999)
	var got := _named("person_selected")
	assert_int(got.size()).is_equal(1)
	assert_int(got[0]["uid"]).is_equal(999999)
	assert_int(got[0]["tint"]).is_equal(StressModel.Tint.CALM)
	_hud.notify_person_selected(5, StressModel.Tint.ANGRY)
	assert_int(_named("person_selected")[1]["tint"]).is_equal(StressModel.Tint.ANGRY)


func test_facility_panel_opened_carries_visible_seconds_on_close() -> void:
	_hud.attach_rent_panel()
	var insp := _hud.get_inspector()
	insp.time_source = func() -> int: return _now_ms
	var x := _catalog.start_lobby_x
	assert_int(_model.place("snack_bar", Vector2i(x, 0))).is_equal(TowerModel.Result.OK)
	var lobby: TowerModel.Placement = _model.placement_at(Vector2i(x, 0))
	assert_object(lobby).is_not_null()
	_now_ms = 1000
	_hud.facility_selected.emit(lobby.uid)
	assert_bool(insp.visible).is_true()
	assert_int(_named("facility_panel_opened").size()).is_equal(0)  # reported once the viewing ends
	_now_ms = 4500
	insp.close()
	var got := _named("facility_panel_opened")
	assert_int(got.size()).is_equal(1)
	assert_int(got[0]["uid"]).is_equal(lobby.uid)
	assert_str(got[0]["def_id"]).is_equal(lobby.def_id)
	assert_float(got[0]["visible_s"]).is_equal_approx(3.5, 0.001)


func test_report_links_emit_tab_and_row_events() -> void:
	_hud._refresh_report(_sim.tier_progress())
	var text := _hud._report_label.text
	assert_str(text).contains("[url=tab:population]")
	assert_str(text).contains("[url=tab:requirements]")
	_hud._on_report_meta("tab:requirements")
	assert_str(_named("tower_report_tab")[0]["tab"]).is_equal("requirements")
	var rows: Array = _sim.tier_progress()["rows"]
	var id := String((rows[0] as Dictionary)["id"])
	assert_str(text).contains("[url=row:%s]" % id)
	_hud._on_report_meta("row:" + id)
	assert_str(_named("requirement_row_inspected")[0]["row_id"]).is_equal(id)
	_hud._on_report_meta("junk")
	assert_int(_events.size()).is_equal(2)


func test_continue_pressed_emits_event() -> void:
	_hud.notify_continue_pressed()
	assert_int(_named("continue_pressed").size()).is_equal(1)
