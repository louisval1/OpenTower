extends GdUnitTestSuite
## Two-clock pace R2: the lift engine at step_seconds 5 (12 ticks per game minute) with the spec's target
## pace numbers (G = 288: floor 48 s, door 76.8 s, board 19.2 s, depart wait 192 s).
## Story type: Logic (BLOCKING). Fixtures only; legacy data is covered by the existing lift suites.


func _paced_dict(cap: int = 13) -> Dictionary:
	var d: Dictionary = SimFixtures.config_dict()
	(d["time"] as Dictionary)["real_seconds_per_day"] = 1200
	(d["time"] as Dictionary)["default_speed"] = 4
	d["pace"] = {"active": true, "walk_cells_per_s": 18.75, "climb_s": 1.0, "escalator_climb_s": 1.0 / 3.0,
			"lift_floor_s": 1.0 / 6.0, "lift_express_floor_s": 0.053333333333, "door_s": 0.26666666667,
			"board_s": 1.0 / 15.0, "depart_wait_s": 2.0 / 3.0, "depart_wait_peak_s": 4.0 / 3.0}
	(d["lifts"] as Dictionary)["step_seconds"] = 5
	(d["lifts"] as Dictionary)["car_capacity"] = cap
	return d


## {model, sys, uid, shaft} with one local shaft of `floors` floors under the paced config.
func _world(floors: int) -> Dictionary:
	var m: TowerModel = SimFixtures.make_tower(maxi(floors - 1, 1), 1000000000)
	var uid: int = LiftFixtures.place(m, LiftFixtures.SHAFT_X, floors)
	var sys := LiftSystem.new(m, SimConfig.from_dict(_paced_dict()))
	return {"model": m, "sys": sys, "uid": uid, "shaft": sys.shaft(uid)}


func test_config_ticks_and_rates() -> void:
	var cfg: LiftConfig = SimConfig.from_dict(_paced_dict()).lifts
	assert_int(cfg.step_seconds).is_equal(5)
	assert_int(cfg.steps_per_minute()).is_equal(12)
	assert_int(cfg.door_steps).is_equal(15)  # 76.8 s / 5 = 15.36 -> 15, not ceil 16
	assert_int(cfg.floor_steps).is_equal(10)
	assert_int(cfg.board_milli).is_equal(260)  # 1000 * 5 / 19.2
	assert_int(cfg.seconds_to_ticks(cfg.default_depart_wait_s)).is_equal(38)  # 192 s
	assert_int(cfg.seconds_to_ticks(cfg.peak_depart_wait_s)).is_equal(77)  # 384 s


func test_progress_per_tick_is_a_tenth_of_a_floor() -> void:
	var w: Dictionary = _world(10)
	assert_int((w["shaft"] as LiftShaft).progress_per_tick()).is_equal(104)  # 1000 * 5 / 48


func test_legacy_config_keeps_whole_person_boarding() -> void:
	var legacy: LiftConfig = SimConfig.from_dict(SimFixtures.config_dict()).lifts
	assert_int(legacy.board_milli).is_equal(legacy.board_per_step * 1000)
	assert_int(legacy.alight_milli).is_equal(legacy.alight_per_step * 1000)


## Runs a 0 -> `top` ride for one rider. Returns {moving: ticks MOVING, positions: float per tick, events}.
func _ride(top: int) -> Dictionary:
	var w: Dictionary = _world(top + 1)
	var sys: LiftSystem = w["sys"]
	var sh: LiftShaft = w["shaft"]
	assert_bool(sys.request_ride(1, w["uid"], 0, top, 2)).is_true()
	var car: LiftCar = sh.cars[0]
	var moving: int = 0
	var open_ticks: int = 0
	var pos: Array[float] = []
	var pos_end: Array[float] = []
	var states: Array[int] = []
	var done: bool = false
	for i: int in range(1200):
		sys.step_once()
		states.append(int(car.state))
		if car.state == LiftCar.State.MOVING:
			moving += 1
			pos.append(sys.car_floor_pos(car, 0.0))
			pos_end.append(sys.car_floor_pos(car, 1.0))
		elif car.state == LiftCar.State.DOORS_OPENING and car.floor == top:
			open_ticks += 1
		for e: LiftEvent in sys.drain_events():
			if e.kind == LiftEvent.Kind.ALIGHTED:
				done = true
		if done:
			break
	assert_bool(done).is_true()
	return {"moving": moving, "pos": pos, "pos_end": pos_end, "open": open_ticks}


