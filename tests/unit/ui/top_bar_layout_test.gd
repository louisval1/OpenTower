extends GdUnitTestSuite
## Real Hud top bar at the project stretch (canvas_items, expand, 1280x720 base): slim height, three zones
## spread across the width, centre cluster on the screen midline, no overlap with the rail, ruler or attention
## dock. Story type: UI (design/ui/topbar-buildbar-redesign.md part 1).

## Window sizes (px). The expand stretch makes the virtual width 1280 for all of them.
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(800, 600)]


func _build(win: Vector2i, touch: bool = false) -> Array:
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
	var sim: Simulation = auto_free(Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))
	hud.bind_simulation(sim)
	hud.attach_events_ui()
	if touch:
		hud.set_touch_mode(true)
	return [hud, sv]


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func test_bar_height_and_stat_plates_are_slim() -> void:
	for win in WINDOWS:
		var built := _build(win)
		var hud: Hud = built[0]
		await _settle()
		var h: float = hud._top_bar.size.y
		assert_float(h).override_failure_message("%s: bar height %s" % [win, h]).is_less_equal(48.5)
		assert_float(h).is_greater_equal(LayoutMetrics.TOP_BAR_MIN - 0.5)
		for plate: Control in [hud._funds_plate, hud._pop_plate, hud._tier_plate]:
			assert_float(plate.size.y).is_less_equal(LayoutMetrics.TOP_CONTROL_H + 0.5)
		(built[1] as Window).queue_free()


func test_touch_bar_is_56() -> void:
	var built := _build(Vector2i(1280, 720), true)
	var hud: Hud = built[0]
	await _settle()
	assert_float(hud._top_bar.size.y).is_greater_equal(LayoutMetrics.TOP_BAR_TOUCH - 0.5)
	(built[1] as Window).queue_free()


func test_centre_cluster_on_midline_and_zones_spread() -> void:
	for win in WINDOWS:
		var built := _build(win)
		var hud: Hud = built[0]
		await _settle()
		var vp: Vector2 = hud.get_viewport().get_visible_rect().size
		var centre: Rect2 = hud._zone_centre.get_global_rect()
		var mid := centre.position.x + centre.size.x * 0.5
		assert_float(mid).override_failure_message("%s: centre midpoint %s vs %s" % [win, mid, vp.x * 0.5]).is_equal_approx(vp.x * 0.5, 4.0)
		var left: Rect2 = hud._zone_left.get_global_rect()
		var right: Rect2 = hud._zone_right.get_global_rect()
		assert_bool(left.end.x <= centre.position.x + 0.5).is_true()
		assert_bool(centre.end.x <= right.position.x + 0.5).is_true()
		# Spread: the menu button hugs the left edge, the finance button the right edge.
		assert_float(hud._menu_button.get_global_rect().position.x).is_less(vp.x * 0.05)
		assert_float(hud._fin_button.get_global_rect().end.x).is_greater(vp.x * 0.95)
		(built[1] as Window).queue_free()


func test_no_clipping_and_docks_clear_of_bar() -> void:
	for win in WINDOWS:
		var built := _build(win)
		var hud: Hud = built[0]
		await _settle()
		var vp: Vector2 = hud.get_viewport().get_visible_rect().size
		var screen := Rect2(Vector2.ZERO, vp)
		for n in hud._top_bar.find_children("*", "Control", true, false):
			var c := n as Control
			if c.is_visible_in_tree() and c.get_global_rect().size.x > 0.0:
				assert_bool(screen.grow(0.5).encloses(c.get_global_rect())).override_failure_message(
						"%s: %s clipped %s" % [win, c.name, c.get_global_rect()]).is_true()
		var bar: Rect2 = hud._top_bar.get_global_rect()
		var docks: Dictionary = {"rail": hud._rail, "ruler": hud._ruler, "minimap": hud._minimap, "toast": hud._toast_stack}
		var ev: EventsUi = hud._events_ui
		docks["attention"] = ev._icon if ev._icon.visible else ev._dock
		for k: String in docks:
			var c: Control = docks[k]
			if c != null and c.is_visible_in_tree():
				assert_bool(c.get_global_rect().intersects(bar)).override_failure_message(
						"%s: %s %s overlaps top bar %s" % [win, k, c.get_global_rect(), bar]).is_false()
		(built[1] as Window).queue_free()


func test_layout_constants_follow_new_bar_height() -> void:
	assert_float(LayoutMetrics.TOP_BAR_MIN).is_equal(48.0)
	assert_float(LayoutMetrics.top_bar_height(true)).is_equal(56.0)
	assert_float(LayoutMetrics.top_bar_height(false)).is_equal(48.0)
	assert_float(LayoutMetrics.rail_top(0.0)).is_equal(LayoutMetrics.RAIL_MIN_TOP)
	assert_float(LayoutMetrics.RAIL_MIN_TOP).is_greater_equal(LayoutMetrics.TOP_BAR_MIN + LayoutMetrics.GAP)
	assert_float(LayoutMetrics.RULER_MIN_TOP).is_greater_equal(LayoutMetrics.TOP_BAR_MIN + LayoutMetrics.GAP)


func test_menu_button_emits_and_target_ids_stay() -> void:
	var built := _build(Vector2i(1280, 720))
	var hud: Hud = built[0]
	await _settle()
	var seen: Array = []
	hud.menu_requested.connect(func() -> void: seen.append(true))
	(hud.get_ui_target(&"hud.top.menu") as Button).pressed.emit()
	assert_int(seen.size()).is_equal(1)
	for id: StringName in [&"hud.top.help", &"hud.top.date", &"hud.top.speed", &"hud.top.funds", &"hud.top.population",
			&"hud.top.prestige", &"hud.top.report", &"hud.top.finance"]:
		assert_object(hud.get_ui_target(id)).override_failure_message(String(id)).is_not_null()
	(built[1] as Window).queue_free()
