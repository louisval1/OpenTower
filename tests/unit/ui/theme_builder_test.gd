extends GdUnitTestSuite
## ThemeBuilder button states and variations.

var _t: Theme


func before_test() -> void:
	_t = ThemeBuilder.build()


func test_button_has_all_states() -> void:
	for state in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		assert_bool(_t.has_stylebox(state, &"Button")).is_true()


func test_variations_have_all_states() -> void:
	for v in [ThemeBuilder.VARIATION_PRIMARY, ThemeBuilder.VARIATION_DANGER]:
		for state in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
			assert_bool(_t.has_stylebox(state, v)).is_true()
		assert_str(String(_t.get_type_variation_base(v))).is_equal("Button")


func test_focus_style_is_visible_outline() -> void:
	var f := _t.get_stylebox(&"focus", &"Button") as StyleBoxFlat
	assert_bool(f.draw_center).is_false()
	assert_int(f.border_width_left).is_greater_equal(2)


func test_disabled_text_differs_from_enabled() -> void:
	assert_bool(_t.get_color(&"font_disabled_color", &"Button") != _t.get_color(&"font_color", &"Button")).is_true()


func test_primary_text_contrast_meets_aa() -> void:
	var fill := (_t.get_stylebox(&"normal", ThemeBuilder.VARIATION_PRIMARY) as StyleBoxFlat).bg_color
	assert_float(ThemeTokens.contrast(_t.get_color(&"font_color", ThemeBuilder.VARIATION_PRIMARY), fill)).is_greater_equal(4.5)


func test_normal_and_danger_text_contrast_meets_aa() -> void:
	for v in [&"Button", ThemeBuilder.VARIATION_DANGER]:
		var fill := (_t.get_stylebox(&"normal", v) as StyleBoxFlat).bg_color
		assert_float(ThemeTokens.contrast(_t.get_color(&"font_color", v), fill)).is_greater_equal(4.5)
