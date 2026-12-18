extends Node
## Capture scene for the polish pass: report pagers, toast Dismiss, close X, menu footer, focus rings.
## Usage: godot --path . res://tools/ui_evidence/polish_evidence.tscn -- --focus

func _ready() -> void:
	get_window().size = Vector2i(1024, 600)
	var layer := CanvasLayer.new()
	add_child(layer)
	var args: PackedStringArray = OS.get_cmdline_user_args()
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
