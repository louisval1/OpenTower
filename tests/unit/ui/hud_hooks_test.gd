extends GdUnitTestSuite
## Tutorial HUD hooks (design/ui/tutorial-ux-spec.md section 13): id registry, queries, signals, input gate.

var _hud: Hud
var _model: TowerModel
var _catalog: FacilityCatalog
var _sim: Simulation


func before_test() -> void:
	_catalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	_model = TowerModel.new(_catalog)
	_hud = Hud.new()
	add_child(_hud)
	_hud.setup(_model, _catalog)
	_sim = Simulation.new(_model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file())
	_hud.bind_simulation(_sim)


func after_test() -> void:
	_hud.queue_free()


func test_every_static_id_resolves_or_is_null_safely() -> void:
	var built: Array[StringName] = []
	for id in HudTargets.STATIC_IDS:
		var c := _hud.get_ui_target(id)  # must not error
		var r := _hud.get_target_rect(id)
		var v := _hud.is_target_visible(id)
		if c == null:
			assert_bool(v).is_false()
			assert_that(r).is_equal(Rect2())
		else:
			built.append(id)
	for id: StringName in [&"hud.top.menu", &"hud.top.help", &"hud.top.date", &"hud.top.speed", &"hud.top.speed.pause",
			&"hud.top.funds", &"hud.top.population", &"hud.top.prestige", &"hud.top.report", &"hud.top.finance",
			&"hud.tools.inspect", &"hud.tools.bulldoze", &"hud.tools.pan", &"hud.tools.move", &"hud.tools.overlays", &"hud.tools.undo",
			&"hud.lift.button", &"hud.window.tower_report", &"hud.window.finance", &"hud.status", &"hud.toast", &"hud.minimap", &"hud.floor_nav"]:
		assert_bool(built.has(id)).is_true()
	# Not built yet: safe nulls.
	for id: StringName in [&"hud.dock.left", &"hud.dock.right.handle", &"hud.tools.redo", &"hud.bogus"]:
		assert_object(_hud.get_ui_target(id)).is_null()


func test_dynamic_ids_from_catalog() -> void:
	var tab_id := String(_catalog.tabs[0]["id"])
	assert_object(_hud.get_ui_target(StringName("hud.build.tab." + tab_id))).is_not_null()
	assert_object(_hud.get_ui_target(&"hud.build.tab.nope")).is_null()
	var first: FacilityDef = _catalog.defs_in_tab(tab_id)[0]
	assert_object(_hud.get_ui_target(StringName("hud.build.item." + first.id))).is_not_null()
	assert_object(_hud.get_ui_target(&"hud.build.item.nope")).is_null()


func test_speed_ids() -> void:
	for s: int in _sim.config.speeds:
		assert_object(_hud.get_ui_target(HudTargets.speed_id(s))).is_not_null()
	assert_int(HudTargets.speed_of(&"hud.top.speed.x8")).is_equal(8)
	assert_int(HudTargets.speed_of(&"hud.top.speed.pause")).is_equal(0)
	assert_int(HudTargets.speed_of(&"hud.top.funds")).is_equal(-1)


func test_reveal_path_for_item_on_other_tab() -> void:
	var other := ""
	for t in _catalog.tabs:
		if String(t["id"]) != _catalog.tabs[0]["id"] and not _catalog.defs_in_tab(String(t["id"])).is_empty():
			other = String(t["id"])
			break
	assert_str(other).is_not_empty()
	var def: FacilityDef = _catalog.defs_in_tab(other)[0]
	var path := _hud.get_reveal_path(StringName("hud.build.item." + def.id))
	assert_array(path).contains_exactly([StringName("hud.build.tab." + other)])
	assert_array(_hud.get_reveal_path(&"hud.window.finance")).contains_exactly([&"hud.top.finance"])
	assert_array(_hud.get_reveal_path(&"hud.top.funds")).is_empty()


func test_register_target_makes_future_ids_resolve() -> void:
	var c := Control.new()
	add_child(c)
	_hud.register_target(&"hud.minimap", c)
	assert_object(_hud.get_ui_target(&"hud.minimap")).is_same(c)
	_hud.register_target(&"hud.minimap", null)
	assert_object(_hud.get_ui_target(&"hud.minimap")).is_null()
	c.queue_free()


func test_world_to_screen_uses_canvas_transform() -> void:
	var p := _hud.world_to_screen(Vector2i(0, 0))
	var expect := get_viewport().get_canvas_transform() * (TowerGrid.cell_to_world(Vector2i.ZERO) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5)
	assert_vector(p).is_equal(expect)


