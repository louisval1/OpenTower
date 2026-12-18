extends GdUnitTestSuite
## Real Hud top bar on tablet windows (touch layout, project stretch canvas_items + expand, 1280x720 base):
## menu, date, speed, funds, population and tier stay visible inside the viewport and the centre cluster sits
## within 3% of the screen midline. Story type: UI (BLOCKING). Regression R4; spec topbar-buildbar-redesign.md.

const WINDOWS: Array[Vector2i] = [Vector2i(1024, 600), Vector2i(1180, 820), Vector2i(800, 1280)]
const MID_TOLERANCE: float = 0.03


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
	var sim: Simulation = auto_free(Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))
	hud.bind_simulation(sim)
	hud.attach_events_ui()
	hud.set_touch_mode(true)
	return [hud, sv]


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func _shown_in(c: Control, vp: Vector2) -> bool:
	if c == null or not c.is_visible_in_tree():
		return false
	var r := c.get_global_rect()
	return r.size.x > 0.0 and r.size.y > 0.0 and r.position.x >= -0.5 and r.end.x <= vp.x + 0.5 \
			and r.position.y >= -0.5 and r.end.y <= vp.y + 0.5


func test_tablet_top_bar_retains_all_stats() -> void:
	for win in WINDOWS:
		var built := _build(win)
		var hud: Hud = built[0]
		await _settle()
		var vp: Vector2 = hud.get_viewport().get_visible_rect().size
		var speed: Control = hud._speed_cycle if hud._speeds_folded else hud._speed_box
		var parts := {"menu": hud._menu_button, "date": hud._clock_label, "speed": speed,
				"funds": hud._funds_plate, "population": hud._pop_plate, "tier": hud._tier_plate}
		for key: String in parts:
			assert_bool(_shown_in(parts[key] as Control, vp)) \
					.override_failure_message("%s: %s not visible inside %s" % [win, key, vp]).is_true()
		(built[1] as Window).queue_free()


func test_tablet_centre_cluster_within_3_percent_of_midline() -> void:
	for win in WINDOWS:
		var built := _build(win)
		var hud: Hud = built[0]
		await _settle()
		var vp: Vector2 = hud.get_viewport().get_visible_rect().size
		var speed: Control = hud._speed_cycle if hud._speeds_folded else hud._speed_box
		var r := speed.get_global_rect()
		var mid := r.position.x + r.size.x * 0.5
		assert_float(absf(mid - vp.x * 0.5)) \
				.override_failure_message("%s: speed cluster mid %s vs %s (vp %s)" % [win, mid, vp.x * 0.5, vp]) \
				.is_less_equal(vp.x * MID_TOLERANCE)
		(built[1] as Window).queue_free()
