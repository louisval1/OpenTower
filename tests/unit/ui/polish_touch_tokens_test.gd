extends GdUnitTestSuite
## Polish: 48 px touch targets, off-token colours moved to ThemeTokens, focus ring style.

const DIR := "user://test_polish_saves"


func test_footer_links_are_touch_sized_and_have_focus_ring() -> void:
	var saves := SaveSystem.new()
	saves.base_dir = DIR
	var m: MainMenu = load("res://src/ui/menu/main_menu.tscn").instantiate()
	m.save_system = saves
	m.settings_store = SettingsStore.new("user://test_polish_settings.cfg")
	add_child(m)
	var n := 0
	for c in m._footer.get_children():
		var b := c as Button
		assert_float(b.custom_minimum_size.y).is_greater_equal(LayoutMetrics.TOUCH_TARGET_PX)
		assert_object(b.get_theme_stylebox("focus")).is_instanceof(FocusRing)
		assert_object(b.get_theme_stylebox("hover")).is_not_null()
		assert_object(b.get_theme_stylebox("pressed")).is_not_null()
		n += 1
	assert_int(n).is_equal(2)
	m.queue_free()


func test_hud_buttons_use_double_ring_focus() -> void:
	var t := ThemeBuilder.build_hud()
	for v: StringName in [ThemeBuilder.HUD_BUTTON, ThemeBuilder.HUD_GOLD_BUTTON, ThemeBuilder.HUD_ICON_BUTTON]:
		assert_object(t.get_stylebox(&"focus", v)).is_instanceof(FocusRing)


func test_focus_ring_draws_outside_rect() -> void:
	var r := FocusRing.new()
	var out := r._get_draw_rect(Rect2(0, 0, 10, 10))
	assert_float(out.size.x).is_equal(10.0 + 2.0 * (FocusRing.INNER_W + FocusRing.OUTER_W))


func test_new_tokens_hold_contrast() -> void:
	assert_float(ThemeTokens.contrast(ThemeTokens.GRAPH_NEG, ThemeTokens.CREAM)).is_greater_equal(4.5)
	assert_float(ThemeTokens.contrast(ThemeTokens.MSG_BAD_ON_CHARCOAL, ThemeTokens.CHARCOAL)).is_greater_equal(4.5)
	assert_float(ThemeTokens.contrast(ThemeTokens.LEVEL_YELLOW, ThemeTokens.CHARCOAL_LO)).is_greater_equal(4.5)
	assert_float(ThemeTokens.contrast(ThemeTokens.LEVEL_ORANGE, ThemeTokens.CHARCOAL_LO)).is_greater_equal(4.5)
	assert_float(ThemeTokens.contrast(ThemeTokens.LINK_TEXT, ThemeTokens.CHARCOAL_LO)).is_greater_equal(4.5)
	assert_float(ThemeTokens.contrast(ThemeTokens.LIFT_CAR_FILL, Color("#1E2229"))).is_greater_equal(3.0)


func test_literals_replaced_by_tokens() -> void:
	assert_object(FinanceGraph.NEG).is_equal(ThemeTokens.GRAPH_NEG)
	assert_object(LiftEditor.MSG_BAD).is_equal(ThemeTokens.MSG_BAD_ON_CHARCOAL)
	assert_object(LiftView.CAR_FILL).is_equal(ThemeTokens.LIFT_CAR_FILL)
