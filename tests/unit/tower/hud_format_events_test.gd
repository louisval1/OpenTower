extends GdUnitTestSuite
## Pure formatters for the M6 problem feed, order buttons and Events log (spec m6 section 10).


func test_severity_tag_has_text_and_icon() -> void:
	assert_str(HudFormat.severity_tag(3)).contains("URGENT").contains("\u25B2")
	assert_str(HudFormat.severity_tag(2)).contains("WARNING")
	assert_str(HudFormat.severity_tag(1)).contains("INFO")


func test_countdown_text() -> void:
	assert_str(HudFormat.countdown_text(-1, 100)).is_equal("")
	assert_str(HudFormat.countdown_text(100, 100)).is_equal("now")
	assert_str(HudFormat.countdown_text(145, 100)).is_equal("in 45m")
	assert_str(HudFormat.countdown_text(265, 100)).is_equal("in 2h 45m")


func test_age_text() -> void:
	assert_str(HudFormat.age_text(100, 100)).is_equal("now")
	assert_str(HudFormat.age_text(0, 90)).is_equal("1h ago")
	assert_str(HudFormat.age_text(0, 3000)).is_equal("2d ago")


func test_feed_row_merges_and_counts_down() -> void:
	var row: Dictionary = {"severity": 3, "text_key": "Hotel rooms dirty", "count": 6, "deadline_min": 130}
	var t: String = HudFormat.feed_row_text(row, 100)
	assert_str(t).contains("URGENT").contains("Hotel rooms dirty x6").contains("in 30m")


func test_order_button_text_and_reason() -> void:
	assert_str(HudFormat.order_button_text("Call brigade", 20000)).is_equal("Call brigade ($20,000)")
	assert_str(HudFormat.order_button_text("Evacuate", 0)).is_equal("Evacuate")
	assert_str(HudFormat.order_disabled_reason(5000, 6000, false)).is_equal("")
	assert_str(HudFormat.order_disabled_reason(5000, 2000, false)).is_equal("Need $3,000 more")
	assert_str(HudFormat.order_disabled_reason(0, 0, true)).is_equal("Already ordered")


func test_order_table_matches_sim_ids() -> void:
	assert_int(HudFormat.EVENT_ORDERS["security_scare"].size()).is_equal(2)
	assert_str(HudFormat.EVENT_ORDERS["fire"][0]["id"]).is_equal("call_brigade")
	assert_str(HudFormat.EVENT_ORDERS["critic"][0]["id"]).is_equal("rush_clean")


func test_log_row_text_and_quarter() -> void:
	var row: Dictionary = {"type": "fire", "floor": 3, "outcome": "lost", "cost_charged": 20000}
	assert_str(HudFormat.log_row_text(row, 2)).contains("Q2").contains("Fire").contains("\u25A0 Lost").contains("$20,000")
	assert_int(HudFormat.quarter_of_minute(1440 * 10, 5)).is_equal(2)


func test_event_banner() -> void:
	assert_str(HudFormat.event_banner("fire", 4, 4)).is_equal("Fire! Game slowed to Normal (x1).")
