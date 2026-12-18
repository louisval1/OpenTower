extends GdUnitTestSuite
## Tower report "Why tenants are unhappy" section (Hud.complaints_bbcode) and the Inspect pop-up card's
## pure formatting (InspectCard.view_model / card_rect). Story type: UI (pure format part).

const COLORS := {"red": "#B00020", "amber": "#A05A00", "green": "#1B6B2F"}


func _row(kind: String, uids: Array[int], floors: Array[int], sev: int = 2) -> Dictionary:
	return {"kind": kind, "headline": "Headline " + kind, "what_they_want": "Hint " + kind, "severity": sev,
			"count": uids.size(), "uids": uids, "floors": floors, "red_count": 0, "impact": sev * 10}


func _rows(n: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in n:
		out.append(_row("k%d" % i, [100 + i] as Array[int], [i] as Array[int]))
	return out


func test_no_complaints_rated_says_content() -> void:
	var t := Hud.complaints_bbcode([] as Array[Dictionary], true, COLORS)
	assert_str(t).contains("Why tenants are unhappy").contains("Tenants are content.")
	assert_str(t).not_contains("[url=")


func test_no_complaints_unrated_says_not_rated_yet() -> void:
	var t := Hud.complaints_bbcode([] as Array[Dictionary], false, COLORS)
	assert_str(t).contains("No rooms rated yet.").not_contains("Tenants are content.")


func test_complaint_has_link_marker_count_floors_and_want() -> void:
	var rows: Array[Dictionary] = [_row("no_route", [7, 9] as Array[int], [2, 4] as Array[int], 3)]
	var t := Hud.complaints_bbcode(rows, true, COLORS)
	assert_str(t).contains("[url=cx:7]").contains("!!! Headline no_route").contains("2 rooms")
	assert_str(t).contains("Wants: Hint no_route").contains("#B00020")
	assert_str(t).not_contains("more")


func test_single_room_single_floor() -> void:
	var rows: Array[Dictionary] = [_row("a", [3] as Array[int], [2] as Array[int], 1)]
	var t := Hud.complaints_bbcode(rows, true, COLORS)
	assert_str(t).contains("1 room").not_contains("1 rooms").contains("! Headline a").contains("#A05A00")


func test_more_than_five_shows_plus_n_more() -> void:
	var t := Hud.complaints_bbcode(_rows(8), true, COLORS)
	assert_str(t).contains("+3 more").contains("Headline k4").not_contains("Headline k5")


func test_exactly_five_has_no_more_line() -> void:
	assert_str(Hud.complaints_bbcode(_rows(5), true, COLORS)).not_contains("more")


func _info(over: Dictionary = {}) -> Dictionary:
	var d := {"facility_name": "Office", "occupied": true, "occupant_label": "Business", "occupant_name": "Acme Ltd",
			"count": 12, "count_noun": "employees", "tenancy_text": "3 days", "tenancy_days": 3,
			"happiness_label": "Unhappy", "happiness": 31, "grade": "red", "complaints": [
				{"kind": "no_route", "headline": "No way in", "want": "Build stairs"}]}
	d.merge(over, true)
	return d


func test_card_view_model_rated_with_complaint() -> void:
	var vm := InspectCard.view_model(_info(), {"location": "Floor 2", "rows": []})
	assert_str(str(vm["title"])).is_equal("Office")
	assert_str(str(vm["occupant_line"])).is_equal("Business: Acme Ltd")
	assert_str(str(vm["count_line"])).is_equal("12 employees")
	assert_str(str(vm["tenancy_line"])).is_equal("Here for 3 days")
	assert_str(str(vm["happiness_line"])).is_equal("Unhappy (31/100)")
	assert_array(vm["complaints"] as Array).has_size(1)
	assert_str(str((vm["complaints"] as Array)[0]["want_line"])).is_equal("Wants: Build stairs")
	assert_str(str(vm["complaints_empty"])).is_empty()


func test_card_view_model_green_says_no_complaints() -> void:
	var vm := InspectCard.view_model(_info({"grade": "green", "happiness": 90, "complaints": []}))
	assert_str(str(vm["complaints_empty"])).is_equal("No complaints")


func test_card_view_model_vacant_and_unrated() -> void:
	var vm := InspectCard.view_model(_info({"occupied": false, "occupant_name": "", "grade": "grey", "happiness": -1, "complaints": []}))
	assert_bool(bool(vm["vacant"])).is_true()
	assert_str(str(vm["occupant_line"])).is_empty()
	assert_str(str(vm["happiness_line"])).is_equal("Not rated yet")
	assert_str(str(vm["complaints_empty"])).is_empty()


func test_card_view_model_keeps_only_known_fact_rows() -> void:
	var rows := [{"id": "upkeep", "label": "Upkeep", "value": "$300"}, {"id": "service", "label": "Service", "value": "71%"}]
	var vm := InspectCard.view_model(_info(), {"rows": rows})
	assert_array(vm["facts"] as Array).has_size(1)


func test_card_rect_top_right_below_bar_and_inside_1024x600() -> void:
	var vp := Vector2(1024, 600)
	var ins := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var r := InspectCard.card_rect(vp, ins, 48.0, 80.0, 900.0, 56.0)
	assert_float(r.position.y).is_equal(48.0 + InspectCard.GAP)
	assert_float(r.end.x).is_equal(vp.x - 56.0)
	assert_float(r.end.y).is_less_equal(vp.y - 80.0)
	assert_float(r.size.x).is_less_equal(InspectCard.CARD_W)
