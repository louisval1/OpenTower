extends GdUnitTestSuite
## Tick engine (R1): results depend only on the tick sequence, not on how real time is sliced.
## Story type: Logic (BLOCKING).


## Builds a sim with one lift shaft and a batch of ride requests spread over the first minutes.
func _sim() -> Simulation:
	var m: TowerModel = SimFixtures.make_tower(9)
	var uid: int = LiftFixtures.place(m, 12, 10)
	var sim: Simulation = SimFixtures.make_sim(m)
	var base: int = (sim.clock.minute + 1) * sim.lifts.cfg.steps_per_minute()
	for i: int in range(1, 25):
		sim.lifts.request_ride(i, uid, i % 5, 5 + i % 5, base + i * 7)
	return sim


func _signature(sim: Simulation) -> String:
	var d: Dictionary = sim.to_dict()
	d.erase("clock")
	return "%d|%d|%s" % [sim.lifts.state_hash(), sim.lifts.next_step(), JSON.stringify(d, "", true)]


## Advances `total` real seconds as `slices` equal deltas (exactly representable fractions of a second).
func _run(speed: int, total: float, slices: int) -> Simulation:
	var sim: Simulation = _sim()
	sim.set_speed(speed)
	var delta: float = total / float(slices)
	for i: int in range(slices):
		sim.advance(delta)
	return sim


func test_many_small_deltas_equal_one_big_delta_at_1x() -> void:
	var a: Simulation = _run(1, 16.0, 1024)  # 1/64 s frames
	var b: Simulation = _run(1, 16.0, 1)
	assert_int(a.clock.minute).is_equal(b.clock.minute)
	assert_int(a.clock.ticks_done).is_equal(b.clock.ticks_done)
	assert_str(_signature(a)).is_equal(_signature(b))


func test_many_small_deltas_equal_one_big_delta_at_old_fastest_speed() -> void:
	var a: Simulation = _run(10, 1.0, 64)
	var b: Simulation = _run(10, 1.0, 1)
	assert_int(a.clock.minute).is_equal(b.clock.minute)
	assert_str(_signature(a)).is_equal(_signature(b))


func test_ticks_and_step_minute_agree() -> void:
	var a: Simulation = _sim()
	var b: Simulation = _sim()
	for i: int in range(30):
		a.step_minute()
		for k: int in range(b.lifts.cfg.steps_per_minute()):
			b.step_tick()
	assert_str(_signature(a)).is_equal(_signature(b))
	assert_int(a.clock.minute).is_equal(b.clock.minute)


func test_transfer_join_lands_in_the_same_minute() -> void:
	var m: TowerModel = SimFixtures.make_tower(9)
	var uid: int = LiftFixtures.place(m, 12, 10)
	var sim: Simulation = SimFixtures.make_sim(m)
	var spm: int = sim.lifts.cfg.steps_per_minute()
	var joined: Array[int] = []
	sim.lift_event.connect(func(e: LiftEvent) -> void:
		if e.kind == LiftEvent.Kind.BOARDED:
			joined.append(e.step))
	sim.step_tick()  # opens minute M, tick 0 done
	var minute: int = sim.clock.minute
	for i: int in range(3):
		sim.step_tick()
	# A join due at tick 6 of this minute is still in the future (the lag is gone).
	assert_bool(sim.lifts.request_ride(1, uid, 0, 4, minute * spm + 6)).is_true()
	while sim.clock.ticks_done < spm:
		sim.step_tick()
	assert_array(joined).is_not_empty()
	assert_int(joined[0] / spm).is_equal(minute)
	assert_int(joined[0]).is_greater_equal(minute * spm + 6)
