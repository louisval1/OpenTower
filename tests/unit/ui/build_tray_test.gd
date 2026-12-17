extends GdUnitTestSuite
## BuildTray: pure rules (tab action, dismiss table, reverse duration, tray_height cap) and the real Hud
## strip plus tray state machine. Story type: UI (design/ui/topbar-buildbar-redesign.md 3.2, 3.3, 3.6).


func _hud(reduce: bool = true, win := Vector2i(1280, 720)) -> Hud:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var sv := Window.new()
	sv.size = win
	sv.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	sv.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	sv.content_scale_size = Vector2i(1280, 720)
	add_child(sv)
	var hud := Hud.new()
	hud.reduce_motion = reduce
	sv.add_child(hud)
	hud.setup(model, catalog)
	var sim: Simulation = auto_free(Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))
	hud.bind_simulation(sim)
	return hud


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


# --- pure rules ---------------------------------------------------------------------------------

func test_tray_height_cap_is_30_percent_with_strip() -> void:
	for vp_h in [720.0, 768.0, 1080.0]:
		var h := LayoutMetrics.tray_height(vp_h, 56.0, 9999.0, 0.0)
		assert_float(h + 56.0).is_less_equal(0.30 * vp_h + 0.001)


func test_tray_height_natural_below_cap_and_floor_wins() -> void:
	assert_float(LayoutMetrics.tray_height(1080.0, 56.0, 150.0)).is_equal(150.0)
	assert_float(LayoutMetrics.tray_height(300.0, 56.0, 150.0, 120.0)).is_equal(120.0)
	assert_float(LayoutMetrics.tray_height(100.0, 56.0, 150.0)).is_equal(0.0)


func test_tab_action_table() -> void:
	assert_int(BuildTray.tab_action(false, "a", "a")).is_equal(BuildTray.TabAction.OPEN)
	assert_int(BuildTray.tab_action(true, "a", "a")).is_equal(BuildTray.TabAction.CLOSE)
	assert_int(BuildTray.tab_action(true, "a", "b")).is_equal(BuildTray.TabAction.SWITCH)


func test_dismiss_table() -> void:
	assert_bool(BuildTray.world_tap_closes(true, false, false)).is_true()
	assert_bool(BuildTray.world_tap_closes(true, true, false)).is_false()  # a drag never closes
	assert_bool(BuildTray.world_tap_closes(false, false, false)).is_false()
	assert_bool(BuildTray.world_tap_closes(true, false, true)).is_false()  # placing keeps it open
	assert_bool(BuildTray.card_pick_closes(true)).is_true()
	assert_bool(BuildTray.card_pick_closes(false)).is_false()


func test_reverse_duration_scales_and_has_a_floor() -> void:
	assert_float(BuildTray.reverse_duration(0.22, 1.0)).is_equal_approx(0.22, 0.0001)
	assert_float(BuildTray.reverse_duration(0.22, 0.5)).is_equal_approx(0.11, 0.0001)
	assert_float(BuildTray.reverse_duration(0.18, 0.1)).is_equal(BuildTray.MIN_REVERSE_S)


# --- real Hud -------------------------------------------------------------------------------------

func test_strip_is_slim_and_tray_starts_closed() -> void:
	var hud := _hud()
	await _settle()
	assert_bool(hud.is_tray_open()).is_false()
	assert_bool(hud.is_bar_collapsed()).is_true()
	assert_float(hud._bottom_bar.size.y).is_less_equal(64.0)
	assert_bool(hud._tray.visible).is_false()


func test_reduce_motion_open_close_is_instant() -> void:
	var hud := _hud(true)
	await _settle()
	hud.open_tray("structure")
	assert_bool(hud._tray.is_animating()).is_false()
	assert_bool(hud._tray.visible).is_true()
	assert_float(hud._tray.openness()).is_equal(1.0)
	hud.close_tray()
	assert_float(hud._tray.openness()).is_equal(0.0)
	assert_bool(hud._tray.visible).is_false()


func test_open_tray_stays_within_30_percent_and_does_not_resize_world() -> void:
	var hud := _hud(true)
	await _settle()
	var strip_h: float = hud._bottom_bar.size.y
	hud.open_tray(String(hud._catalog.tabs[0]["id"]))
	await _settle()
	var vp := hud.get_viewport().get_visible_rect().size
	assert_float(hud._bottom_bar.size.y).is_equal(strip_h)
	assert_float(hud._tray.size.y + strip_h).is_less_equal(0.30 * vp.y + 0.5)
	assert_float(hud._tray.global_position.y + hud._tray.size.y).is_equal_approx(hud._bottom_bar.global_position.y, 1.0)


