extends Node
## Capture scene for the polish pass: report pagers, toast Dismiss, close X, menu footer, focus rings.
## Usage: godot --path . res://tools/ui_evidence/polish_evidence.tscn -- --focus

func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--attention"):
		await _attention(args)
		return
	get_window().size = Vector2i(1024, 600)
	var layer := CanvasLayer.new()
	add_child(layer)
	var mm: MainMenu = load("res://src/ui/menu/main_menu.tscn").instantiate()
	layer.add_child(mm)
	var theme := ThemeBuilder.build_hud()
	var paper := PanelContainer.new()
	paper.theme = theme
	paper.theme_type_variation = ThemeBuilder.HUD_PAPER
	paper.position = Vector2(560, 40)
	layer.add_child(paper)
	var col := VBoxContainer.new()
	paper.add_child(col)
	var nav := HBoxContainer.new()
	col.add_child(nav)
	var btns: Array[Button] = []
	for t: String in ["<", ">"]:
		var b := Button.new()
		b.theme_type_variation = ThemeBuilder.HUD_BUTTON
		b.text = t
		b.custom_minimum_size = Vector2(LayoutMetrics.TOUCH_TARGET_PX, LayoutMetrics.TOUCH_TARGET_PX)
		nav.add_child(b)
		btns.append(b)
	var d := Button.new()
	d.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	d.text = "Dismiss"
	d.custom_minimum_size.y = LayoutMetrics.TOUCH_TARGET_PX
	col.add_child(d)
	var x := Button.new()
	x.theme_type_variation = ThemeBuilder.HUD_ICON_BUTTON
	x.text = "X"
	x.custom_minimum_size = Vector2(48, 48)
	nav.add_child(x)
	await get_tree().process_frame
	if args.has("--focus"):
		btns[1].grab_focus()
		mm._footer.get_child(0).grab_focus()
		d.grab_focus()
		# only one control holds focus; show the others via extra ring-styled panels
		var ring := FocusRing.new()
		for c: Control in [btns[0], x]:
			c.add_theme_stylebox_override("normal", ring)


## Attention log capture: `-- --attention --size=1280x720 --out=/abs/18-attention-log-1280x720.png`.
## Pushes an urgent fire, a warning shortage and an info row, unfolds the dock and saves the window.
func _attention(args: PackedStringArray) -> void:
	var size := Vector2i(1280, 720)
	var out := "user://attention.png"
	for a: String in args:
		if a.begins_with("--size="):
			var p: PackedStringArray = a.substr(7).split("x")
			size = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("--out="):
			out = a.substr(6)
	get_window().size = size
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var hud := Hud.new()
	add_child(hud)
	hud.setup(model, catalog)
	var sim := Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file())
	hud.bind_simulation(sim)
	var ui: EventsUi = hud.attach_events_ui()
	var now: int = int(sim.clock.time_minutes())
	sim.problem_feed.push("ev:info", "note", ProblemFeed.INFO, "Lift 2 is idle", now, {"floor": 3, "x": 4.0})
	sim.problem_feed.push("ev:short", "shortage", ProblemFeed.WARNING, "Offices short of lunch", now, {"floor": 5, "x": 8.0}, {}, now + 95, "short")
	sim.problem_feed.push("ev:fire", "event", ProblemFeed.URGENT, "Fire on floor 7", now, {"floor": 7, "x": 6.0}, {}, now + 20)
	ui.set_user_collapsed(false)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("[evidence] attention ", size, " -> ", out)
	get_tree().quit()
