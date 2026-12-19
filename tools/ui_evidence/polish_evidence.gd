extends Node
## Capture scene for the polish pass: report pagers, toast Dismiss, close X, menu footer, focus rings.
## Usage: godot --path . res://tools/ui_evidence/polish_evidence.tscn -- --focus

func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--attention"):
		await _attention(args)
		return
	if args.has("--states"):
		await _states(args)
		return
	if args.has("--menu-backdrop"):
		await _menu_backdrop(args)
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


const STATE_NAMES: Array[String] = ["normal", "hover", "pressed", "focus"]
const STATE_SCALE := 2


## Menu backdrop capture: `-- --menu-backdrop --size=1280x720 --out=/abs/20-menu-backdrop-1280x720.png`.
func _menu_backdrop(args: PackedStringArray) -> void:
	var size := _arg_size(args)
	var out := _arg_out(args, "user://menu_backdrop.png")
	get_window().size = size
	var mm: MainMenu = load("res://src/ui/menu/main_menu.tscn").instantiate()
	add_child(mm)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("[evidence] menu backdrop ", size, " -> ", out)
	get_tree().quit()


## Control state sweep: `-- --states --size=1280x720 --out=/abs/dir`. For each key control group it writes
## `20-hover-<group>-<WxH>.png`: rows normal / hover / pressed / focus (2x), real mouse events through the viewport.
func _states(args: PackedStringArray) -> void:
	var size := _arg_size(args)
	var out_dir := _arg_out(args, "user://states")
	DirAccess.make_dir_recursive_absolute(out_dir)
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
	sim.problem_feed.push("ev:fire", "event", ProblemFeed.URGENT, "Fire on floor 7", now, {"floor": 7, "x": 6.0}, {}, now + 20)
	ui.set_user_collapsed(false)
	for i in 8:
		await get_tree().process_frame
	var jump: Button = _find_button(ui, "Jump")
	var groups: Dictionary = {
		"speed": hud._speed_buttons.values(),
		"reports": [hud._report_button, hud._fin_button],
		"tabs": hud._tab_buttons.values(),
		"tools": hud._tool_buttons.values(),
		"jump": [jump] if jump != null else [],
		"tabs-locked": hud._tab_buttons.values().filter(func(t: BuildTab) -> bool: return t.lock_reason != ""),
	}
	var tag := "%dx%d" % [size.x, size.y]
	for gname: String in groups:
		var ctrls: Array = (groups[gname] as Array).filter(func(c: Control) -> bool: return c != null and c.is_visible_in_tree())
		if ctrls.is_empty():
			print("[evidence] group ", gname, " has no controls")
			continue
		# Subject: the second control when there is one (a neighbour stays in the normal state for contrast).
		var subject: Control = ctrls[mini(1, ctrls.size() - 1)]
		if gname == "tabs-locked":
			subject = ctrls[0]
		var rows: Array[Image] = []
		for st: String in STATE_NAMES:
			await _apply_state(subject, st)
			rows.append(await _crop_group(ctrls, subject))
			print("[evidence] ", gname, " ", st, " focus_mode=", subject.focus_mode)
			await _apply_state(subject, "normal")
		var w := 0
		var h := 0
		for r in rows:
			w = maxi(w, r.get_width())
			h += r.get_height() + 4
		var sheet := Image.create(w, h, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(1, 0, 1))
		var y := 0
		for r in rows:
			sheet.blit_rect(r, Rect2i(Vector2i.ZERO, r.get_size()), Vector2i(0, y))
			y += r.get_height() + 4
		var path := "%s/20-hover-%s-%s.png" % [out_dir, gname, tag]
		sheet.save_png(path)
		print("[evidence] ", gname, " -> ", path)
	get_tree().quit()


func _arg_size(args: PackedStringArray) -> Vector2i:
	for a: String in args:
		if a.begins_with("--size="):
			var p: PackedStringArray = a.substr(7).split("x")
			return Vector2i(int(p[0]), int(p[1]))
	return Vector2i(1280, 720)


func _arg_out(args: PackedStringArray, fallback: String) -> String:
	for a: String in args:
		if a.begins_with("--out="):
			return a.substr(6)
	return fallback


func _find_button(root: Node, text: String) -> Button:
	if root is Button and (root as Button).text == text and (root as Button).is_visible_in_tree():
		return root
	for c in root.get_children():
		var b := _find_button(c, text)
		if b != null:
			return b
	return null


func _motion(pos: Vector2, mask: int = 0) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = mask
	get_window().push_input(ev)


func _click(pos: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	get_window().push_input(ev)


## Puts `c` in a state with real viewport input. Leaving "pressed" releases outside the button (no action fires).
func _apply_state(c: Control, st: String) -> void:
	var away := Vector2(get_window().size) - Vector2(3, 3)
	var centre := c.get_global_rect().get_center() * (float(get_window().size.x) / get_viewport().get_visible_rect().size.x)
	if get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_release_focus()
	match st:
		"normal":
			_motion(away)
			_click(away, false)
		"hover":
			_motion(centre)
		"pressed":
			_motion(centre)
			_click(centre, true)
		"focus":
			_motion(away)
			if c.focus_mode != Control.FOCUS_NONE:
				c.grab_focus()
	for i in 4:
		await get_tree().process_frame


func _crop_group(ctrls: Array, subject: Control) -> Image:
	await RenderingServer.frame_post_draw
	var r: Rect2 = (ctrls[0] as Control).get_global_rect()
	for c: Control in ctrls:
		r = r.merge(c.get_global_rect())
	if r.size.x > 520.0:  # long rows (tabs): window around the subject
		var sr := subject.get_global_rect()
		r = Rect2(sr.position.x - 130.0, r.position.y, 380.0, r.size.y)
	var full := get_viewport().get_texture().get_image()
	# Canvas-item stretch: the viewport rect (layout space) can be larger than the window image.
	var k: float = float(full.get_width()) / get_viewport().get_visible_rect().size.x
	r = r.grow(10.0).intersection(get_viewport().get_visible_rect())
	var img := full.get_region(Rect2i(Rect2(r.position * k, r.size * k)))
	img.resize(img.get_width() * STATE_SCALE, img.get_height() * STATE_SCALE, Image.INTERPOLATE_NEAREST)
	return img
