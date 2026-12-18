extends GdUnitTestSuite
## Save/load in the middle of a lift trip keeps position, state and clock, and the restored run
## continues exactly like the uninterrupted one. Regression plan batch R2. Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const FLOORS: int = 6
const SHAFT_X: int = 58
const START_MINUTE: int = 1910  ## weekday 07:50, day 1 (tenants move in at the first day check)
const MAX_SEARCH_FRAMES: int = 4000
const FRAME_S: float = 1.0 / 60.0

var _dir: String = ""


func before_test() -> void:
	_dir = "user://test_pace_save_%d" % Time.get_ticks_usec()


func after_test() -> void:
	var d := DirAccess.open(_dir)
	if d != null:
		for f: String in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(_dir)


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


func _sim(m: TowerModel) -> Simulation:
	var sim := UtilityOff.apply(Simulation.new(m, SimConfig.load_from_file(SIM_PATH)))
	sim.sync_with_model()
	while sim.clock.minute < START_MINUTE:
		sim.step_minute()
	sim.set_speed(60)
	return sim


func _session(sim: Simulation, m: TowerModel) -> SaveSession:
	var sys := SaveSystem.new()
	sys.base_dir = _dir
	return SaveSession.new(m, sim, SettingsStore.new(_dir + ".cfg"), sys)


## Runs frames until somebody is riding a lift, then returns true (false when nobody did).
func _run_to_mid_trip(sim: Simulation) -> bool:
	for i: int in range(MAX_SEARCH_FRAMES):
		sim.advance(FRAME_S)
		if sim.lifts.rides_in_flight() > 0:
			for v: PersonView in sim.people_views():
				if v.state == Person.State.LIFT_RIDE:
					return true
	return false


## Ticks run inside the current minute. A finished minute (== ticks_per_minute) must round-trip as is:
## time_minutes() reads it as minute + 1, so people views depend on it.
func _ticks(sim: Simulation) -> int:
	return sim.clock.ticks_done


## Save files write floats at full precision, but Godot's JSON number parser is not correctly rounded and can
## land one ulp off (e.g. 1.7090637709544279 reads back as 1.709063770954428), so floats are compared on a
## 1e-9 grid. Every integer, id, state and order is still compared exactly.
func _canon(v: Variant) -> Variant:
	if v is Dictionary:
		var out: Dictionary = {}
		for k: Variant in (v as Dictionary):
			out[k] = _canon((v as Dictionary)[k])
		return out
	if v is Array:
		var arr: Array = []
		for e: Variant in (v as Array):
			arr.append(_canon(e))
		return arr
	if v is float:
		return snappedf(v as float, 1e-9)
	return v


func _digest(sim: Simulation) -> String:
	var d: Dictionary = sim.to_dict()
	var dig: Dictionary = {"people": d["people"], "lifts": d["lifts"], "minute": sim.clock.minute,
			"ticks_done": _ticks(sim)}
	if d.has("supply_demand"):  # fill_s table, only when utilities stage B supply is on and has data
		dig["supply_demand"] = d["supply_demand"]
	return JSON.stringify(_canon(dig), "", true, true)


func _riders(sim: Simulation) -> Array:
	var out: Array = []
	for v: PersonView in sim.people_views():
		if v.state == Person.State.LIFT_RIDE or v.state == Person.State.LIFT_WAIT:
			out.append([v.uid, int(v.state), snappedf(v.floor_pos, 0.001), v.car_index, v.shaft_uid])
	out.sort()
	return out


func test_mid_trip_save_load_keeps_riders_and_clock() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = _sim(m)
	var ses: SaveSession = _session(sim, m)
	assert_bool(_run_to_mid_trip(sim)).is_true()
	var minute: int = sim.clock.minute
	var ticks: int = _ticks(sim)
	var time: float = sim.clock.time_minutes()
	var riders: Array = _riders(sim)
	var before: String = _digest(sim)
	assert_array(riders).is_not_empty()
	assert_int(ses.save_slot("pace")).is_equal(SaveSystem.Result.OK)
	sim.advance(5.0)  # drift on past the save
	assert_int(ses.load_slot("pace")).is_equal(SaveSystem.Result.OK)
	assert_int(sim.clock.minute).is_equal(minute)
	assert_int(_ticks(sim)).is_equal(ticks)
	assert_float(sim.clock.time_minutes()).is_equal_approx(time, 0.0001)
	assert_array(_riders(sim)).is_equal(riders)
	assert_str(_digest(sim)).is_equal(before)


func test_mid_trip_save_load_continues_like_uninterrupted_run() -> void:
	var m1: TowerModel = _tower()
	var a: Simulation = _sim(m1)
	var ses: SaveSession = _session(a, m1)
	assert_bool(_run_to_mid_trip(a)).is_true()
	assert_int(ses.save_slot("pace")).is_equal(SaveSystem.Result.OK)
	var m2: TowerModel = _tower()
	var b: Simulation = _sim(m2)
	var ses2: SaveSession = _session(b, m2)
	assert_int(ses2.load_slot("pace")).is_equal(SaveSystem.Result.OK)
	for i: int in range(600):
		a.advance(FRAME_S)
		b.advance(FRAME_S)
	assert_int(b.clock.minute).is_equal(a.clock.minute)
	assert_str(_digest(b)).is_equal(_digest(a))
	assert_array(_riders(b)).is_equal(_riders(a))


func test_speed_setting_survives_mid_trip_load() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = _sim(m)
	var ses: SaveSession = _session(sim, m)
	assert_bool(_run_to_mid_trip(sim)).is_true()
	var speed: int = sim.speed()
	assert_int(ses.save_slot("pace")).is_equal(SaveSystem.Result.OK)
	sim.set_speed(1)
	assert_int(ses.load_slot("pace")).is_equal(SaveSystem.Result.OK)
	assert_int(sim.speed()).is_equal(speed)
