extends GdUnitTestSuite
## M7 A5 (design/quick-specs/m7-endgame.md section 3.6): headless scale bench on the prebuilt 100-floor,
## ~4k-person fixture (the density-limited maximum of a 100-floor tower since the real-time-pace density change; was 10k) (tests/unit/sim/scale_fixture.gd). Times one minute step and the culled people query.
## Budgets come from assets/data/endgame.json "perf"; the asserted bounds are multiples of them so shared CI
## machines do not flake (the printed figures are the real record). No GPU: draw cost is not measured.
## Story type: Integration (BLOCKING).

const ENDGAME_PATH: String = "res://assets/data/endgame.json"
## Population the fixture must hold: 13 condos x 100 floors x 3 occupants (test-only condo override; shipping condo is 1) less the sky-lobby gaps = 3,891. endgame.json "people_target" (10,000) predates the density change and is not used here; the
## perf budgets (step_ms_mean, step_ms_p99, rows_ms) are unchanged and still read from endgame.json.
const PEOPLE_TARGET: int = 3800
## Test-only condo occupancy (the pre-R6 shipping value) so the fixture keeps its ~3.9k-person worst case.
const STRESS_CONDO_OCCUPANTS: int = 3
const MEASURE_MINUTES: int = 1440
const CI_SLACK: float = 3.0
## Upper bound on warm-up days spent waiting for the route cache to fill (the loop stops earlier once a whole
## day runs no cold plan). Day 0 has no trips, so the cache fills over the following days.
## Raised 8 -> 12 for the slower pace (f=1.5): longer trips spread the first plans over more days, measured cold plans per
## day 1540, 606, 1001, 335, 171, 67, 44, 24 (warm on day 8 of 8, no headroom). The loop still stops at the first warm day.
const MAX_WARM_DAYS: int = 12
## The route cache is keyed by (from, to) pair, and visit/shop destinations are random, so the cold-plan count
## per day decays geometrically (2741, 481, 203, 160, 72, 39, 30, 13 ...) and never reaches exactly zero in a
## bounded run. The cache counts as warm once a whole day runs fewer cold plans than this share of the people.
const WARM_COLD_SHARE: float = 0.01
const CAMERA := Rect2(30.0, 40.0, 60.0, 10.0)
const WHOLE_TOWER := Rect2(0.0, 0.0, 120.0, 101.0)

static var _sim: Simulation
static var _perf: Dictionary = {}
static var _steps: Array[float] = []
static var _bad: int = 0
static var _max_cold_per_minute: int = 0
static var _warm_days: int = 0
static var _warmed: bool = false  ## True when the warm criterion was met (a break), not merely the day cap reached
static var _cold_by_day: Array[int] = []


func before() -> void:
	if _sim != null:
		return
	var f: FileAccess = FileAccess.open(ENDGAME_PATH, FileAccess.READ)
	_perf = (JSON.parse_string(f.get_as_text()) as Dictionary).get("perf", {}) as Dictionary
	var model := TowerModel.new(_stress_catalog())
	var cfg: SimConfig = SimConfig.load_from_file(ScaleFixture.SIM_PATH)
	# Stay inside quarter 0 for the whole warm-up and measured day: the first settlement evicts the fixture.
	# Quarter length is a bench knob here (the shipping 2-day quarter leaves no room to warm the cache).
	cfg.days_per_quarter = MAX_WARM_DAYS + 3
	_sim = UtilityOff.apply(Simulation.new(model, cfg, PrestigeConfig.load_from_file(ScaleFixture.PRESTIGE_PATH)))
	_bad = ScaleFixture.build(model, _sim)
	# Warm-up, deliberately excluded from the measurement: the first day with trips pays a cold-route burst
	# (every person plans once, 3,891 plans at ~0.9 ms), spread over the morning rush by
	# max_cold_plans_per_minute (simulation.json). That bounded one-off cost (asserted below) is not the
	# steady state the budgets describe, so run day 0 (move-in, no trips), then whole days until one runs no
	# cold plan (cache warm: under WARM_COLD_SHARE of the people), capped at MAX_WARM_DAYS.
	var per_day: int = _sim.config.minutes_per_day
	for i: int in range(per_day):
		_sim.step_minute()
	for d: int in range(MAX_WARM_DAYS):
		var plans_before: int = _sim.planner.cold_plan_count
		for i: int in range(per_day):
			var before_min: int = _sim.planner.cold_plan_count
			_sim.step_minute()
			_max_cold_per_minute = maxi(_max_cold_per_minute, _sim.planner.cold_plan_count - before_min)
		_warm_days = d + 1
		_cold_by_day.append(_sim.planner.cold_plan_count - plans_before)
		if float(_sim.planner.cold_plan_count - plans_before) < WARM_COLD_SHARE * float(_sim.population()):
			_warmed = true
			break
	for j: int in range(MEASURE_MINUTES):
		var c0: int = _sim.planner.cold_plan_count
		var t0: int = Time.get_ticks_usec()
		_sim.step_minute()
		_steps.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		_max_cold_per_minute = maxi(_max_cold_per_minute, _sim.planner.cold_plan_count - c0)


