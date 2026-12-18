extends GdUnitTestSuite
## Camera hand-off for the floor ruler / minimap, and the compact phone layout (412x839, dpr 2.625).

const PHONE := Vector2(412, 839)


func test_jump_target_is_floor_centre_keeping_x() -> void:
	var t := CameraRig.jump_target(3, 123.0)
	assert_float(t.x).is_equal(123.0)
	assert_float(t.y).is_equal(-3.5 * float(TowerGrid.FLOOR_H))


func test_ease_step_moves_towards_and_snaps() -> void:
	var a := CameraRig.ease_step(Vector2.ZERO, Vector2(100, 0), 0.05)
	assert_float(a.x).is_between(1.0, 99.0)
	assert_vector(CameraRig.ease_step(Vector2(99.5, 0), Vector2(100, 0), 0.016)).is_equal(Vector2(100, 0))
	assert_vector(CameraRig.ease_step(Vector2.ZERO, Vector2(100, 0), 0.0)).is_equal(Vector2.ZERO)


func test_pan_to_world_instant_centres_camera() -> void:
	var cam: CameraRig = auto_free(CameraRig.new())
	add_child(cam)
	cam.pan_to_world(Vector2(500, -300), false)
	assert_vector(cam.position).is_equal(Vector2(500, -300))
	cam.jump_to_floor(2, false)
	assert_vector(cam.position).is_equal(CameraRig.jump_target(2, 500.0))


func test_smooth_pan_converges_and_manual_pan_cancels() -> void:
	var cam: CameraRig = auto_free(CameraRig.new())
	add_child(cam)
	cam.edge_scroll_enabled = false
	cam.center_on(Vector2(500, -300))
	cam.pan_to_world(Vector2(900, -300))
	for i in 120:
		cam._process(0.016)
	assert_vector(cam.position).is_equal(Vector2(900, -300))
	cam.pan_to_world(Vector2(100, -300))
	cam.pan_by_screen(Vector2(1, 0))
	var p := cam.position
	cam._process(0.1)
	assert_vector(cam.position).is_equal(p)


func test_phone_is_compact() -> void:
	assert_bool(LayoutMetrics.is_compact(PHONE, true)).is_true()
	assert_bool(LayoutMetrics.is_compact(Vector2(960, 1950), true)).is_true()  # Auto scale virtual size, portrait
	assert_bool(LayoutMetrics.is_compact(Vector2(1280, 720), true)).is_false()
	assert_bool(LayoutMetrics.is_compact(Vector2(1280, 720), false)).is_false()


func test_rail_sits_below_top_bar_on_phone() -> void:
	var top_h := 56.0
	var m := LayoutMetrics.compute(PHONE, LayoutMetrics.insets_from(Rect2i(), Vector2i(), false), {"top_h": top_h})
	var bar: Rect2 = m["top_bar"]
	var rail_y := LayoutMetrics.rail_top(bar.end.y)
	assert_float(rail_y).is_greater_equal(bar.end.y)
	assert_float(rail_y).is_greater_equal(LayoutMetrics.RAIL_MIN_TOP)
	assert_float(LayoutMetrics.rail_top(10.0)).is_equal(LayoutMetrics.RAIL_MIN_TOP)


func test_compact_funds_plate_narrower() -> void:
	assert_float(LayoutMetrics.funds_plate_w(true)).is_less(LayoutMetrics.funds_plate_w(false))
	assert_str(HudFormat.speed_glyph(0, 0)).is_equal("||")
	assert_str(HudFormat.speed_glyph(3, 2)).is_equal(">>")


func test_compact_top_bar_fits_phone_width() -> void:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	hud.setup(model, catalog)
	hud.bind_simulation(Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))
	hud.set_touch_mode(true)
	# The headless test window is tiny, so the real stretch scale inflates 48 px targets to ~960 virtual px.
	# Pin the 1:1 phone value (48 virtual px) so the measurement is deterministic.
	hud._touch_px = 48.0
	for c: Control in [hud._menu_button, hud._help_button, hud._lift_button, hud._report_button, hud._fin_button] + hud._speed_buttons.values():
		c.custom_minimum_size = Vector2(48.0, 48.0)
	hud._apply_compact_top_bar(true)
	hud._set_report_buttons_compact(true)
	hud._set_top_squeeze(3)  # real overflow: population and tier plate drop (menu and clock stay)
	hud._center_speed_cluster()  # drop the centring pad left by the single-row (landscape touch) fit
	assert_bool(hud._compact).is_true()
	assert_bool(hud._clock_label.visible).is_true()
	assert_bool(hud._pop_plate.visible).is_false()
	assert_bool(hud._tier_plate.visible).is_false()
	assert_float(hud._top_row.get_combined_minimum_size().x).is_less(800.0)  # menu + short clock + 4 speeds + funds; a 412 px phone overflows and the centre drifts


func test_landscape_touch_uses_single_row_not_phone_bar() -> void:
	assert_bool(LayoutMetrics.is_compact(Vector2(1024, 600), true)).is_false()
	assert_bool(LayoutMetrics.is_compact(Vector2(1180, 820), true)).is_false()
	assert_bool(LayoutMetrics.is_compact(Vector2(800, 1280), true)).is_true()