func test_active_tab_press_toggles_and_other_tab_switches() -> void:
	var hud := _hud(true)
	await _settle()
	var a := String(hud._catalog.tabs[0]["id"])
	var b := String(hud._catalog.tabs[1]["id"])
	hud._on_tab_pressed(a)
	assert_bool(hud.is_tray_open()).is_true()
	hud._on_tab_pressed(b)
	assert_bool(hud.is_tray_open()).is_true()
	assert_str(hud._tab).is_equal(b)
	hud._on_tab_pressed(b)
	assert_bool(hud.is_tray_open()).is_false()


func test_hotkey_never_closes_and_bar_collapsed_shim() -> void:
	var hud := _hud(true)
	await _settle()
	var a := String(hud._catalog.tabs[0]["id"])
	hud._on_tab_pressed(a, false)
	hud._on_tab_pressed(a, false)
	assert_bool(hud.is_tray_open()).is_true()
	hud.set_bar_collapsed(true)
	assert_bool(hud.is_bar_collapsed()).is_true()
	hud.set_bar_collapsed(false)
	assert_bool(hud.is_tray_open()).is_true()


func test_tower_report_closes_tray() -> void:
	var hud := _hud(true)
	await _settle()
	hud.open_tray(String(hud._catalog.tabs[0]["id"]))
	hud.set_finance_report(true)
	assert_bool(hud.is_tray_open()).is_false()


func test_animated_open_reverses_mid_flight() -> void:
	var hud := _hud(false)
	await _settle()
	hud.open_tray(String(hud._catalog.tabs[0]["id"]))
	assert_bool(hud._tray.is_animating()).is_true()
	assert_float(hud._tray.last_duration()).is_equal_approx(BuildTray.OPEN_S, 0.001)
	await get_tree().create_timer(0.08).timeout
	hud.close_tray()
	assert_bool(hud._tray.is_open()).is_false()
	assert_bool(hud._tray.is_animating()).is_true()
	assert_float(hud._tray.last_duration()).is_less(BuildTray.CLOSE_S)
	assert_float(hud._tray.last_duration()).is_greater_equal(BuildTray.MIN_REVERSE_S)
	await get_tree().create_timer(0.3).timeout
	assert_bool(hud._tray.visible).is_false()


# --- content-sized shelf ---------------------------------------------------------------------------

func test_tray_panel_width_hugs_few_cards_and_fills_on_overflow() -> void:
	assert_float(Hud.tray_panel_width(200.0, 1280.0)).is_equal(360.0)  # min width
	assert_float(Hud.tray_panel_width(700.0, 1280.0)).is_equal(700.0)  # hugs
	assert_float(Hud.tray_panel_width(1500.0, 1280.0)).is_equal(1280.0)  # overflow: full, scrolls


func test_single_card_tab_is_a_compact_shelf() -> void:
	var hud := _hud(true)
	await _settle()
	var food := ""
	var most := ""
	var most_n := 0
	var fewest := 99
	for t in hud._catalog.tabs:
		var n: int = hud._catalog.defs_in_tab(String(t["id"])).size()
		if n < fewest:
			fewest = n
			food = String(t["id"])
		if n > most_n:
			most_n = n
			most = String(t["id"])
	hud.open_tray(most)
	await _settle()
	var tall := hud._tray.size.y
	hud.open_tray(food)
	hud._show_tab(food)
	await _settle()
	await _settle()
	var pad_y: float = hud._tray.panel.get_theme_stylebox("panel").get_minimum_size().y
	assert_float(hud._tray.size.y).is_equal_approx(BuildCard.CARD_H + pad_y, 1.0)  # card row plus padding only
	assert_float(hud._tray.panel_width()).is_less(hud._bottom_bar.size.x)
	assert_float(hud._tray.panel.size.x).is_equal(hud._tray.panel_width())


func test_height_eases_on_tab_switch_unless_reduce_motion() -> void:
	var hud := _hud(false)
	await _settle()
	var tray: BuildTray = hud._tray
	tray.set_open(true)
	tray.place(Rect2(0, 400, 1280, 150), 1280.0)
	tray.reduce_motion = true
	tray.place(Rect2(0, 440, 1280, 110), 400.0)
	assert_float(tray.size.y).is_equal(110.0)
	assert_float(tray.panel_width()).is_equal(400.0)
	tray.reduce_motion = false
	await get_tree().create_timer(0.3).timeout
	tray.place(Rect2(0, 400, 1280, 150), 400.0)
	assert_float(tray.size.y).is_equal(110.0)  # eased, not jumped
	await get_tree().create_timer(0.3).timeout
	assert_float(tray.size.y).is_equal_approx(150.0, 0.5)
	assert_float(tray.position.y + tray.size.y).is_equal_approx(550.0, 0.5)
