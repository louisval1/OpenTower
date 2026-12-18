extends GdUnitTestSuite
## Utilities Stage B part 2 (design/quick-specs/utilities-b-supply-demand.md s2 effects, s5 complaints, s6
## acceptance 1, 3, 5, 7): stress, evaluation and rent effects, complaint aliases. Story type: Logic (BLOCKING).

const SIM_PATH: String = "res://assets/data/simulation.json"


func _cfg(over: Dictionary = {}) -> SupplyDemandConfig:
	var d: Dictionary = {"fill_alpha": 0.5, "need_grace_days": 3, "ramp_days": 4, "watch_fill": 0.9,
			"stress_per_U": 30.0, "svc_pen_per_U": 40.0, "prod_loss_max": 0.15, "rent_mult_floor": 0.85,
			"shortage_stress_cap": 25.0,
			"weights": {"office": {"meals": 0.6, "lift": 0.2}, "hotel": {"clean": 0.25, "lift": 0.15}}}
	d.merge(over, true)
	return SupplyDemandConfig.from_dict(d)


func _facility(avg: float, cfg: SimConfig) -> FacilityState:
	var fs := FacilityState.new()
	fs.samples = cfg.min_samples + 10
	fs.peak_sum = avg * float(fs.samples)
	fs.scheduled = 100
	fs.completed = 100
	return fs


## Stress average that makes a full-service facility score `target`.
func _avg_for(target: float, cfg: SimConfig) -> float:
	return 100.0 - (target - cfg.w_service * 100.0) / cfg.w_stress


func test_worked_example_effects() -> void:
	var sd := SupplyDemand.new(_cfg())
	var u: float = 0.191
	assert_float(sd.stress_add(u)).is_equal_approx(5.73, 0.01)
	assert_float(sd.svc_pen(u)).is_equal_approx(7.64, 0.01)
	assert_float(sd.rent_mult(u)).is_equal_approx(0.971, 0.001)


func test_caps_and_floors() -> void:
	var sd := SupplyDemand.new(_cfg())
	assert_float(sd.stress_add(0.8)).is_equal(24.0)
	assert_float(sd.stress_add(2.0)).is_equal(25.0)  # cap
	assert_float(sd.rent_mult(0.8)).is_equal_approx(0.88, 0.0001)
	assert_float(sd.rent_mult(5.0)).is_equal(0.85)  # floor
	assert_float(sd.stress_add(0.0)).is_equal(0.0)
	assert_float(sd.rent_mult(0.0)).is_equal(1.0)


func test_productivity_flag_off_keeps_rent_but_not_stress() -> void:
	var sd := SupplyDemand.new(_cfg({"productivity_enabled": false}))
	assert_float(sd.rent_mult(0.6)).is_equal(1.0)
	assert_float(sd.stress_add(0.6)).is_equal_approx(18.0, 0.0001)
	assert_float(sd.svc_pen(0.6)).is_equal_approx(24.0, 0.0001)


func test_ramp_timing_drives_effects() -> void:
	var sd := SupplyDemand.new(_cfg())
	var adds: Array[float] = []
	for day: int in range(1, 9):
		sd.count_demand(1, "office", "meals", 10)
		sd.daily_update(day, true)
		adds.append(sd.stress_add(sd.shortage_u(1)))
	# fill_s is under 0.9 from day 1: nothing through day 3, 25 % day 4, full on day 7 (scale only).
	assert_float(adds[2]).is_equal(0.0)
	assert_float(adds[3]).is_greater(0.0)
	assert_float(adds[3]).is_less(adds[4])
	assert_float(adds[6]).is_greater(adds[5])


func test_effects_off_changes_nothing() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var fs := _facility(30.0, cfg)
	var g0: FacilityState.Grade = Evaluation.evaluate(fs, false, cfg)
	var s0: float = fs.last_score
	var fs2 := _facility(30.0, cfg)
	var g1: FacilityState.Grade = Evaluation.evaluate(fs2, false, cfg, 0.0, 0.0)
	assert_int(g1).is_equal(g0)
	assert_float(fs2.last_score).is_equal(s0)


func test_evaluation_example_costs_about_six_points() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var fs := _facility(_avg_for(70.0, cfg), cfg)
	Evaluation.evaluate(fs, false, cfg)
	assert_float(fs.last_score).is_equal_approx(70.0, 0.01)
	var fs2 := _facility(_avg_for(70.0, cfg), cfg)
	Evaluation.evaluate(fs2, false, cfg, 5.73, 7.64)
	assert_float(70.0 - fs2.last_score).is_equal_approx(6.4, 0.1)
	assert_int(Evaluation.grade_for_score(fs2.last_score, cfg)).is_equal(FacilityState.Grade.AMBER)


func test_service_penalty_floors_at_zero() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var s: float = Evaluation.score(0.0, 1, 10, cfg, 500.0)
	assert_float(s).is_equal_approx(cfg.w_stress * 100.0, 0.0001)


func test_single_need_at_zero_fill_stays_at_least_amber() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var sd := SupplyDemand.new(_cfg())
	for day: int in range(1, 20):  # office meals at fill 0, fully ramped
		sd.count_demand(1, "office", "meals", 10)
		sd.daily_update(day, true)
	var u: float = sd.shortage_u(1)
	assert_float(u).is_equal_approx(0.6, 0.01)
	for target: float in [70.0, 75.0, 90.0]:
		var fs := _facility(_avg_for(target, cfg), cfg)
		var g: FacilityState.Grade = Evaluation.evaluate(fs, false, cfg, sd.stress_add(u), sd.svc_pen(u))
		assert_bool(g == FacilityState.Grade.AMBER or g == FacilityState.Grade.GREEN).is_true()


func test_need_stress_tag_goes_into_causes_and_resets() -> void:
	var fs := FacilityState.new()
	assert_bool(fs.causes().has("need_stress")).is_false()
	fs.need_stress = 5.7
	assert_float(float(fs.causes()["need_stress"])).is_equal(5.7)
	fs.reset_quarter()
	assert_float(float(fs.last_causes["need_stress"])).is_equal(5.7)
	assert_float(fs.need_stress).is_equal(0.0)


func test_rent_sum_optional_in_save() -> void:
	var fs := FacilityState.new()
	assert_bool(fs.to_dict().has("rent_mult_sum")).is_false()
	fs.rent_mult_sum = 12.5
	var back := FacilityState.new()
	assert_bool(back.load_dict(fs.to_dict())).is_true()
	assert_float(back.rent_mult_sum).is_equal(12.5)


func test_need_states_and_complaint_aliases() -> void:
	var sd := SupplyDemand.new(_cfg())
	for day: int in range(1, 8):
		sd.count_demand(1, "office", "meals", 10)
		sd.daily_update(day, true)
	var st: Dictionary = sd.need_states(1)
	assert_str(String(st["meals"])).is_equal("critical")
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var cc: Complaints = Complaints.load_default()
	var fs := FacilityState.new()
	fs.served = 1
	fs.turned_away = 9
	var plain: Array[String] = cc.kinds_for(fs, true, true, false, false, false, cfg)
	assert_array(plain).contains(["turned_away"])
	var aliased: Array[String] = cc.kinds_for(fs, true, true, false, false, false, cfg, st)
	assert_array(aliased).contains(["need.meals.critical"])
	assert_array(aliased).not_contains(["turned_away"])
	# Non-need causes keep the old kind.
	var fs2 := FacilityState.new()
	var nr: Array[String] = cc.kinds_for(fs2, false, false, false, false, true, cfg, st)
	assert_array(nr).contains(["no_route"])
