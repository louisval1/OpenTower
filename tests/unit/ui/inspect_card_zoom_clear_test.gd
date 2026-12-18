extends GdUnitTestSuite
## The top-right inspect pop-up never overlaps the touch cluster's Zoom +/- buttons (QA S4, playtest 5).
## Real Hud, real global rects, windows sized like the QA viewports. Story type: UI.

const SIZES: Array[Vector2i] = [Vector2i(1024, 600), Vector2i(1180, 820), Vector2i(1280, 720)]


func _build(size: Vector2i, touch: bool) -> Array:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var win := Window.new()
	win.size = size
	add_child(win)
	var hud := Hud.new()
	win.add_child(hud)
	hud.setup(model, catalog)
	var sim: Simulation = auto_free(Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))
	hud.bind_simulation(sim)
	hud.attach_rent_panel()
	hud.set_touch_mode(touch)
	return [hud, win, model]


func test_card_pure_rect_clears_blocked_and_stays_top_right() -> void:
	var vp := Vector2(1024, 600)
	var zoom: Array[Rect2] = [Rect2(900, 400, 48, 48), Rect2(900, 456, 48, 48)]
	var r := InspectCard.card_rect(vp, {"left": 0, "right": 0, "top": 0, "bottom": 0}, 56.0, 64.0, 900.0, 0.0, zoom)
	for z in zoom:
		assert_bool(r.intersects(z)).is_false()
	assert_float(r.end.x).is_equal(vp.x)
	assert_float(r.position.y).is_equal(56.0 + InspectCard.GAP)
	# A blocked rect left of the card does not shrink it.
	var far: Array[Rect2] = [Rect2(10, 400, 48, 48)]
	var r2 := InspectCard.card_rect(vp, {"left": 0, "right": 0, "top": 0, "bottom": 0}, 56.0, 64.0, 900.0, 0.0, far)
	assert_float(r2.size.y).is_greater(r.size.y)


func test_real_hud_card_clears_zoom_buttons() -> void:
	for size in SIZES:
		for touch in [true, false]:
			var built := _build(size, touch)
			var hud: Hud = built[0]
			var model: TowerModel = built[2]
			assert_int(model.place("snack_bar", Vector2i(model.catalog.start_lobby_x, 0))).is_equal(TowerModel.Result.OK)
			var p: TowerModel.Placement = model.placement_at(Vector2i(model.catalog.start_lobby_x, 0))
			await get_tree().process_frame
			await get_tree().process_frame
			assert_object(p).is_not_null()
			hud.show_inspect_card(p)
			await get_tree().process_frame
			await get_tree().process_frame
			var card := hud.get_inspect_card()
			assert_bool(card.visible).is_true()
			var cr := card.get_global_rect()
			var tag := "%s touch=%s" % [size, touch]
			if touch:
				var zr: Array[Rect2] = hud._cluster.zoom_rects()
				assert_int(zr.size()).is_equal(2)
				for z in zr:
					assert_bool(z.size.x >= 48.0 and z.size.y >= 48.0).override_failure_message(tag + " zoom target < 48").is_true()
					assert_bool(cr.intersects(z)).override_failure_message("%s card %s overlaps zoom %s" % [tag, cr, z]).is_false()
			assert_float(cr.end.x).is_less_equal(float(size.x))
			assert_float(cr.position.y).is_greater_equal(hud._top_bar.size.y)
			(built[1] as Window).queue_free()
