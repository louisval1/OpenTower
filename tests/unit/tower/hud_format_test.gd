extends GdUnitTestSuite
## HudFormat text helpers. Story type: Logic (BLOCKING).


func test_money_zero_and_small() -> void:
	assert_str(HudFormat.money(0)).is_equal("$0")
	assert_str(HudFormat.money(999)).is_equal("$999")


func test_money_inserts_thousands_separators() -> void:
	assert_str(HudFormat.money(1000)).is_equal("$1,000")
	assert_str(HudFormat.money(1234567)).is_equal("$1,234,567")
	assert_str(HudFormat.money(1000000)).is_equal("$1,000,000")


func test_money_negative() -> void:
	assert_str(HudFormat.money(-500)).is_equal("-$500")
	assert_str(HudFormat.money(-1234)).is_equal("-$1,234")


func test_size_text_pluralises_floors() -> void:
	assert_str(HudFormat.size_text(9, 1)).is_equal("9 m x 1 floor")
	assert_str(HudFormat.size_text(6, 2)).is_equal("6 m x 2 floors")
