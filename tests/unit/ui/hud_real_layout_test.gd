extends GdUnitTestSuite
## Real Hud in touch mode at the web viewports: real global rects, no clipped top bar, no overlapping docks.
## Virtual size follows the web stretch (LayoutMetrics.web_auto_factor). Story type: UI.

const GAP := 8.0
## [css size, dpr]
const CASES: Array = [
	[Vector2(1024, 768), 2.0], [Vector2(768, 1024), 2.0], [Vector2(1180, 820), 2.0],
	[Vector2(1194, 834), 2.0], [Vector2(820, 1180), 2.0], [Vector2(412, 839), 2.625],
]


static func virtual_size(css: Vector2, dpr: float) -> Vector2:
	var win := css * dpr
	var factor := LayoutMetrics.web_auto_factor(win, dpr)
	var base := Vector2(1280, 720)
	var s := minf(win.x / base.x, win.y / base.y) * factor
	return (win / s).round()


func _build(css: Vector2, dpr: float) -> Array:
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


func _rects(hud: Hud) -> Dictionary:
	var out := {}
	var named := {"rail": hud._rail, "ruler": hud._ruler, "minimap": hud._minimap, "cluster": hud._cluster,
			"bottom": hud._bottom_bar, "toast": hud._toast_stack, "top": hud._top_bar}
	for k: String in named:
		var c: Control = named[k]
		if c != null and c.is_visible_in_tree():
			out[k] = c.get_global_rect()
	var ev: EventsUi = hud._events_ui
	var att: Control = ev._icon if ev._icon.visible else ev._dock
	out["attention"] = att.get_global_rect()
	return out


func test_real_layout_no_clipping_or_overlap() -> void:
	for cs: Array in CASES:
		var vp := virtual_size(cs[0], cs[1])
		var built := _build(cs[0], cs[1])
		var hud: Hud = built[0]
		await get_tree().process_frame
		await get_tree().process_frame
		vp = hud.get_viewport().get_visible_rect().size
		var screen := Rect2(Vector2.ZERO, vp)
		var tag := "%s virtual %s" % [cs[0], vp]
		# Top bar: every visible control inside the viewport.
		for n in hud._top_bar.find_children("*", "Control", true, false):
			var c := n as Control
			if c.is_visible_in_tree() and c.get_global_rect().size.x > 0.0:
				assert_bool(screen.grow(0.5).encloses(c.get_global_rect())).override_failure_message(
						"%s: top bar control %s clipped %s" % [tag, c.name, c.get_global_rect()]).is_true()
		var r := _rects(hud)
		var keys := ["rail", "attention", "ruler", "minimap", "cluster", "bottom"]
		for k: String in keys:
			if r.has(k):
				assert_bool(screen.grow(0.5).encloses(r[k])).override_failure_message("%s: %s outside viewport %s" % [tag, k, r[k]]).is_true()
		for i in keys.size():
			for j in range(i + 1, keys.size()):
				if r.has(keys[i]) and r.has(keys[j]):
					var a: Rect2 = r[keys[i]]
					var b: Rect2 = r[keys[j]]
					assert_bool(a.grow(GAP - 0.5).intersects(b)).override_failure_message(
							"%s: %s %s too close to %s %s" % [tag, keys[i], a, keys[j], b]).is_false()
		# Toast anchor sits left of the ruler and below the top bar.
		var t: Rect2 = r["toast"]
		assert_float(t.end.x).override_failure_message("%s: toast %s vs ruler %s" % [tag, t, r["ruler"]]).is_less_equal((r["ruler"] as Rect2).position.x - GAP + 0.5)
		(built[1] as Window).queue_free()
