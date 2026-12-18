extends GdUnitTestSuite
## HudFormat M4 tier and Tower report helpers. Story type: Logic (BLOCKING).


func _progress() -> Dictionary:
	return {"tier": 1, "next_tier": 2, "hold_count": 1, "hold_needed": 2, "nearest_unmet": "wait", "rows": [
		{"id": "size", "label": "Population", "current": 120.0, "target": 100.0, "status": "green", "met": true, "na": false, "higher_is_better": true},
		{"id": "wait", "label": "Peak wait (s)", "current": 70.0, "target": 60.0, "status": "amber", "met": false, "na": false, "higher_is_better": false},
		{"id": "build:hotel", "label": "hotel", "current": 0.0, "target": 1.0, "status": "red", "met": false, "na": false, "higher_is_better": true},
		{"id": "content", "label": "Content", "current": -1.0, "target": 0.6, "status": "red", "met": false, "na": true, "higher_is_better": true}]}


func test_tier_badge_roman_and_clamped() -> void:
	assert_str(HudFormat.tier_badge(1)).is_equal("Tier I")
	assert_str(HudFormat.tier_badge(3)).is_equal("Tier III")
	assert_str(HudFormat.tier_badge(9)).is_equal("Tier V")


func test_tooltip_and_meter() -> void:
	assert_str(HudFormat.tier_tooltip(_progress())).is_equal("Holding 1 of 2 quarters toward Tier II")
	assert_str(HudFormat.tier_tooltip({"next_tier": 0})).is_equal("Top tier reached")
	assert_float(HudFormat.tier_meter_fraction(_progress())).is_equal(0.25)
	assert_float(HudFormat.tier_meter_fraction({"next_tier": 0})).is_equal(1.0)


func test_status_marks_are_text() -> void:
	assert_str(HudFormat.status_mark("green")).is_equal("\u25CF")
	assert_str(HudFormat.status_mark("amber")).is_equal("\u25C6")
	assert_str(HudFormat.status_mark("red")).is_equal("\u25B2")


func test_requirement_lines() -> void:
	var rows: Array = _progress()["rows"]
	assert_str(HudFormat.requirement_line(rows[0])).is_equal("\u25CF Population 120 / 100")
	assert_str(HudFormat.requirement_line(rows[1])).is_equal("\u25C6 Peak wait (s) 70 s max 60 s")
	assert_str(HudFormat.requirement_line(rows[2])).is_equal("\u25B2 Build: hotel - missing")
	assert_str(HudFormat.requirement_line(rows[3])).is_equal("\u25B2 Content n/a / 60%")


func test_wait_gate_shown_in_screen_seconds_under_pace() -> void:
	var g: float = SimConfig.new().pace_g  # default 1.0; use a representative pace explicitly below
	assert_float(g).is_equal(1.0)
	var row: Dictionary = {"id": "wait", "label": "Peak wait (s)", "current": 1344.0, "target": 1152.0,
			"status": "amber", "met": false, "na": false, "higher_is_better": false}
	assert_str(HudFormat.requirement_line(row, 19.2)).is_equal("\u25C6 Peak wait (s) 70.0 s max 60.0 s")
	assert_str(HudFormat.requirement_value("wait", 1150.0, false, 19.2)).is_equal("59.9 s")
	assert_str(HudFormat.requirement_value("wait", 60.0)).is_equal("60 s")  # pace off: unchanged


func test_nearest_and_population_and_banner() -> void:
	assert_str(HudFormat.nearest_unmet_text(_progress())).is_equal("Nearest: Peak wait (s)")
	assert_str(HudFormat.nearest_unmet_text({"nearest_unmet": ""})).is_equal("")
	var lines := HudFormat.population_lines({"worker": 5, "resident": 2})
	assert_str(lines[0]).is_equal("Worker: 5")
	assert_str(lines[3]).is_equal("Visitor: 0")
	assert_str(HudFormat.tier_banner(2, 50000)).is_equal("Tier II reached, grant $50,000")
