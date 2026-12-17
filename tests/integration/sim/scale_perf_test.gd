extends GdUnitTestSuite
## M7 A5 (design/quick-specs/m7-endgame.md section 3.6): headless scale bench on the prebuilt 100-floor,
## ~4k-person fixture (the density-limited maximum of a 100-floor tower since the real-time-pace density change; was 10k) (tests/unit/sim/scale_fixture.gd). Times one minute step and the culled people query.
## Budgets come from assets/data/endgame.json "perf"; the asserted bounds are multiples of them so shared CI
## machines do not flake (the printed figures are the real record). No GPU: draw cost is not measured.
## Story type: Integration (BLOCKING).

const ENDGAME_PATH: String = "res://assets/data/endgame.json"
## Population the fixture must hold: 13 condos x 100 floors x 3 occupants less the sky-lobby gaps = 3,891 at the
## shipping density. endgame.json "people_target" (10,000) predates the density change and is not used here; the
## perf budgets (step_ms_mean, step_ms_p99, rows_ms) are unchanged and still read from endgame.json.
const PEOPLE_TARGET: int = 3800
const MEASURE_MINUTES: int = 1440
const CI_SLACK: float = 3.0
const CAMERA := Rect2(30.0, 40.0, 60.0, 10.0)
const WHOLE_TOWER := Rect2(0.0, 0.0, 120.0, 101.0)

static var _sim: Simulation
static var _perf: Dictionary = {}
static var _steps: Array[float] = []
static var _bad: int = 0


func before() -> void:
	if _sim != null:
		return
	var f: FileAccess = FileAccess.open(ENDGAME_PATH, FileAccess.READ)
	_perf = (JSON.parse_string(f.get_as_text()) as Dictionary).get("perf", {}) as Dictionary
	var model := TowerModel.new(FacilityCatalog.load_from_file(ScaleFixture.CATALOG_PATH))
	_sim = Simulation.new(model, SimConfig.load_from_file(ScaleFixture.SIM_PATH),
			PrestigeConfig.load_from_file(ScaleFixture.PRESTIGE_PATH))
	_bad = ScaleFixture.build(model, _sim)
	for i: int in range((_sim.config.days_per_quarter - 1) * _sim.config.minutes_per_day):  # stay inside quarter 0: the first settlement evicts the fixture
		_sim.step_minute()  # residents move in at the first tenant check; routes are cached by then
	for j: int in range(MEASURE_MINUTES):
		var t0: int = Time.get_ticks_usec()
		_sim.step_minute()
		_steps.append(float(Time.get_ticks_usec() - t0) / 1000.0)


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
