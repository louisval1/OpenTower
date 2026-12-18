extends GdUnitTestSuite
## Attention dock through the real Hud: folded by default, opens and refolds, and at 800x1280 (portrait tablet)
## opens showing its items. Story type: UI (BLOCKING). Regression R4.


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
	var ui: EventsUi = hud.attach_events_ui()
	hud.set_touch_mode(true)
	return [hud, sv, ui, sim]


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func test_default_is_folded() -> void:
	var built := _build(Vector2i(1180, 820))
	var ui: EventsUi = built[2]
	await _settle()
	assert_bool(ui.is_user_collapsed()).is_true()
	assert_bool(ui._icon.visible).is_true()
	assert_bool(ui._dock.visible).is_false()
	(built[1] as Window).queue_free()


func test_icon_opens_and_chevron_refolds() -> void:
	var built := _build(Vector2i(1180, 820))
	var ui: EventsUi = built[2]
	await _settle()
	ui._icon.pressed.emit()
	assert_bool(ui._dock.visible).is_true()
	assert_bool(ui._icon.visible).is_false()
	ui._fold_btn.pressed.emit()
	assert_bool(ui._dock.visible).is_false()
	assert_bool(ui._icon.visible).is_true()
	(built[1] as Window).queue_free()


func test_portrait_tablet_opens_with_items() -> void:
	var built := _build(Vector2i(800, 1280))
	var ui: EventsUi = built[2]
	var sim: Simulation = built[3]
	sim.model.credit(1000000)
	sim.events.force(sim, "power_cut")
	SimFixtures.run(sim, 30)
	await _settle()
	ui._icon.pressed.emit()
	await _settle()
	assert_bool(ui.is_user_collapsed()).override_failure_message("dock did not open at 800x1280").is_false()
	assert_bool(ui._dock.visible).is_true()
	var vp: Vector2 = (built[0] as Hud).get_viewport().get_visible_rect().size
	var r := ui._dock.get_global_rect()
	assert_bool(Rect2(Vector2.ZERO, vp).encloses(r)).override_failure_message("dock %s outside %s" % [r, vp]).is_true()
	assert_int(ui._rows.get_child_count()).override_failure_message("no items in dock").is_greater(0)
	(built[1] as Window).queue_free()