## Worst-case stress catalog: the shipping catalog with a test-only condo override of STRESS_CONDO_OCCUPANTS
## (two-clock R6 cut the shipped condo to 1 occupant, which leaves this fixture at ~1,300 people). Perf budgets are unchanged.
func _stress_catalog() -> FacilityCatalog:
	var f: FileAccess = FileAccess.open(ScaleFixture.CATALOG_PATH, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	for fac: Variant in d["facilities"]:
		if (fac as Dictionary).get("id", "") == "condo":
			((fac as Dictionary)["sim"] as Dictionary)["occupants"] = STRESS_CONDO_OCCUPANTS
	return FacilityCatalog.from_dict(d)


func _rows_ms(rect: Rect2) -> float:
	var rows := PackedFloat32Array()
	var t0: int = Time.get_ticks_usec()
	for i: int in range(5):
		_sim.people_view_rows(rect, rows)
	return float(Time.get_ticks_usec() - t0) / 1000.0 / 5.0


func test_fixture_is_100_floors_and_about_4k_people() -> void:
	assert_int(_bad).is_greater_equal(0)
	assert_int(_sim.population()).is_greater_equal(PEOPLE_TARGET)
	var top: int = 0
	for pl: TowerModel.Placement in _sim.model.placements():
		top = maxi(top, pl.cell.y)
	assert_int(top).is_equal(int(_perf.get("floors", 100)))


func test_minute_step_mean_and_p99_within_budget() -> void:
	var sorted: Array[float] = _steps.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for v: float in sorted:
		sum += v
	var mean: float = sum / float(sorted.size())
	var p99: float = sorted[int(float(sorted.size()) * 0.99)]
	var culled: float = _rows_ms(CAMERA)
	var whole: float = _rows_ms(WHOLE_TOWER)
	print("SCALE_BENCH people=%d floors=%d step_mean_ms=%.2f step_p99_ms=%.2f step_max_ms=%.1f rows_camera_ms=%.2f rows_whole_ms=%.2f" % [
			_sim.population(), int(_perf.get("floors", 100)), mean, p99, sorted[-1], culled, whole])
	assert_float(mean).is_less(float(_perf.get("step_ms_mean", 7.0)) * CI_SLACK)
	assert_float(p99).is_less(float(_perf.get("step_ms_p99", 12.0)) * CI_SLACK)
	assert_float(culled).is_less(float(_perf.get("rows_ms", 8.0)) * CI_SLACK)


func test_cold_route_plans_per_minute_stay_within_cap() -> void:
	## The cold-day burst excluded from the timing above is bounded: no step (warm-up or measured) runs more
	## cold RoutePlanner.plan calls than max_cold_plans_per_minute.
	var cap: int = _sim.config.max_cold_plans_per_minute
	print("SCALE_BENCH cold_by_day=", _cold_by_day, " people=", _sim.population())
	print("SCALE_BENCH warm_days=%d max_cold_plans_in_a_minute=%d cap=%d" % [_warm_days, _max_cold_per_minute, cap])
	assert_int(cap).is_greater(0)
	assert_int(_max_cold_per_minute).is_less_equal(cap)
	assert_bool(_warmed).is_true()  # cache actually warmed (criterion met within MAX_WARM_DAYS) before measuring


func test_culled_rows_are_a_subset_of_the_whole_tower() -> void:
	var rows := PackedFloat32Array()
	var part: int = _sim.people_view_rows(CAMERA, rows)
	var all_n: int = _sim.people_view_rows(WHOLE_TOWER, rows)
	assert_int(part).is_less(all_n)
	assert_int(_sim.people_view_rows_scan(CAMERA, rows)).is_equal(part)


func test_view_queries_only_the_camera_rect() -> void:
	## Guard: the view asks for the camera rectangle once per frame and never the unculled list.
	var src: String = FileAccess.get_file_as_string("res://src/tower/people_view.gd")
	assert_int(src.count("sim.people_view_rows(")).is_equal(1)
	assert_bool(src.contains("people_views()")).is_false()
	assert_bool(src.contains("people_view_rows_scan")).is_false()


func test_step_is_deterministic_for_equal_fixtures() -> void:
	var a: Simulation = ScaleFixture.make_populated()
	var b: Simulation = ScaleFixture.make_populated()
	for i: int in range(30):
		a.step_minute()
		b.step_minute()
	assert_int(a.population()).is_equal(b.population())
	assert_int(a.lifts.state_hash()).is_equal(b.lifts.state_hash())
