extends GdUnitTestSuite
## Real Hud touch portrait top bar (project stretch canvas_items + expand, 1280x720 base): the right edge of every
## visible top-bar control stays inside the viewport at 800x1280 and 412x915 (QA playtest3 bug 2).
## Story type: UI (BLOCKING).

## QA screenshot value ($1,992,146,000) and a 1000x larger stress value.
const FUNDS_STRESS: int = 1992146000000
const WINDOWS: Array[Vector2i] = [Vector2i(800, 1280), Vector2i(412, 915)]


func _build(win: Vector2i) -> Array:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var sv := Window.new()
	sv.size = win
	sv.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	sv.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	sv.content_scale_size = Vector2i(1280, 720)
	sv.content_scale_factor = LayoutMetrics.web_auto_factor(Vector2(win), 1.0)  # web Auto UI scale: ~960 virtual px wide
	add_child(sv)
	var hud := Hud.new()
	sv.add_child(hud)
	hud.setup(model, catalog)
	var sim: Simulation = auto_free(Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))
	hud.bind_simulation(sim)
	hud.attach_events_ui()
	hud.set_touch_mode(true)
	return [hud, sv]


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func test_portrait_top_bar_controls_stay_inside_viewport() -> void:
	for win in WINDOWS:
		var built := _build(win)
		var hud: Hud = built[0]
		await _settle()
		# Late-game funds widen the plate after the first fit (QA screenshot: $1,992,146,000, population 9650).
		hud._model.funds = FUNDS_STRESS
		hud._refresh_numbers()
		hud._pop_label.text = "9650"
		await _settle()
		var vp: Vector2 = hud.get_viewport().get_visible_rect().size
		var parts := {"menu": hud._menu_button, "clock": hud._clock_label, "speed": hud._speed_cycle if hud._speeds_folded else hud._speed_box,
				"funds": hud._funds_plate, "population": hud._pop_plate, "tier": hud._tier_plate, "tier bar": hud._tier_bar,
				"help": hud._help_button, "lift": hud._lift_button, "report": hud._report_button, "finance": hud._fin_button,
				"bar": hud._top_bar}
		for key: String in parts:
			var c := parts[key] as Control
			if c == null or not c.is_visible_in_tree():
				continue
			var r := c.get_global_rect()
			assert_float(r.end.x).override_failure_message("%s: %s right edge %s beyond viewport %s" % [win, key, r.end.x, vp.x]).is_less_equal(vp.x + 0.5)
			assert_float(r.position.x).override_failure_message("%s: %s left edge %s" % [win, key, r.position.x]).is_greater_equal(-0.5)
		for key: String in ["menu", "clock", "speed", "funds"]:
			assert_bool((parts[key] as Control).is_visible_in_tree()).override_failure_message("%s: %s hidden" % [win, key]).is_true()
		(built[1] as Window).queue_free()