func test_ghost_rect_empty_without_armed_item() -> void:
	assert_that(_hud.placement_ghost_rect()).is_equal(Rect2())


func test_help_button_and_signal() -> void:
	var help := _hud.get_ui_target(&"hud.top.help") as Button
	assert_object(help).is_not_null()
	var monitor := monitor_signals(_hud)
	help.pressed.emit()
	await assert_signal(monitor).is_emitted("help_requested", [])


func test_f1_emits_help() -> void:
	var monitor := monitor_signals(_hud)
	var ev := InputEventKey.new()
	ev.keycode = KEY_F1
	ev.pressed = true
	_hud._unhandled_key_input(ev)
	await assert_signal(monitor).is_emitted("help_requested", [])


func test_filter_deny_blocks_item_and_shows_reason() -> void:
	_hud.set_input_filter(func(_a: StringName, _t: StringName) -> Variant: return {"allow": false, "reason": "Not yet."})
	var monitor := monitor_signals(_hud)
	var tab_id := String(_catalog.tabs[0]["id"])
	var first: FacilityDef = _catalog.defs_in_tab(tab_id)[0]
	(_hud.get_ui_target(StringName("hud.build.item." + first.id)) as Button).pressed.emit()
	await assert_signal(monitor).is_not_emitted("item_chosen", [first.id])
	assert_str((_hud.get_ui_target(&"hud.status") as Label).text).is_equal("Not yet.")


func test_filter_deny_blocks_speed_hotkey_and_help() -> void:
	var seen: Array = []
	_hud.set_input_filter(func(a: StringName, t: StringName) -> Variant:
		seen.append([a, t])
		return "Wait for the guide.")
	_sim.set_speed(1)
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	_hud._unhandled_key_input(ev)
	assert_int(_sim.speed()).is_equal(1)
	assert_array(seen).contains([[&"toggle_pause", &"hud.top.speed.pause"]])
	assert_str((_hud.get_ui_target(&"hud.status") as Label).text).is_equal("Wait for the guide.")
	var monitor := monitor_signals(_hud)
	(_hud.get_ui_target(&"hud.top.help") as Button).pressed.emit()
	await assert_signal(monitor).is_not_emitted("help_requested")


func test_filter_allow_lets_hotkey_through() -> void:
	_hud.set_input_filter(func(_a: StringName, _t: StringName) -> Variant: return true)
	_sim.set_speed(1)
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	_hud._unhandled_key_input(ev)
	assert_int(_sim.speed()).is_equal(0)


func test_filter_deny_blocks_report_toggle() -> void:
	_hud.set_input_filter(func(_a: StringName, _t: StringName) -> Variant: return false)
	_hud.get_ui_target(&"hud.top.report").set_pressed_no_signal(true)
	(_hud.get_ui_target(&"hud.top.report") as Button).pressed.emit()
	assert_bool(_hud.is_tower_report_open()).is_false()
	assert_bool((_hud.get_ui_target(&"hud.top.report") as Button).button_pressed).is_false()


func test_normalize_reply_formats() -> void:
	assert_bool(HudTargets.normalize_reply(null)["allow"]).is_true()
	assert_bool(HudTargets.normalize_reply(false)["allow"]).is_false()
	assert_str(HudTargets.normalize_reply("no")["reason"]).is_equal("no")
	assert_bool(HudTargets.normalize_reply("")["allow"]).is_true()
	assert_str(HudTargets.normalize_reply([false, "r"])["reason"]).is_equal("r")


func test_speed_and_pause_signals() -> void:
	var monitor := monitor_signals(_hud)
	(_hud.get_ui_target(&"hud.top.speed.pause") as Button).pressed.emit()
	await assert_signal(monitor).is_emitted("speed_changed", [0])
	await assert_signal(monitor).is_emitted("pause_toggled", [true])
	var three := HudTargets.speed_id(8)
	if _hud.get_ui_target(three) != null:
		(_hud.get_ui_target(three) as Button).pressed.emit()
		await assert_signal(monitor).is_emitted("speed_changed", [8])
		await assert_signal(monitor).is_emitted("pause_toggled", [false])


func test_tab_chosen_signal() -> void:
	var monitor := monitor_signals(_hud)
	var tab_id := String(_catalog.tabs[0]["id"])
	(_hud.get_ui_target(StringName("hud.build.tab." + tab_id)) as Button).pressed.emit()
	await assert_signal(monitor).is_emitted("tab_chosen", [tab_id])


