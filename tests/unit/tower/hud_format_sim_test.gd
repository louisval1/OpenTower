extends GdUnitTestSuite
## HudFormat M2 helpers (clock, ledger, facility inspector line). Story type: Logic (BLOCKING).


func _state(grade: FacilityState.Grade, tenants: int) -> FacilityState:
	var fs := FacilityState.new()
	fs.grade = grade
	fs.occupied = tenants > 0
	fs.vacancy = FacilityState.Vacancy.NONE
	for i: int in range(tenants):
		fs.tenants.append(i + 1)
	return fs


func test_clock_line_weekday_and_weekend() -> void:
	assert_str(HudFormat.clock_line(3, 365, false)).is_equal("Day 4  06:05  Weekday")
	assert_str(HudFormat.clock_line(0, 0, true)).is_equal("Day 1  00:00  Weekend")


func test_quarter_label_is_one_based() -> void:
	assert_str(HudFormat.quarter_label(0)).is_equal("Q1")


func test_speed_label() -> void:
	assert_str(HudFormat.speed_label(0)).is_equal("||")
	assert_str(HudFormat.speed_label(1, 4)).is_equal("x0.25")
	assert_str(HudFormat.speed_label(4, 4)).is_equal("x1")
	assert_str(HudFormat.speed_label(8, 4)).is_equal("x2")
	assert_str(HudFormat.speed_label(16, 4)).is_equal("x4")


func test_speed_names_and_tooltips() -> void:
	assert_str(HudFormat.speed_full_name(1, 4)).is_equal("Slow (x0.25)")
	assert_str(HudFormat.speed_full_name(4, 4)).is_equal("Normal (x1)")
	assert_str(HudFormat.speed_full_name(8, 4)).is_equal("Fast (x2)")
	assert_str(HudFormat.speed_full_name(16, 4)).is_equal("Very fast (x4)")
	assert_str(HudFormat.speed_full_name(0, 4)).is_equal("Pause")
	assert_str(HudFormat.speed_tooltip(1, 1200.0, 4)).is_equal("Slow (x0.25): 1 game day = 20 min")
	assert_str(HudFormat.speed_tooltip(4, 1200.0, 4)).is_equal("Normal (x1): 1 game day = 5 min")
	assert_str(HudFormat.speed_tooltip(8, 1200.0, 4)).is_equal("Fast (x2): 1 game day = 2 min 30 s")
	assert_str(HudFormat.speed_tooltip(16, 1200.0, 4)).is_equal("Very fast (x4): 1 game day = 1 min 15 s")


func test_ledger_lines() -> void:
	var l := Ledger.new()
	l.rent = 1200
	l.snack_sales = 300
	l.apartment_sales = 0
	l.upkeep = 500
	var lines := HudFormat.ledger_lines(l)
	assert_array(Array(lines)).is_equal([
		"Rent  +$1,200", "Snack sales  +$300", "Apartment sales  $0", "Upkeep  -$500", "Net  +$1,000"])


func test_ledger_negative_net() -> void:
	var l := Ledger.new()
	l.upkeep = 400
	assert_str(HudFormat.ledger_lines(l)[4]).is_equal("Net  -$400")


func test_facility_line_with_top_cause() -> void:
	var fs := _state(FacilityState.Grade.GREEN, 6)
	fs.wait_minutes = 10.0
	var scores := HudFormat.cause_scores(fs, 2.0, 15.0)
	assert_str(HudFormat.facility_line("Office Suite", fs, 22.4, scores)) \
			.is_equal("Office Suite: green, 6 tenants, avg stress 22, top cause: waiting")


func test_facility_line_no_cause_and_singular() -> void:
	var fs := _state(FacilityState.Grade.AMBER, 1)
	var scores := HudFormat.cause_scores(fs, 2.0, 15.0)
	assert_str(HudFormat.facility_line("Flat", fs, 0.0, scores)) \
			.is_equal("Flat: amber, 1 tenant, avg stress 0")


func test_top_cause_picks_highest() -> void:
	var fs := _state(FacilityState.Grade.RED, 2)
	fs.wait_minutes = 1.0
	fs.crowd_stress = 9.0
	fs.failed_trips = 1
	assert_str(HudFormat.top_cause(HudFormat.cause_scores(fs, 2.0, 15.0))).is_equal("failed trips")
	fs.failed_trips = 0
	assert_str(HudFormat.top_cause(HudFormat.cause_scores(fs, 2.0, 15.0))).is_equal("crowding")


func test_cause_scores_fall_back_to_last_quarter() -> void:
	var fs := _state(FacilityState.Grade.RED, 2)
	fs.long_stress = 5.0
	fs.reset_quarter()
	assert_str(HudFormat.top_cause(HudFormat.cause_scores(fs, 2.0, 15.0))).is_equal("long trips")


func test_vacant_facility_shows_reason() -> void:
	var fs := FacilityState.new()
	fs.vacancy = FacilityState.Vacancy.UNREACHABLE
	assert_str(HudFormat.facility_line("Office Suite", fs, 0.0, {})) \
			.is_equal("Office Suite: grey, No tenants: unreachable")


func test_snack_bar_shows_served_of_visits() -> void:
	var fs := FacilityState.new()
	fs.grade = FacilityState.Grade.GREY
	fs.served = 12
	fs.turned_away = 2
	assert_str(HudFormat.facility_line("Snack Bar", fs, 0.0, {}, false)) \
			.is_equal("Snack Bar: grey, served 12 of 14 visits this quarter")


func test_snack_bar_without_visits_shows_no_evaluation() -> void:
	var fs := FacilityState.new()
	assert_str(HudFormat.facility_line("Snack Bar", fs, 0.0, {}, false)) \
			.is_equal("Snack Bar: grey, no evaluation yet")


func test_red_failed_trips_leads_with_cause_and_omits_zero_stress() -> void:
	var fs := _state(FacilityState.Grade.RED, 6)
	fs.failed_trips = 3
	var scores := HudFormat.cause_scores(fs, 2.0, 15.0)
	assert_str(HudFormat.facility_line("Office Suite", fs, 0.0, scores)) \
			.is_equal("Office Suite: red, 6 tenants, can't reach their floor (failed trips)")
	assert_str(HudFormat.facility_line("Office Suite", fs, 12.0, scores)) \
			.is_equal("Office Suite: red, 6 tenants, can't reach their floor (failed trips), avg stress 12")
