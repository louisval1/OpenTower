extends GdUnitTestSuite
## IncrementalJson, time-sliced autosave, deferred SaveSession autosave, and frame-budgeted sim stepping.
## Story type: Logic (BLOCKING).

var _dir: String = ""


func before_test() -> void:
	_dir = "user://test_incr_%d" % Time.get_ticks_usec()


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


func _state(model: TowerModel, sim: Simulation) -> String:
	return JSON.stringify({"m": model.to_dict(), "s": sim.to_dict()}, "", true)


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_incremental_json_matches_stringify() -> void:
	var big: Array = []
	for i: int in 200:
		big.append({"id": i, "name": "n\"%d\n" % i, "pos": [i, i * 0.5, -i], "flags": {"b": true, "a": null}, "e": [], "d": {}})
	var value: Dictionary = {"z": big, "a": {"k": [1, 2, 3], "s": "x"}, "n": 1.5, "t": "é\\"}
	var out: Array[String] = []
	var j := IncrementalJson.new(value, func(s: String) -> void: out.append(s))
	var calls: int = 0
	while not j.step(0):
		calls += 1
	assert_int(calls).is_greater(1)
	assert_str("".join(out)).is_equal(JSON.stringify(value, "", true, true))


func test_floats_survive_save_text_bit_identical() -> void:
	var tricky: Array = [0.1 + 0.2, 79.5806666666665, 8.0 / 13.0, 1.0e20, 5.0, -1.0 / 3.0]
	var out: Array[String] = []
	var j := IncrementalJson.new({"f": tricky}, func(s: String) -> void: out.append(s))
	while not j.step(0):
		pass
	var back: Array = (JSON.parse_string("".join(out)) as Dictionary)["f"]
	for i: int in range(tricky.size()):
		assert_float(back[i]).is_equal(tricky[i])
		assert_bool(float(back[i]) == float(tricky[i])).is_true()


func test_deferred_autosave_file_equals_sync_and_loads() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run(sim, 600)
	var sys := SaveSystem.new()
	sys.base_dir = _dir
	sys.time_provider = func() -> int: return 5000
	var ses := SaveSession.new(m, sim, SettingsStore.new(_dir + ".cfg"), sys)
	assert_int(sys.autosave()).is_equal(SaveSystem.Result.OK)
	var sync_text: String = _read(_dir + "/auto_1.json")
	sys.autosave_slots = 1
	DirAccess.remove_absolute(_dir + "/auto_1.json")
	var job: SaveSystem.SaveJob = sys.begin_autosave_job()
	assert_object(job).is_not_null()
	var steps: int = 0
	while not job.step(0):
		steps += 1
	assert_int(job.result).is_equal(SaveSystem.Result.OK)
	assert_int(steps).is_greater(0)
	assert_str(_read(_dir + "/auto_1.json")).is_equal(sync_text)
	assert_bool(FileAccess.file_exists(_dir + "/auto_1.json.tmp")).is_false()
	# The sync-format (old) file loads and restores identical state.
	var before: String = _state(m, sim)
	var m2: TowerModel = _tower()
	var sim2: Simulation = SimFixtures.make_sim(m2)
	var ses2 := SaveSession.new(m2, sim2, SettingsStore.new(_dir + "2.cfg"), SaveSystem.new())
	ses2.system.base_dir = _dir
	assert_int(ses2.load_slot("auto_1")).is_equal(SaveSystem.Result.OK)
	assert_str(_state(m2, sim2)).is_equal(before)
	assert_object(ses).is_not_null()


func test_deferred_session_autosave_and_flush() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = SimFixtures.make_sim(m)
	var sys := SaveSystem.new()
	sys.base_dir = _dir
	var ses := SaveSession.new(m, sim, SettingsStore.new(_dir + ".cfg"), sys)
	ses.deferred_autosave = true
	var kinds: Array[String] = []
	ses.finished.connect(func(k: String, _r: int) -> void: kinds.append(k))
	var qmin: int = sim.config.minutes_per_day * sim.config.days_per_quarter
	SimFixtures.run(sim, qmin)
	assert_int(sys.list_saves().size()).is_equal(0)  # nothing written inside the settlement step
	ses.flush()  # as on quit
	assert_array(kinds).is_equal(["autosave"])
	assert_int(sys.list_saves().size()).is_equal(1)
	ses.flush()  # idempotent
	assert_array(kinds).is_equal(["autosave"])


func test_frame_budget_does_not_change_results() -> void:
	var a: Simulation = SimFixtures.make_sim(_tower())
	var b: Simulation = SimFixtures.make_sim(_tower())
	b.frame_budget_ms = 0.001  # always exhausted: one step per advance() call
	var minutes: int = a.config.minutes_per_day * 2
	for i: int in minutes:
		a.step_minute()
	b.clock.set_speed(10)
	var guard: int = 0
	while b.clock.minute < a.clock.minute and guard < minutes * 2:
		var n: int = b.advance(1.0)  # 120 due steps, budget allows 1
		assert_int(n).is_equal(1)
		guard += 1
	assert_int(b.clock.minute).is_equal(a.clock.minute)
	var da: Dictionary = a.to_dict()
	var db: Dictionary = b.to_dict()
	var fresh := SimClock.new(b.config)
	fresh.ticks_per_minute = b.clock.ticks_per_minute  # Simulation sets this before a load; ticks_done is range-checked against it
	assert_bool(fresh.load_dict(db["clock"])).is_true()  # backlog must stay loadable
	assert_int(fresh.ticks_done).is_equal(b.clock.ticks_done)
	da.erase("clock")
	db.erase("clock")
	assert_str(JSON.stringify(da, "", true)).is_equal(JSON.stringify(db, "", true))
