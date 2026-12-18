extends GdUnitTestSuite
## Utilities Stage B determinism (spec s6 test 6): with supply on, the same seed gives the same fill_s table
## at 1x and 16x pace across a midnight update, and after a save/load. Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const FLOORS: int = 4
const SHAFT_X: int = 58
const START_MINUTE: int = 1440 + 1380  ## day 2 23:00
const END_MINUTE: int = 1440 * 2 + 30  ## 00:30 after the midnight update
var _dir: String = ""


func before_test() -> void:
	_dir = "user://test_supply_det_%d" % Time.get_ticks_usec()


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
	return sim


func _table(sim: Simulation) -> String:
	return JSON.stringify(sim.supply.to_dict(), "", true)


func _run_to(sim: Simulation, speed: int, minute: int) -> void:
	assert_bool(sim.set_speed(speed)).is_true()
	while sim.clock.minute < minute:
		sim.advance(1.0 / 60.0)
	while sim.clock.ticks_done < sim.clock.ticks_per_minute:
		sim.step_tick()


func test_fill_table_identical_at_1x_and_16x() -> void:
	var a: Simulation = _sim(_tower())
	var b: Simulation = _sim(_tower())
	assert_object(a.supply).is_not_null()
	_run_to(a, 1, END_MINUTE)
	_run_to(b, 16, END_MINUTE)
	assert_bool(a.supply.is_empty()).is_false()
	assert_str(_table(b)).is_equal(_table(a))


func test_fill_table_survives_save_load() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = _sim(m)
	_run_to(sim, 16, END_MINUTE)
	var before: String = _table(sim)
	var sys := SaveSystem.new()
	sys.base_dir = _dir
	var ses := SaveSession.new(m, sim, SettingsStore.new(_dir + ".cfg"), sys)
	assert_int(ses.save_slot("sup")).is_equal(SaveSystem.Result.OK)
	var m2: TowerModel = _tower()
	var sim2: Simulation = _sim(m2)
	var ses2 := SaveSession.new(m2, sim2, SettingsStore.new(_dir + ".cfg"), sys)
	assert_int(ses2.load_slot("sup")).is_equal(SaveSystem.Result.OK)
	assert_str(_table(sim2)).is_equal(before)
