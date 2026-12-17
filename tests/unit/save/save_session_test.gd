extends GdUnitTestSuite
## SaveSession: save/load determinism against an uninterrupted run, autosave on quarter, settings wiring.
## Story type: Integration (BLOCKING).

var _dir: String = ""


func before_test() -> void:
	_dir = "user://test_session_%d" % Time.get_ticks_usec()


func after_test() -> void:
	var d := DirAccess.open(_dir)
	if d != null:
		for f: String in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(_dir)


func _tower() -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	m.place("office", Vector2i(20, 2))
	m.place("apartment", Vector2i(20, 1))
	return m


func _session(sim: Simulation, model: TowerModel, store: SettingsStore = null) -> SaveSession:
	var sys := SaveSystem.new()
	sys.base_dir = _dir
	return SaveSession.new(model, sim, store if store != null else SettingsStore.new(_dir + ".cfg"), sys)


func _state(model: TowerModel, sim: Simulation) -> String:
	return JSON.stringify({"m": model.to_dict(), "s": sim.to_dict()}, "", true)


func test_save_run_load_run_equals_uninterrupted() -> void:
	var m1: TowerModel = _tower()
	var a: Simulation = SimFixtures.make_sim(m1)
	var ses: SaveSession = _session(a, m1)
	SimFixtures.run_to(a, 1, 400)
	assert_int(ses.save_slot("slot_1")).is_equal(SaveSystem.Result.OK)
	SimFixtures.run(a, 1500)
	var detour: String = _state(m1, a)  # a ran on past the save
	assert_int(ses.load_slot("slot_1")).is_equal(SaveSystem.Result.OK)
	SimFixtures.run(a, 1500)
	var resumed: String = _state(m1, a)

	var m2: TowerModel = _tower()
	var b: Simulation = SimFixtures.make_sim(m2)
	SimFixtures.run_to(b, 1, 400)
	SimFixtures.run(b, 1500)
	assert_str(resumed).is_equal(_state(m2, b))
	assert_str(resumed).is_equal(detour)


func test_load_into_fresh_session_matches() -> void:
	var m1: TowerModel = _tower()
	var a: Simulation = SimFixtures.make_sim(m1)
	var s1: SaveSession = _session(a, m1)
	SimFixtures.run_to(a, 1, 500)
	s1.quick_save()
	SimFixtures.run(a, 800)

	var m2: TowerModel = _tower()
	var b: Simulation = SimFixtures.make_sim(m2)
	var s2: SaveSession = _session(b, m2)
	assert_int(s2.quick_load()).is_equal(SaveSystem.Result.OK)
	SimFixtures.run(b, 800)
	assert_str(_state(m2, b)).is_equal(_state(m1, a))


func test_load_emits_model_changed() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = SimFixtures.make_sim(m)
	var ses: SaveSession = _session(sim, m)
	ses.quick_save()
	var hits: Array[int] = [0]
	m.changed.connect(func() -> void: hits[0] += 1)
	ses.quick_load()
	assert_int(hits[0]).is_greater_equal(1)


func test_summary_date_text_format() -> void:
	assert_str(SaveSession.date_text(0, 460)).is_equal("Day 1, 07:40")
	assert_str(SaveSession.date_text(2, 5)).is_equal("Day 3, 00:05")


func test_autosave_on_quarter_and_interval_setting() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = SimFixtures.make_sim(m)
	var store := SettingsStore.new(_dir + ".cfg")
	var ses: SaveSession = _session(sim, m, store)
	var qmin: int = sim.config.minutes_per_day * sim.config.days_per_quarter
	SimFixtures.run(sim, qmin)
	var rows: Array[Dictionary] = ses.system.list_saves()
	assert_int(rows.size()).is_equal(1)
	assert_str(str(rows[0]["slot_id"])).starts_with("auto_")
	assert_int(int(rows[0]["summary"]["tier"])).is_equal(sim.tier())
	assert_str(str(rows[0]["summary"]["date"])).starts_with("Day ")
	store.set_value("autosave_interval", 0)
	assert_int(ses.system.autosave_interval).is_equal(0)
	SimFixtures.run(sim, qmin)
	assert_int(ses.system.list_saves().size()).is_equal(1)
	store.set_value("autosave_slots", 5)
	assert_int(ses.system.autosave_slots).is_equal(5)


func test_pending_load_slot_is_consumed() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = SimFixtures.make_sim(m)
	var ses: SaveSession = _session(sim, m)
	assert_int(ses.load_pending()).is_equal(-1)
	ses.quick_save()
	SaveSession.pending_load_slot = SaveSession.QUICK_SLOT
	assert_int(ses.load_pending()).is_equal(SaveSystem.Result.OK)
	assert_str(SaveSession.pending_load_slot).is_empty()