func test_window_closed_and_report_signals() -> void:
	var monitor := monitor_signals(_hud)
	_hud.set_tower_report(true)
	_hud.set_tower_report(false)
	await assert_signal(monitor).is_emitted("window_closed", [&"hud.window.tower_report"])
	_hud.set_finance_report(true)
	_hud.set_finance_report(false)
	await assert_signal(monitor).is_emitted("window_closed", [&"hud.window.finance"])


func test_facility_selected_signal() -> void:
	var monitor := monitor_signals(_hud)
	_hud.inspect_placement(null)
	await assert_signal(monitor).is_emitted("facility_selected", [-1])


func test_notify_signals() -> void:
	var monitor := monitor_signals(_hud)
	_hud.notify_placement_committed("lobby", Vector2i(3, 0), 0)
	_hud.notify_placement_rejected("office", "Not enough money.")
	_hud.notify_dock_toggled(&"left", true)
	await assert_signal(monitor).is_emitted("placement_committed", ["lobby", Vector2i(3, 0), 0])
	await assert_signal(monitor).is_emitted("placement_rejected", ["office", "Not enough money."])
	await assert_signal(monitor).is_emitted("dock_toggled", [&"left", true])


func test_camera_moved_on_canvas_transform_change() -> void:
	var vp := get_viewport()
	var saved := vp.get_canvas_transform()
	_hud.poll_camera()
	var monitor := monitor_signals(_hud)
	vp.set_canvas_transform(Transform2D(0.0, Vector2(-500, -300)))
	_hud.poll_camera()
	vp.set_canvas_transform(saved)
	await assert_signal(monitor).is_emitted("camera_moved", [Rect2(500, 300, vp.get_visible_rect().size.x, vp.get_visible_rect().size.y)])


func test_touch_card_tap_selects_without_popup_and_collapse_keeps_selection() -> void:
	_hud.set_touch_mode(true)
	var first: FacilityDef = _catalog.defs_in_tab(String(_catalog.tabs[0]["id"]))[0]
	var chosen: Array[String] = []
	_hud.item_chosen.connect(func(id: String) -> void: chosen.append(id))
	var card := _hud.get_ui_target(StringName("hud.build.item." + first.id)) as BuildCard
	card.pressed.emit()  # a plain tap: no long-press, so no suppression
	assert_array(chosen).is_equal([first.id])
	assert_bool(_hud.is_bar_collapsed()).is_true()
	assert_bool(_hud._popup.visible).is_false()
	assert_bool(_hud._item_buttons.has(first.id)).is_true()  # card row is kept, only hidden


func test_touch_card_hover_never_opens_popup_portrait() -> void:
	get_viewport().size = Vector2i(820, 1180)
	_hud.set_touch_mode(true)
	var first: FacilityDef = _catalog.defs_in_tab(String(_catalog.tabs[0]["id"]))[0]
	var card := _hud.get_ui_target(StringName("hud.build.item." + first.id)) as BuildCard
	assert_bool(card.touch_mode).is_true()
	card._on_mouse_entered()
	assert_bool(card._hover_timer.is_stopped()).is_true()
	card.pressed.emit()
	assert_bool(_hud._popup.visible).is_false()


func test_speed_ladder_buttons_and_labels() -> void:
	# Two-clock pace: pause plus four speeds, captions are multipliers of the default speed.
	assert_int(_hud._speed_buttons.size()).is_equal(5)
	var want := {0: "||", 1: "x0.25", 4: "x1", 8: "x2", 16: "x4"}
	for s: int in want:
		assert_str((_hud._speed_buttons[s] as Button).text).is_equal(want[s])
	assert_str((_hud._speed_buttons[4] as Button).tooltip_text).is_equal("Normal (x1): 1 game day = 5 min")
	assert_int(_sim.speed()).is_equal(_sim.config.default_speed)
	assert_bool((_hud._speed_buttons[_sim.config.default_speed] as Button).button_pressed).is_true()


func test_speed_cycle_order_and_folded_label() -> void:
	_hud._fold_speeds(true)
	_sim.set_speed(4)
	_hud._refresh_sim()
	var order: Array[int] = []
	for i: int in 5:
		_hud._cycle_speed()
		order.append(_sim.speed())
	assert_array(order).is_equal([8, 16, 1, 4, 8])
	_hud._refresh_sim()
	assert_str(_hud._speed_cycle.text).is_equal("x2")
	_hud._choose_speed(0)
	_hud._refresh_sim()
	assert_str(_hud._speed_cycle.text).is_equal("x2")  # paused: shows the last running speed
	_hud._cycle_speed()  # from pause: the step after the last running speed
	assert_int(_sim.speed()).is_equal(16)
