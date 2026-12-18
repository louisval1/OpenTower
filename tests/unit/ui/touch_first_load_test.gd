extends GdUnitTestSuite
## Touch layout applies at first load, before any touch event (playtest 2 B-new-1). Mirrors main.gd:
## camera_rig seeds InputModeService.set_initial_touch(platform_prefers_touch()), then the Hud gets
## set_touch_mode(is_touch()). Story type: UI (BLOCKING).


func _first_load(touch_capable: bool) -> Array:
	var svc := InputModeService.new()
	svc.set_initial_touch(touch_capable)
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var sv := Window.new()
	sv.size = Vector2i(1180, 820)
	sv.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	sv.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	sv.content_scale_size = Vector2i(1280, 720)
	add_child(sv)
	var hud := Hud.new()
	sv.add_child(hud)
	hud.setup(model, catalog)
	hud.set_touch_mode(svc.is_touch())
	return [hud, sv, svc]


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func test_touch_capable_device_uses_touch_metrics_with_no_event() -> void:
	var built := _first_load(true)
	var hud: Hud = built[0]
	await _settle()
	assert_bool((built[2] as InputModeService).is_touch()).is_true()
	assert_bool(hud._cluster.visible).is_true()
	assert_float(hud._top_bar.size.y).is_greater_equal(LayoutMetrics.TOP_BAR_TOUCH - 0.5)
	for id: String in hud._tab_buttons:
		assert_float((hud._tab_buttons[id] as BuildTab).min_height).is_greater_equal(LayoutMetrics.TOUCH_TARGET_PX - 0.5)
	assert_float(hud._bottom_bar.size.y).is_greater_equal(LayoutMetrics.strip_height(hud._touch_px, true) - 0.5)
	(built[1] as Window).queue_free()


func test_non_touch_device_keeps_desktop_layout() -> void:
	var built := _first_load(false)
	var hud: Hud = built[0]
	await _settle()
	assert_bool(hud._cluster.visible).is_false()
	assert_float(hud._top_bar.size.y).is_less_equal(LayoutMetrics.TOP_BAR_MIN + 0.5)
	(built[1] as Window).queue_free()


func test_first_touch_event_does_not_relayout_after_initial_touch() -> void:
	var built := _first_load(true)
	var svc: InputModeService = built[2]
	var seen: Array[int] = []
	svc.input_mode_changed.connect(func(m: int) -> void: seen.append(m))
	svc.notify_event(InputEventScreenTouch.new())
	assert_array(seen).is_empty()
	(built[1] as Window).queue_free()
