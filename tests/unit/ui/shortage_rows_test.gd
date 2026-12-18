extends GdUnitTestSuite
## Shortages tab row formatting (HudFormat.shortage_*) and empty state. Story type: Logic/UI.

const ROW := {
	"need_id": "meals", "class": "office", "severity": 2, "trend": "worse",
	"amount": {"demand": 40, "capacity": 25, "unmet": 15, "unreach": 6},
	"affected": {"kind": "office", "floors": [1, 4]},
	"reach_floors": [3, 4], "fix": {"build_id": "snack_bar"}, "caused_by": "",
}


func test_amount_line() -> void:
	assert_str(HudFormat.shortage_amount_line(ROW)).is_equal("40 wanted, 25 served, 15 unmet")


func test_affected_line_span_and_single_floor() -> void:
	assert_str(HudFormat.shortage_affected_line(ROW)).starts_with("Offices, floors ")
	var one := {"affected": {"kind": "hotel", "floors": [3]}}
	assert_str(HudFormat.shortage_affected_line(one)).starts_with("Hotel rooms, floor ")


func test_reach_line() -> void:
	assert_str(HudFormat.shortage_reach_line(ROW)).starts_with("6 out of reach (floors ")
	assert_str(HudFormat.shortage_reach_line({"amount": {"unreach": 0}})).is_equal("All in reach")


func test_fix_trend_severity() -> void:
	assert_str(HudFormat.shortage_fix_line(ROW)).is_equal("Build: Snack Bar")
	assert_str(HudFormat.shortage_fix_line(ROW, "Snack")).is_equal("Build: Snack")
	assert_str(HudFormat.shortage_trend_text("worse")).is_equal("Getting worse")
	assert_str(HudFormat.shortage_trend_text("x")).is_equal("Steady")
	assert_str(HudFormat.shortage_trend_mark("better")).is_equal("v")
	assert_str(HudFormat.shortage_severity_name(9)).is_equal("Critical")
	assert_str(HudFormat.shortage_since_text(4)).is_equal("Since day 4")


func test_caused_by_and_layout() -> void:
	var child := {"need_id": "clean", "caused_by": "lift"}
	var parent := {"need_id": "lift", "caused_by": ""}
	assert_str(HudFormat.shortage_caused_by_line(child)).is_equal("Caused by: Lift trips")
	assert_str(HudFormat.shortage_caused_by_line(parent)).is_equal("")
	var lay := HudFormat.shortage_layout([child, parent])
	assert_int(lay.size()).is_equal(2)
	assert_bool(lay[0]["indent"]).is_false()
	assert_bool(lay[1]["indent"]).is_true()
	assert_int(HudFormat.shortage_layout([parent, parent, parent], 2).size()).is_equal(2)


func test_empty_state() -> void:
	var t := HudFormat.shortage_empty_text()
	assert_str(t[0]).is_equal("No shortages")
	assert_str(t[1]).is_equal("Every need is being met.")
	assert_int(HudFormat.shortage_layout([]).size()).is_equal(0)


func test_feed_strings() -> void:
	ShortageStrings.install()
	for n in ["meals", "lift", "clean"]:
		assert_str(TranslationServer.translate("feed.shortage." + n)).is_not_equal("feed.shortage." + n)
