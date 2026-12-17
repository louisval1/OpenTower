extends GdUnitTestSuite
## Palette contrast for the shared UI tokens.


func test_ink_on_cream_meets_aa() -> void:
	assert_float(ThemeTokens.contrast(ThemeTokens.INK, ThemeTokens.CREAM)).is_greater_equal(ThemeTokens.MIN_TEXT_CONTRAST)


func test_ink_on_cream_shade_meets_aa() -> void:
	assert_float(ThemeTokens.contrast(ThemeTokens.INK, ThemeTokens.CREAM_SHADE)).is_greater_equal(ThemeTokens.MIN_TEXT_CONTRAST)


func test_cream_on_charcoal_meets_aa() -> void:
	assert_float(ThemeTokens.contrast(ThemeTokens.TEXT_ON_CHARCOAL, ThemeTokens.CHARCOAL)).is_greater_equal(ThemeTokens.MIN_TEXT_CONTRAST)
	assert_float(ThemeTokens.contrast(ThemeTokens.TEXT_ON_CHARCOAL, ThemeTokens.CHARCOAL_HI)).is_greater_equal(ThemeTokens.MIN_TEXT_CONTRAST)


func test_contrast_extremes() -> void:
	assert_float(ThemeTokens.contrast(Color.BLACK, Color.WHITE)).is_equal_approx(21.0, 0.01)
	assert_float(ThemeTokens.contrast(Color.WHITE, Color.WHITE)).is_equal_approx(1.0, 0.001)
