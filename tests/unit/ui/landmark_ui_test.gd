extends GdUnitTestSuite
## LandmarkUi pure helpers (spec m7-endgame 3.5, 11 B2).

func _rows(lobbies: int = 3, streak: int = 4, garden: bool = true, tier: int = 5, size: int = 9600) -> Array[Dictionary]:
	return LandmarkUi.checklist_rows(lobbies, 3, streak, 4, 80, garden, 50, tier, size, 9500)


func test_row_labels() -> void:
	var rows := _rows(2, 2)
	assert_str(String(rows[0]["label"])).is_equal("Sky Lobbies 2 / 3")
	assert_str(String(rows[1]["label"])).is_equal("Content 80 percent streak 2 / 4")
	assert_str(String(rows[2]["label"])).is_equal("Sky Garden floor 50+ with Express stop")
	assert_str(String(rows[3]["label"])).is_equal("Tier V held")
	assert_str(String(rows[4]["label"])).contains("9,500")


func test_first_unmet_is_highlighted() -> void:
	assert_str(String(LandmarkUi.first_unmet(_rows()))).is_equal("")
	assert_str(String(LandmarkUi.first_unmet(_rows(2, 1)))).is_equal("landmark_lobbies")
	assert_str(String(LandmarkUi.first_unmet(_rows(3, 1, false)))).is_equal("landmark_content")
	assert_str(String(LandmarkUi.first_unmet(_rows(3, 4, true, 4)))).is_equal("landmark_tier")
	var bb := LandmarkUi.report_bbcode(_rows(3, 4, true, 5, 9000), "#0f0", "#f00")
	assert_str(bb).contains("> [ ] Size")
	assert_str(bb).contains("[x] Sky Lobbies 3 / 3")
	assert_bool(bb.contains("> [x]")).is_false()


func test_thousands_and_stats() -> void:
	assert_str(LandmarkUi.thousands(950)).is_equal("950")
	assert_str(LandmarkUi.thousands(9500)).is_equal("9,500")
	assert_str(LandmarkUi.thousands(1234567)).is_equal("1,234,567")
	var s := LandmarkUi.final_stats(1200, 10250, 43)
	assert_str(s[0]).is_equal("Time taken: 1200 days")
	assert_str(s[1]).is_equal("Peak population: 10,250")
	assert_str(s[2]).is_equal("Quarters: 43")


func test_latch() -> void:
	assert_bool(LandmarkUi.should_show(false)).is_true()
	assert_bool(LandmarkUi.should_show(true)).is_false()
