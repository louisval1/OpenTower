extends GdUnitTestSuite
## Facility grading, red streak, vacating, re-letting. Story type: Logic (BLOCKING).

const G := FacilityState.Grade


func _cfg() -> SimConfig:
	return SimFixtures.make_config()


func test_score_boundaries_are_inclusive() -> void:
	var cfg: SimConfig = _cfg()
	assert_int(Evaluation.grade_for_score(65.0, cfg)).is_equal(G.GREEN)
	assert_int(Evaluation.grade_for_score(64.99, cfg)).is_equal(G.AMBER)
	assert_int(Evaluation.grade_for_score(40.0, cfg)).is_equal(G.AMBER)
	assert_int(Evaluation.grade_for_score(39.99, cfg)).is_equal(G.RED)


func test_worked_examples_score_79_and_24() -> void:
	var cfg: SimConfig = _cfg()
	assert_float(Evaluation.score(35.0, 10, 10, cfg)).is_equal_approx(79.0, 0.0001)
	assert_float(Evaluation.score(60.0, 0, 10, cfg)).is_equal_approx(24.0, 0.0001)
	assert_float(Evaluation.score(0.0, 5, 5, cfg)).is_equal_approx(100.0, 0.0001)
	assert_float(Evaluation.score(100.0, 0, 5, cfg)).is_equal_approx(0.0, 0.0001)


func _tenant_state(samples: int, peak_sum: float, scheduled: int, completed: int) -> FacilityState:
	var fs := FacilityState.new()
	fs.samples = samples
	fs.peak_sum = peak_sum
	fs.scheduled = scheduled
	fs.completed = completed
	return fs


func test_office_with_enough_samples_is_graded() -> void:
	var fs: FacilityState = _tenant_state(3, 105.0, 3, 3)  # A = 35
	assert_int(Evaluation.evaluate(fs, false, _cfg())).is_equal(G.GREEN)
	assert_float(fs.last_score).is_equal_approx(79.0, 0.0001)
	var red: FacilityState = _tenant_state(3, 180.0, 3, 0)  # A = 60, no attendance
	assert_int(Evaluation.evaluate(red, false, _cfg())).is_equal(G.RED)
	assert_float(red.last_score).is_equal_approx(24.0, 0.0001)


func test_grey_below_min_samples() -> void:
	var fs: FacilityState = _tenant_state(2, 200.0, 2, 0)
	assert_int(Evaluation.evaluate(fs, false, _cfg())).is_equal(G.GREY)


func test_streak_rules_red_amber_grey() -> void:
	var cfg: SimConfig = _cfg()
	var fs := FacilityState.new()
	assert_bool(Evaluation.apply_streak(fs, G.RED, cfg)).is_false()
	assert_int(fs.red_streak).is_equal(1)
	Evaluation.apply_streak(fs, G.GREY, cfg)
	assert_int(fs.red_streak).is_equal(1)  # grey keeps the streak
	Evaluation.apply_streak(fs, G.AMBER, cfg)
	assert_int(fs.red_streak).is_equal(0)  # amber resets it
	Evaluation.apply_streak(fs, G.RED, cfg)
	assert_bool(Evaluation.apply_streak(fs, G.RED, cfg)).is_true()  # two reds leave
	Evaluation.apply_streak(fs, G.GREEN, cfg)
	assert_int(fs.red_streak).is_equal(0)


func test_snack_bar_uses_served_over_served_plus_turned_away() -> void:
	var fs := FacilityState.new()
	fs.served = 6
	fs.turned_away = 2
	fs.visit_stress_sum = 120.0  # A = 20
	assert_int(Evaluation.evaluate(fs, true, _cfg())).is_equal(G.GREEN)
	assert_float(fs.last_service).is_equal_approx(0.75, 0.0001)
	assert_float(fs.last_score).is_equal_approx(0.6 * 80.0 + 0.4 * 75.0, 0.0001)


func test_snack_bar_with_two_visits_is_grey() -> void:
	var fs := FacilityState.new()
	fs.served = 1
	fs.turned_away = 1
	assert_int(Evaluation.evaluate(fs, true, _cfg())).is_equal(G.GREY)


func test_two_red_quarters_vacate_and_office_is_relet_after_four_days() -> void:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	m.place("office", Vector2i(20, 2))
	var sim: Simulation = SimFixtures.make_sim(m)
	var grades: Array[int] = []
	var vacated_day: Array[int] = []
	sim.quarter_settled.connect(func(_q: int, _l: Ledger) -> void:
		var fs: FacilityState = sim.facility_state(m.placement_at(Vector2i(20, 2)).uid)
		grades.append(fs.grade)
		if not fs.occupied and vacated_day.is_empty():
			vacated_day.append(sim.clock.day()))
	SimFixtures.run_to(sim, 4, 1)  # quarter 0 settles with a working tower
	m.bulldoze(Vector2i(15, 1))  # cut floors 1-2: the office is unreachable
	SimFixtures.run_to(sim, 12, 1)
	assert_int(grades.size()).is_equal(3)
	assert_int(grades[1]).is_equal(G.RED)
	assert_int(grades[2]).is_equal(G.GREY)  # vacated: grey
	assert_array(vacated_day).is_equal([12])
	var fs: FacilityState = sim.facility_state(m.placement_at(Vector2i(20, 2)).uid)
	assert_bool(fs.occupied).is_false()
	assert_int(sim.population()).is_equal(0)
	assert_int(fs.red_streak).is_equal(0)
	# fix the tower; re-let only after relet_days (day 12 + 4 = day 16, 06:00)
	m.place("stairs", Vector2i(15, 1))
	SimFixtures.run_to(sim, 16, 359)
	assert_bool(fs.occupied).is_false()
	SimFixtures.run_to(sim, 16, 361)
	assert_bool(fs.occupied).is_true()
	assert_int(sim.population()).is_equal(6)
