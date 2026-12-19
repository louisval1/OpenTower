extends GdUnitTestSuite
## Same inputs give the same lift state regardless of insertion order or slicing.
## Story type: Logic (BLOCKING).


func _scenario(order: Array[int]) -> Array:
	var w: Dictionary = LiftFixtures.world(12, 3)
	var sys: LiftSystem = w["sys"] as LiftSystem
	sys.seek_minute(365)
	for i: int in order:
		var a: int = (i * 5) % 12
		var b: int = (i * 7 + 3) % 12
		if a == b:
			b = (b + 1) % 12
		sys.request_ride(i, w["uid"] as int, a, b, 365 * 12 + (i % 4) * 3)
	LiftFixtures.run(sys, 200)
	var sig: Array[String] = []
	for e: LiftEvent in sys.drain_events():
		sig.append("%d,%d,%d,%d" % [e.kind, e.uid, e.floor, e.step])
	return [sys.state_hash(), sig]


func test_same_run_twice_gives_same_hash_and_events() -> void:
	var order: Array[int] = []
	for i: int in range(1, 31):
		order.append(i)
	var a: Array = _scenario(order)
	var b: Array = _scenario(order)
	assert_int(a[0] as int).is_equal(b[0] as int)
	assert_array(a[1] as Array).is_equal(b[1] as Array)
	assert_int((a[1] as Array).size()).is_greater(30)


func test_insertion_order_does_not_matter() -> void:
	var fwd: Array[int] = []
	var rev: Array[int] = []
	for i: int in range(1, 31):
		fwd.append(i)
		rev.push_front(i)
	var a: Array = _scenario(fwd)
	var b: Array = _scenario(rev)
	assert_int(a[0] as int).is_equal(b[0] as int)
	assert_array(a[1] as Array).is_equal(b[1] as Array)


func _sim_run(sliced: bool) -> Array:
	var m: TowerModel = SimFixtures.make_tower(9)
	var uid: int = LiftFixtures.place(m, 12, 10)
	var sim: Simulation = SimFixtures.make_sim(m)
	var log: Array[LiftEvent] = []
	sim.lift_event.connect(func(e: LiftEvent) -> void: log.append(e))
	var base: int = sim.clock.minute * 12
	for i: int in range(1, 25):
		sim.lifts.request_ride(i, uid, i % 5, 5 + i % 5, base + i * 7)
	var target: int = sim.clock.minute + 120
	if sliced:
		sim.set_speed(10)
		sim.advance(0.5)
		sim.advance(0.5)
	else:
		for i2: int in range(120):
			sim.step_minute()
	assert_int(sim.clock.minute).is_equal(target)
	var sig: Array[String] = []
	for e: LiftEvent in log:
		sig.append("%d,%d,%d,%d" % [e.kind, e.uid, e.floor, e.step])
	return [sim.lifts.state_hash(), sig, m.funds]


func test_one_minute_steps_equal_ten_x_slices() -> void:
	var a: Array = _sim_run(false)
	var b: Array = _sim_run(true)
	assert_int(a[0] as int).is_equal(b[0] as int)
	assert_array(a[1] as Array).is_equal(b[1] as Array)
	assert_int(a[2] as int).is_equal(b[2] as int)
	assert_int((a[1] as Array).size()).is_greater(24)


func test_planning_estimates_match_spec_examples() -> void:
	var w: Dictionary = LiftFixtures.world(25, 4)
	var sh: LiftShaft = w["shaft"] as LiftShaft
	# 4 cars, 25 stops, floor 5 s, door 5 s: RT/(2N) = 150 s, capped by the idle wait 24*5/3/1.3 + 5
	assert_float(sh.w_est_s()).is_equal_approx(40.0 / 1.3 + 5.0, 0.001)
	assert_float(sh.r_est_s(0, 12)).is_equal(180.0)  # was 170 s: plus one door open/close cycle
	var even: Array[int] = []
	for f: int in range(0, 25, 2):
		even.append(f)
	(w["model"] as TowerModel).set_shaft_stops(w["uid"] as int, even)
	(w["sys"] as LiftSystem).sync()
	assert_float(sh.w_est_s()).is_equal_approx(40.0 / 1.3 + 5.0, 0.001)  # RT/(2N) 90 s, capped
	(w["model"] as TowerModel).set_shaft_cars(w["uid"] as int, 6)
	(w["sys"] as LiftSystem).sync()
	assert_float(sh.w_est_s()).is_equal_approx(40.0 / 1.5 + 5.0, 0.001)  # RT/(2N) 60 s, capped
