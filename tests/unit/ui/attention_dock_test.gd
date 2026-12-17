extends GdUnitTestSuite
## Left Attention dock folds: folded by default, chevron/icon toggle, problem badge, auto-fold on build mode,
## folded rect stays inside the layout rect. Story type: UI (BLOCKING). Playtest bug: dock never folded.

const RECT := Rect2(76.0, 68.0, 320.0, 190.0)


func _ui_with_sim() -> Array:
	var w: Dictionary = FireTestKit.world(12)
	var sim: Simulation = w["sim"]
	var ui: EventsUi = auto_free(EventsUi.new())
	add_child(ui)
	ui.setup(sim, Theme.new(), null)
	ui.set_dock_rect(RECT, false)
	return [ui, sim]


func _hud() -> Array:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	hud.setup(model, catalog)
	var sim: Simulation = auto_free(Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))
	hud.bind_simulation(sim)
	var ui: EventsUi = hud.attach_events_ui()
	return [hud, ui]


func test_default_is_folded_with_icon_shown() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	assert_bool(ui.is_user_collapsed()).is_true()
	assert_bool(ui._dock.visible).is_false()
	assert_bool(ui._icon.visible).is_true()
	assert_bool(ui.is_log_open()).is_false()


func test_toggle_open_and_close_without_opening_log() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	var monitor := monitor_signals(ui)
	ui._icon.pressed.emit()
	assert_bool(ui.is_user_collapsed()).is_false()
	assert_bool(ui._dock.visible).is_true()
	assert_bool(ui._icon.visible).is_false()
	assert_bool(ui.is_log_open()).is_false()
	assert_float(ui._fold_btn.custom_minimum_size.y).is_greater_equal(48.0)
	ui._fold_btn.pressed.emit()
	assert_bool(ui.is_user_collapsed()).is_true()
	assert_bool(ui._dock.visible).is_false()
	await assert_signal(monitor).is_emitted("dock_collapsed_changed", [false])
	await assert_signal(monitor).is_emitted("dock_collapsed_changed", [true])


func test_log_button_still_opens_log() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	ui.set_user_collapsed(false)
	ui.toggle_log()
	assert_bool(ui.is_log_open()).is_true()


func test_layout_collapse_overrides_expanded_and_icon_opens_log() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	ui.set_user_collapsed(false)
	ui.set_dock_rect(Rect2(76.0, 68.0, 48.0, 48.0), true)
	assert_bool(ui._dock.visible).is_false()
	assert_bool(ui._icon.visible).is_true()
	ui._icon.pressed.emit()
	assert_bool(ui.is_log_open()).is_true()
	assert_bool(ui.is_user_collapsed()).is_false()  # the user choice is kept for when room returns


func test_badge_counts_open_problems_and_flags_new_ones() -> void:
	var r := _ui_with_sim()
	var ui: EventsUi = r[0]
	var sim: Simulation = r[1]
	ui.reduce_motion = true
	assert_str(ui.icon_text()).is_equal("0")
	sim.model.credit(1000000)
	sim.events.force(sim, "power_cut")
	SimFixtures.run(sim, 30)
	var n: int = sim.problem_feed.ranked(int(sim.clock.time_minutes())).size()
	assert_int(n).is_greater(0)
	assert_str(ui.icon_text()).is_equal("!%d" % n)  # text cue, not colour only
	ui.set_user_collapsed(false)
	ui.set_user_collapsed(true)
	assert_str(ui.icon_text()).is_equal(str(n))  # seen: plain count


func test_folded_rect_is_inside_layout_rect_and_min_48() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	var folded := Rect2(Vector2(ui._icon.offset_left, ui._icon.offset_top),
			Vector2(ui._icon.offset_right - ui._icon.offset_left, ui._icon.offset_bottom - ui._icon.offset_top))
	assert_bool(RECT.encloses(folded)).is_true()
	assert_float(folded.size.x).is_greater_equal(48.0)
	assert_float(folded.size.y).is_greater_equal(48.0)


func test_build_mode_folds_open_dock_and_never_reopens() -> void:
	var r := _hud()
	var hud: Hud = r[0]
	var ui: EventsUi = r[1]
	var monitor := monitor_signals(hud)
	ui.set_user_collapsed(false)
	assert_bool(ui.is_user_collapsed()).is_false()
	hud.set_active(BuildController.Tool.PLACE, "office")
	assert_bool(ui.is_user_collapsed()).is_true()
	await assert_signal(monitor).is_emitted("dock_toggled", [&"left", true])
	hud.set_active(BuildController.Tool.INSPECT, "")
	assert_bool(ui.is_user_collapsed()).is_true()  # fold only


func test_hud_default_folded_in_real_layout() -> void:
	var r := _hud()
	var ui: EventsUi = r[1]
	await get_tree().process_frame
	assert_bool(ui.is_user_collapsed()).is_true()
	assert_bool(ui._icon.visible).is_true()


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


func test_icon_expands_dock_when_user_folded_and_layout_fits() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	ui._icon.pressed.emit()
	assert_bool(ui.is_log_open()).is_false()
	assert_bool(ui._dock.visible).is_true()


func test_icon_opens_log_only_when_layout_forces_collapse() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	ui.set_dock_rect(Rect2(76.0, 68.0, 48.0, 48.0), true)
	ui._icon.pressed.emit()
	assert_bool(ui.is_log_open()).is_true()
	assert_bool(ui.is_user_collapsed()).is_true()


func test_esc_closes_log() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	ui.set_log_open(true)
	ui._unhandled_key_input(_esc())
	assert_bool(ui.is_log_open()).is_false()


func test_press_outside_closes_log_and_inside_keeps_it() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	ui.set_log_open(true)
	var inside := InputEventMouseButton.new()
	inside.pressed = true
	inside.button_index = MOUSE_BUTTON_LEFT
	inside.position = ui._log_win.get_global_rect().get_center()
	ui._unhandled_input(inside)
	assert_bool(ui.is_log_open()).is_true()
	var outside := inside.duplicate() as InputEventMouseButton
	outside.position = Vector2(-50.0, -50.0)
	ui._unhandled_input(outside)
	assert_bool(ui.is_log_open()).is_false()


func test_log_size_fits_small_viewport() -> void:
	var s := EventsUi.log_size_for(Vector2(800.0, 600.0))
	assert_float(s.x).is_less_equal(800.0)
	assert_float(s.y).is_less_equal(600.0)
	assert_vector(EventsUi.log_size_for(Vector2(1920.0, 1080.0))).is_equal(EventsUi.LOG_SIZE)


func test_expanded_empty_dock_shows_all_quiet() -> void:
	var ui: EventsUi = _ui_with_sim()[0]
	ui.set_user_collapsed(false)
	assert_bool(ui._empty.visible).is_true()
	assert_str(ui._empty.text).is_not_empty()


func test_esc_closing_tray_releases_tab_focus() -> void:
	var pair := _hud()
	var hud: Hud = pair[0]
	hud.open_tray("structure")
	var tab: Control = null
	for id: String in hud._tab_buttons:
		tab = hud._tab_buttons[id]
		break
	tab.grab_focus()
	hud._unhandled_key_input(_esc())
	assert_bool(tab.has_focus()).is_false()
