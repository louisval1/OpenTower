extends GdUnitTestSuite
## The same morning lift traffic at every shipping speed (1/4/8/16) reaches the same state at the
## same game minute: pace changes how fast the clock runs, never what happens. Regression plan batch R2.
## Story type: Integration (BLOCKING). Compares sim state only, no balance numbers.

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const FLOORS: int = 6
const SHAFT_X: int = 58
const START_MINUTE: int = 1915  ## weekday 07:55, day 1 (tenants move in at the first day check)
const CHECKPOINTS: Array[int] = [1920, 1930, 1940]  ## game minutes compared
const SPEEDS: Array[int] = [1, 4, 8, 16]
const MAX_FRAMES: int = 2000000


func _tower() -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	m.funds = 100000000
	var lo: int = m.catalog.start_lobby_x
	var w: int = m.catalog.start_lobby_width
	for f: int in range(1, FLOORS + 1):
		m.place_many("floor", TowerFixtures.row(lo, f, w))
	assert_int(m.place_shaft("lift", Vector2i(SHAFT_X, 0), FLOORS + 1)).is_equal(TowerModel.Result.OK)
	for f: int in range(1, FLOORS + 1):
		var x: int = lo
		while x < lo + w:
			var ex: TowerModel.Placement = m.placement_at(Vector2i(x, f))
			if ex != null:
				x = ex.cell.x + ex.width
			elif m.place("office", Vector2i(x, f)) == TowerModel.Result.OK:
				x += m.catalog.get_def("office").width
			else:
				x += 1
	return m


## Real-time frame length: 60 fps at every speed, like the running game. A frame must stay under one game
## minute of ticks (speed 16 is 3.84 ticks per frame of 12), so a frame never runs past the checkpoint minute;
## coarser frames (1 s at speed 1 = 14.4 ticks) overshoot the checkpoint and compare different instants.
func _frame_s(_speed: int) -> float:
	return 1.0 / 60.0


func _digest(sim: Simulation) -> String:
	var d: Dictionary = sim.to_dict()
	var dig: Dictionary = {"people": d["people"], "lifts": d["lifts"], "minute": sim.clock.minute}
	if d.has("supply_demand"):  # fill_s table, only when utilities stage B supply is on and has data
		dig["supply_demand"] = d["supply_demand"]
	return JSON.stringify(dig, "", true)


## Runs one speed from START_MINUTE; returns {minute: digest} at the checkpoints plus "rides" (max in flight).
func _run_at(speed: int) -> Dictionary:
	var sim := UtilityOff.apply(Simulation.new(_tower(), SimConfig.load_from_file(SIM_PATH)))
	sim.sync_with_model()
	while sim.clock.minute < START_MINUTE:
		sim.step_minute()
	assert_bool(sim.set_speed(speed)).is_true()
	var out: Dictionary = {"rides": 0}
	var dt: float = _frame_s(speed)
	for cp: int in CHECKPOINTS:
		var frames: int = 0
		while sim.clock.minute < cp and frames < MAX_FRAMES:
			sim.advance(dt)
			frames += 1
			out["rides"] = maxi(out["rides"] as int, sim.lifts.rides_in_flight())
		while sim.clock.ticks_done < sim.clock.ticks_per_minute:  # finish the checkpoint minute
			sim.step_tick()
		out[cp] = _digest(sim)
	return out


func test_all_speeds_reach_identical_state_at_each_checkpoint() -> void:
	var ref: Dictionary = _run_at(SPEEDS[0])
	assert_int(ref["rides"] as int).is_greater(0)  # the lifts really carried people
	for i: int in range(1, SPEEDS.size()):
		var other: Dictionary = _run_at(SPEEDS[i])
		for cp: int in CHECKPOINTS:
			assert_str(other[cp] as String).is_equal(ref[cp] as String)


func test_speeds_in_config_are_the_expected_set() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	for s: int in SPEEDS:
		assert_bool(cfg.speeds.has(s)).is_true()


func test_game_minutes_per_real_second_scale_with_speed() -> void:
	var sim := UtilityOff.apply(Simulation.new(_tower(), SimConfig.load_from_file(SIM_PATH)))
	sim.set_speed(1)
	var base: float = sim.clock.minutes_per_real_second()
	assert_float(base).is_greater(0.0)
	for s: int in SPEEDS:
		sim.set_speed(s)
		assert_float(sim.clock.minutes_per_real_second()).is_equal_approx(base * float(s), 0.000001)