func test_full_height_local_trip_takes_1392_game_seconds() -> void:
	var r: Dictionary = _ride(29)  # the longest local shaft is 30 floors: 29 floor-to-floor moves
	# 29 floors * 48 s = 1392 s = 278.4 ticks of 5 s (+-1 tick); 30 floors would be 1440 s = 288 ticks.
	assert_int(r["moving"]).is_between(277, 280)
	assert_int(r["open"]).is_equal(15)  # doors: 15 ticks = 75 s


func test_car_never_teleports_between_ticks() -> void:
	var r: Dictionary = _ride(29)
	var pos: Array = r["pos"]
	var pos_end: Array = r["pos_end"]
	for i: int in range(1, pos.size()):
		var step: float = float(pos[i]) - float(pos[i - 1])
		assert_float(step).is_greater(0.0)
		assert_float(step).is_less_equal(0.105)  # ~0.104 floor per 5 s tick
		# Drawing interpolates: the end of tick i-1 is the start of tick i.
		assert_float(float(pos_end[i - 1])).is_equal_approx(float(pos[i]), 0.0001)


func test_boarding_rate_is_not_four_times_too_fast() -> void:
	var w: Dictionary = _world(10)
	var sys: LiftSystem = w["sys"]
	for i: int in range(13):
		assert_bool(sys.request_ride(i + 1, w["uid"], 0, 5, 2)).is_true()
	var steps: Array[int] = []
	for t: int in range(200):
		sys.step_once()
		for e: LiftEvent in sys.drain_events():
			if e.kind == LiftEvent.Kind.BOARDED:
				steps.append(e.step)
	assert_int(steps.size()).is_equal(13)
	# 13 boardings at 19.2 s each = 250 s = 50 ticks from doors open; first lands on tick 4, last on tick 50.
	var span: int = steps[12] - steps[0]
	assert_int(span).is_between(45, 47)
	# No tick boards more than one person.
	for k: int in range(1, steps.size()):
		assert_int(steps[k] - steps[k - 1]).is_greater_equal(3)


func test_car_board_progress_saves() -> void:
	var car := LiftCar.new()
	car.board_progress = 520
	var copy := LiftCar.new()
	assert_bool(copy.load_dict(car.to_dict())).is_true()
	assert_int(copy.board_progress).is_equal(520)
	var d: Dictionary = car.to_dict()
	d.erase("board_progress")  # older saves
	assert_bool(copy.load_dict(d)).is_true()
	assert_int(copy.board_progress).is_equal(0)


func _sim() -> Simulation:
	var m: TowerModel = SimFixtures.make_tower(9)
	var uid: int = LiftFixtures.place(m, LiftFixtures.SHAFT_X, 10)
	var sim: Simulation = Simulation.new(m, SimConfig.from_dict(_paced_dict()))
	var base: int = (sim.clock.minute + 1) * sim.lifts.cfg.steps_per_minute()
	for i: int in range(1, 25):
		sim.lifts.request_ride(i, uid, i % 5, 5 + i % 5, base + i * 7)
	return sim


func _signature(sim: Simulation) -> String:
	var d: Dictionary = sim.to_dict()
	d.erase("clock")
	return "%d|%d|%s" % [sim.lifts.state_hash(), sim.lifts.next_step(), JSON.stringify(d, "", true)]


func _run(total: float, slices: int) -> Simulation:
	var sim: Simulation = _sim()
	sim.set_speed(1)
	for i: int in range(slices):
		sim.advance(total / float(slices))
	return sim


func test_clock_derives_twelve_ticks_per_minute_and_slices_deterministically() -> void:
	var a: Simulation = _run(8.0, 512)
	var b: Simulation = _run(8.0, 1)
	assert_int(a.clock.ticks_per_minute).is_equal(12)
	assert_int(a.clock.minute).is_equal(b.clock.minute)
	assert_int(a.clock.ticks_done).is_equal(b.clock.ticks_done)
	assert_str(_signature(a)).is_equal(_signature(b))
	var c: Simulation = _sim()
	var d: Simulation = _sim()
	for i: int in range(10):
		c.step_minute()
		for k: int in range(12):
			d.step_tick()
	assert_str(_signature(c)).is_equal(_signature(d))
