extends GdUnitTestSuite
## Build tabs reach 48 screen px at touch sizes (virtual min size * stretch scale). Story type: UI (BLOCKING).
## Regression R4; spec touch-controls-spec.md (48 px targets).

const WINDOWS: Array[Vector2i] = [Vector2i(1024, 600), Vector2i(1180, 820), Vector2i(800, 1280), Vector2i(390, 844)]


func _build(win: Vector2i) -> Array:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var sv := Window.new()
	sv.size = win
	sv.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	sv.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	sv.content_scale_size = Vector2i(1280, 720)
	add_child(sv)
	var hud := Hud.new()
	sv.add_child(hud)
	hud.setup(model, catalog)
	hud.set_touch_mode(true)
	return [hud, sv]


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func test_build_tabs_are_at_least_48_screen_px_tall() -> void:
	for win in WINDOWS:
		var built := _build(win)
		var hud: Hud = built[0]
		await _settle()
		var vp: Vector2 = hud.get_viewport().get_visible_rect().size
		var scale := LayoutMetrics.stretch_scale(Vector2(win), vp)
		assert_int(hud._tab_buttons.size()).is_greater(0)
		for id: String in hud._tab_buttons:
			var tab := hud._tab_buttons[id] as BuildTab
			var h := maxf(tab.size.y, tab.custom_minimum_size.y) * scale
			assert_float(h).override_failure_message("%s: tab %s is %s screen px" % [win, id, h]).is_greater_equal(47.5)
		(built[1] as Window).queue_free()
