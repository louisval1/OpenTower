extends GdUnitTestSuite
## M5 rent level and neighbour formatters (spec m5 section 10).


func test_rent_button_text_marks_selected_and_level() -> void:
	assert_str(HudFormat.rent_button_text("high", true)).is_equal("* High +")
	assert_str(HudFormat.rent_button_text("low", false)).is_equal("Low -")


func test_rent_effect_text() -> void:
	assert_str(HudFormat.rent_effect_text(1.3, 10.0, 0.8)).is_equal("Rent x1.30, start stress +10, demand x0.80")
	assert_str(HudFormat.rent_effect_text(0.75, -4.0, 1.15)).contains("start stress -4")


func test_neighbour_lines_inactive_is_empty() -> void:
	assert_int(HudFormat.neighbour_lines({"active": false}).size()).is_equal(0)


func test_neighbour_lines_lists_effects() -> void:
	var s := {"active": true, "stress_per_day": 1.8, "rent_mult": 0.96, "visit_mult": 0.9,
			"dislikes": [{"def_id": "recycling_plant", "effect": 1.5}], "likes": [{"def_id": "bistro", "effect": 0.8}]}
	var lines := HudFormat.neighbour_lines(s, {"bistro": "Bistro"})
	assert_int(lines.size()).is_equal(3)
	assert_str(lines[0]).is_equal("Neighbours: stress +1.8/day, rent x0.96, visits x0.90")
	assert_str(lines[1]).is_equal("Dislikes: recycling_plant -1.5")
	assert_str(lines[2]).is_equal("Likes: Bistro +0.8")


func test_population_lines_include_visitor() -> void:
	assert_str(HudFormat.population_lines({"visitor": 7})[3]).is_equal("Visitor: 7")


func test_rent_fail_text() -> void:
	assert_str(HudFormat.rent_fail_text("high")).contains("High")
