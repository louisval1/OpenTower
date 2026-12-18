extends GdUnitTestSuite
## 25-floor tower (floors 0-24) on the shipping data: one lobby, two office suites (one each side of the shaft) on each of floors 1-24,
## one shaft. Baseline (2 cars, every floor a stop, normal always) against tuned (4 cars, stops on 0 and
## even floors, odd floors by one stair flight, up-peak mornings and down-peak evenings).
## Spec: design/quick-specs/m3-lifts.md section 10. Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const TOP: int = 24
const SHAFT_X: int = 60
const OFFICE_X: int = 30
## Second office column. One office per floor (3 occupants at the shipping density) gave only ~280 boardings in
## three days, below MIN_BOARDINGS; two per floor restores the lift load the tuning contrast needs.
const OFFICE2_X: int = 70
## Two more columns (one worker per office at the two-clock pace: four suites per floor restore the lift load).
const OFFICE3_X: int = 51
const OFFICE4_X: int = 79
const STAIRS_X: int = 45
const DAYS: int = 3  ## three weekdays (the weekend day is index 3 of each quarter)
## Measured on the first green run (see the report): baseline mean wait vs tuned mean wait.
const MAX_WAIT_RATIO: float = 0.6
const MIN_BOARDINGS: int = 500  ## the run must really exercise the lifts


## `tuned` false: 2 cars, all stops. true: 4 cars, even-floor stops, stairs for the odd floors, peak modes.
func _tower(tuned: bool, with_shaft: bool = true) -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	m.funds = 100000000
	for f: int in range(1, TOP + 1):
		m.place_many("floor", TowerFixtures.row(30, f, 60))
	for f: int in range(1, TOP + 1):
		assert_int(m.place("office", Vector2i(OFFICE_X, f))).is_equal(TowerModel.Result.OK)
		assert_int(m.place("office", Vector2i(OFFICE2_X, f))).is_equal(TowerModel.Result.OK)
		assert_int(m.place("office", Vector2i(OFFICE3_X, f))).is_equal(TowerModel.Result.OK)
		assert_int(m.place("office", Vector2i(OFFICE4_X, f))).is_equal(TowerModel.Result.OK)
	if not with_shaft:
		return m
	assert_int(m.place_shaft("lift", Vector2i(SHAFT_X, 0), TOP + 1)).is_equal(TowerModel.Result.OK)
	var uid: int = m.placement_at(Vector2i(SHAFT_X, 0)).uid
	if not tuned:
		assert_int(m.set_shaft_cars(uid, 2)).is_equal(TowerModel.Result.OK)
		return m
	assert_int(m.set_shaft_cars(uid, 4)).is_equal(TowerModel.Result.OK)
	var stops: Array[int] = []
	for f: int in range(0, TOP + 1, 2):
		stops.append(f)
	assert_int(m.set_shaft_stops(uid, stops)).is_equal(TowerModel.Result.OK)
	assert_int(m.set_shaft_mode(uid, "weekday_morning", "up_peak")).is_equal(TowerModel.Result.OK)
	assert_int(m.set_shaft_mode(uid, "weekday_evening", "down_peak")).is_equal(TowerModel.Result.OK)
	for f: int in range(1, TOP + 1, 2):
		assert_int(m.place("stairs", Vector2i(STAIRS_X, f - 1))).is_equal(TowerModel.Result.OK)
	return m


func _run(m: TowerModel) -> Simulation:
	var sim := UtilityOff.apply(Simulation.new(m, SimConfig.load_from_file(SIM_PATH)))
	var minutes: int = DAYS * 1440 - 360
	for i: int in range(minutes):
		sim.step_minute()
	return sim


## {mean_wait_s, boardings, gave_up, hash, worst_level}
func _stats(sim: Simulation) -> Dictionary:
	var steps: int = 0
	var boardings: int = 0
	var gave_up: int = 0
	for uid: int in sim.lifts.shaft_uids():
		var sh: LiftShaft = sim.lifts.shaft(uid)
		steps += sh.wait_steps_total
		boardings += sh.boardings
		gave_up += sh.gave_up
	var step_s: int = sim.config.lifts.step_seconds
	return {"mean_wait_s": float(steps * step_s) / maxf(1.0, float(boardings)), "boardings": boardings,
			"gave_up": gave_up, "hash": sim.lifts.state_hash(), "pop": sim.population()}


func test_tuned_shaft_cuts_mean_lift_wait_clearly() -> void:
	var base: Simulation = _run(_tower(false))
	var tuned: Simulation = _run(_tower(true))
	var b: Dictionary = _stats(base)
	var t: Dictionary = _stats(tuned)
	print("LIFT_TUNING baseline=%s tuned=%s ratio=%.3f" % [b, t, float(t.mean_wait_s) / float(b.mean_wait_s)])
	assert_int(b.boardings).is_greater(MIN_BOARDINGS)
	assert_int(t.boardings).is_greater(MIN_BOARDINGS)
	assert_float(t.mean_wait_s).is_less_equal(MAX_WAIT_RATIO * float(b.mean_wait_s))
	assert_int(t.gave_up).is_less_equal(b.gave_up)


func test_same_seed_twice_gives_identical_lift_state() -> void:
	var a: Dictionary = _stats(_run(_tower(true)))
	var b: Dictionary = _stats(_run(_tower(true)))
	assert_int(a.hash).is_equal(b.hash)
	assert_float(a.mean_wait_s).is_equal(b.mean_wait_s)
	assert_int(a.boardings).is_equal(b.boardings)


func test_every_office_is_reachable_only_with_the_shaft() -> void:
	var with_lift: Simulation = _run(_tower(false))
	var control: Simulation = _run(_tower(false, false))
	assert_int(with_lift.population()).is_equal(_expected_pop())
	assert_int(control.population()).is_less(_expected_pop())


## 24 floors x 4 offices x the catalog's office occupants (never a hardcoded head count).
func _expected_pop() -> int:
	var root: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	for d: Dictionary in root["facilities"]:
		if d["id"] == "office":
			return TOP * 4 * int(d["sim"]["occupants"])
	return -1
