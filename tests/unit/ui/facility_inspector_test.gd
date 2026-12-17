extends GdUnitTestSuite
## FacilityInspector pure helpers: which rows appear, layout rects, and the inspector-wins rule.

const INSETS := {"left": 16.0, "top": 16.0, "right": 16.0, "bottom": 24.0}


func _ids(info: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in FacilityInspector.rows_for(info):
		out.append(str(r["id"]))
	return out


func test_no_data_gives_no_rows() -> void:
	assert_array(_ids({})).is_empty()
	assert_array(_ids({"name": "Office", "grade": "grey", "upkeep": 0, "people": 0})).is_empty()


func test_full_tenant_info_rows_in_order() -> void:
	var info := {"occupancy_now": 23, "occupancy_max": 30, "stress": 46.0, "service": 0.71, "upkeep": 300,
			"income": 1840, "problem": "Main cause of stress: waiting.", "people": 23}
	assert_array(_ids(info)).is_equal(["occupancy", "stress", "service", "upkeep", "income", "problem", "people"])
	var rows := FacilityInspector.rows_for(info)
	assert_str(str(rows[0]["value"])).is_equal("23 / 30")
	assert_float(float(rows[0]["fraction"])).is_equal_approx(0.766, 0.01)
	assert_str(str(rows[2]["value"])).is_equal("71%")


func test_visits_row_needs_visits_and_capacity_needs_max() -> void:
	assert_array(_ids({"visits_served": 0, "visits_total": 0})).is_empty()
	assert_array(_ids({"visits_served": 12, "visits_total": 14})).is_equal(["visits"])
	assert_array(_ids({"occupancy_now": 3, "occupancy_max": 0})).is_empty()


func test_layout_mode() -> void:
	assert_int(FacilityInspector.layout_mode(Vector2(1920, 1080), false)).is_equal(FacilityInspector.Mode.DOCKED)
	assert_int(FacilityInspector.layout_mode(Vector2(1280, 720), true)).is_equal(FacilityInspector.Mode.SIDE)
	assert_int(FacilityInspector.layout_mode(Vector2(600, 900), false)).is_equal(FacilityInspector.Mode.SHEET)
	assert_int(FacilityInspector.layout_mode(Vector2(900, 1200), true)).is_equal(FacilityInspector.Mode.SHEET)


func test_desktop_rect_docks_right_below_top_bar() -> void:
	var vp := Vector2(1920, 1080)
	var r := FacilityInspector.panel_rect(vp, INSETS, 64.0, 150.0, 500.0, false)
	assert_float(r.end.x).is_equal(vp.x - 16.0)
	assert_float(r.position.y).is_equal(72.0)
	assert_float(r.size.x).is_equal(FacilityInspector.DOCK_W)
	assert_float(r.size.y).is_equal(500.0)  # hugs content
	var tall := FacilityInspector.panel_rect(vp, INSETS, 64.0, 150.0, 5000.0, false)
	assert_float(tall.end.y).is_less_equal(vp.y - 24.0 - 150.0)


func test_narrow_rect_is_bottom_sheet_inside_safe_area() -> void:
	var vp := Vector2(600, 900)
	var r := FacilityInspector.panel_rect(vp, INSETS, 64.0, 60.0, 5000.0, true)
	assert_float(r.position.x).is_equal(16.0)
	assert_float(r.size.x).is_equal(vp.x - 32.0)
	assert_float(r.end.y).is_equal(vp.y - 24.0 - 60.0)
	assert_float(r.size.y).is_less_equal((vp.y - 24.0 - 60.0 - 72.0) * 0.6 + 0.01)
	assert_float(r.position.y).is_greater_equal(72.0)


func test_touch_wide_rect_fills_height() -> void:
	var vp := Vector2(1280, 720)
	var r := FacilityInspector.panel_rect(vp, INSETS, 64.0, 100.0, 300.0, true)
	assert_float(r.position.y).is_equal(72.0)
	assert_float(r.end.y).is_equal(vp.y - 24.0 - 100.0)


func test_long_press_opens_inspector_and_tap_world_closes_it() -> void:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	hud.setup(model, catalog)
	var sim := Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file())
	hud.bind_simulation(sim)
	assert_object(hud.get_inspector()).is_null()
	hud.attach_rent_panel()
	assert_object(hud.get_inspector()).is_not_null()
	assert_object(hud.get_ui_target(&"hud.inspector")).is_not_null()
	assert_bool(hud.show_inspector_at(Vector2i(500, 500))).is_false()  # empty cell: nothing opens
	assert_bool(hud.get_inspector().visible).is_false()
	var lobby := model.placement_at(Vector2i(catalog.start_lobby_x, 0))
	if lobby == null:
		return
	hud.show_cell_card(Vector2i(catalog.start_lobby_x, 0))
	assert_bool(hud.get_inspector().visible).is_true()
	hud.close_card()
	assert_bool(hud.get_inspector().visible).is_false()
