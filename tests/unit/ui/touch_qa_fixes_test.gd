extends GdUnitTestSuite
## QA pass 2 fixes: attention icon at 800x1280, compact top bar, touch tab heights, centre cluster. Story type: UI.


func _build(css: Vector2, dpr: float = 1.0) -> Array:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var sv: Window = Window.new()
	sv.size = Vector2i(css * dpr)
	sv.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	sv.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	sv.content_scale_size = Vector2i(1280, 720)
	sv.content_scale_factor = LayoutMetrics.web_auto_factor(css * dpr, dpr)
	add_child(sv)
	var hud: Hud = Hud.new()
	sv.add_child(hud)
	hud.setup(model, catalog)
	var sim: Simulation = auto_free(Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))
	hud.bind_simulation(sim)
	hud.attach_events_ui()
	hud.set_touch_mode(true)
	return [hud, sv]


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func test_attention_icon_tap_opens_dock_800x1280() -> void:
	var built := _build(Vector2(800, 1280))
	var hud: Hud = built[0]
	await _settle()
	var ev: EventsUi = hud._events_ui
	assert_bool(ev._icon.is_visible_in_tree()).is_true()
	ev._icon.pressed.emit()
	await _settle()
	assert_bool(ev._dock.is_visible_in_tree() or ev.is_log_open()).is_true()
	assert_bool(ev.is_dock_folded() and not ev.is_log_open()).is_false()


func test_attention_rect_blocker_collapse_gives_open_rect() -> void:
	var vp := Vector2(800, 1280)
	var ins := {"left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0}
	var a := LayoutMetrics.attention_rect(vp, ins, 100.0, 60.0, [Rect2(150, 100, 600, 100)], 48.0)
	assert_bool(a["collapsed"]).is_true()
	assert_float((a["open_rect"] as Rect2).size.x).is_greater_equal(LayoutMetrics.ATTENTION_MIN_W)


func test_collapse_level_picks_first_fitting_level() -> void:
	assert_int(LayoutMetrics.collapse_level(500.0, [600.0, 520.0, 480.0, 400.0])).is_equal(2)
	assert_int(LayoutMetrics.collapse_level(700.0, [600.0, 520.0])).is_equal(0)
	assert_int(LayoutMetrics.collapse_level(100.0, [600.0, 520.0, 480.0])).is_equal(2)


func test_strip_height_touch_follows_touch_px() -> void:
	assert_float(LayoutMetrics.strip_height(48.0, false)).is_equal(56.0)
	assert_float(LayoutMetrics.strip_height(48.0, true)).is_equal(56.0)
	assert_float(LayoutMetrics.strip_height(72.0, true)).is_equal(80.0)
	assert_float(LayoutMetrics.strip_height(72.0, false)).is_equal(56.0)


func test_compact_top_bar_keeps_menu_clock_pop_tier_800x1280() -> void:
	var built := _build(Vector2(800, 1280))
	var hud: Hud = built[0]
	await _settle()
	assert_bool(hud._menu_button.is_visible_in_tree()).is_true()
	assert_bool(hud._clock_label.is_visible_in_tree()).is_true()
	assert_bool(hud._clock_label.text.begins_with("Day")).is_true()
	assert_bool(hud._pop_plate.is_visible_in_tree()).is_true()
	assert_bool(hud._tier_plate.is_visible_in_tree()).is_true()
	assert_float(hud._top_bar.get_global_rect().end.x).is_less_equal(hud.get_viewport().get_visible_rect().size.x + 0.5)


func test_touch_tabs_use_touch_px_height() -> void:
	var built := _build(Vector2(800, 1280), 1.0)
	var hud: Hud = built[0]
	await _settle()
	for id: String in hud._tab_buttons:
		assert_float((hud._tab_buttons[id] as BuildTab).custom_minimum_size.y).is_greater_equal(hud._touch_px - 0.01)
	assert_float(hud._bottom_bar.custom_minimum_size.y).is_equal_approx(LayoutMetrics.strip_height(hud._touch_px, true), 0.01)


func test_centre_cluster_on_midline_touch_sizes() -> void:
	for sz: Vector2 in [Vector2(1024, 600), Vector2(1180, 820), Vector2(800, 1280)]:
		var built := _build(sz)
		var hud: Hud = built[0]
		await _settle()
		var vw := hud.get_viewport().get_visible_rect().size.x
		await _settle()
		await get_tree().create_timer(0.2).timeout
		var r := hud._speed_box.get_global_rect()  # the rendered speed-button cluster, not the whole zone
		var frac := (r.position.x + r.size.x * 0.5) / vw
		assert_float(frac).override_failure_message("%s: speed cluster centre at %.3f of width" % [sz, frac]).is_between(0.47, 0.53)
		(built[1] as Window).queue_free()
		await get_tree().process_frame


func test_landscape_tablet_keeps_single_slim_row_without_overflow() -> void:
	for sz: Vector2 in [Vector2(1024, 600), Vector2(1180, 820)]:
		var built := _build(sz)
		var hud: Hud = built[0]
		await _settle()
		assert_bool(hud._compact).override_failure_message("%s: must not use the compact bar" % sz).is_false()
		assert_bool(hud._top_row2.visible).is_false()
		assert_bool(hud._menu_button.is_visible_in_tree()).is_true()
		assert_bool(hud._clock_label.is_visible_in_tree()).is_true()
		var vw := hud.get_viewport().get_visible_rect().size.x
		assert_float(hud._top_row.get_combined_minimum_size().x).override_failure_message("%s: overflow" % sz).is_less_equal(vw)
		assert_float(hud._top_bar.get_global_rect().end.x).is_less_equal(vw + 0.5)
		(built[1] as Window).queue_free()
		await get_tree().process_frame


func test_empty_status_hidden_in_both_layouts() -> void:
	for touch in [true, false]:
		var built := _build(Vector2(1024, 600))
		var hud: Hud = built[0]
		hud.set_touch_mode(touch)
		await _settle()
		hud.set_status("Nothing here.")
		assert_bool(hud._status.visible).is_true()
		hud.set_status("")  # BuildController clears the miss after MISS_STATUS_S
		assert_bool(hud._status.visible).is_false()
		assert_str(hud._status.text).is_equal("")
		(built[1] as Window).queue_free()


func test_idle_status_hidden_in_touch_mode() -> void:
	var built := _build(Vector2(1024, 600))
	var hud: Hud = built[0]
	await _settle()
	hud.set_status("")
	assert_bool(hud._status.visible).is_false()
