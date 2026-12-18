extends GdUnitTestSuite
## A person walks to the shaft, waits, rides and walks on, end to end through the Simulation.
## Story type: Integration (BLOCKING).

const R := TowerModel.Result
const SHAFT_X: int = 12


## 8-floor tower, one shaft over floors 0-7, one office (6 workers) on floor 6 at x = 30.
func _sim(cars: int = 1, overrides: Dictionary = {}) -> Simulation:
	var m: TowerModel = SimFixtures.make_tower(8)
	var uid: int = LiftFixtures.place(m, SHAFT_X, 8)
	if cars > 1:
		assert_int(m.set_shaft_cars(uid, cars)).is_equal(R.OK)
	var sim: Simulation = SimFixtures.make_sim(m, overrides)
	# Built at day 1 06:00 so the tests observe the first move-in morning (arrivals 08:00-09:00).
	SimFixtures.run_to(sim, 1, 360)
	assert_int(m.place("office", Vector2i(30, 6))).is_equal(R.OK)
	return sim


## Runs day 1 from 06:00 to 10:00 (workers move in at 06:00 and arrive between 08:00 and 09:00).
func _morning(sim: Simulation) -> void:
	SimFixtures.run_to(sim, 1, 360)
	SimFixtures.run(sim, 240)


## Runs the same morning one tick at a time, calling `on_minute` after each tick (the render clock is
## continuous, so a sub-minute wait is only seen when sampling inside the minute).
func _watch(sim: Simulation, on_minute: Callable) -> void:
	SimFixtures.run_to(sim, 1, 360)
	for i: int in range(240 * sim.clock.ticks_per_minute):
		sim.step_tick()
		on_minute.call()


func _office_state(sim: Simulation) -> FacilityState:
	return sim.facility_state(sim.model.placement_at(Vector2i(30, 6)).uid)


func test_workers_reach_floor_6_by_lift_and_get_stressed_by_waiting() -> void:
	var sim: Simulation = _sim(1)
	var seen: Dictionary = {}
	var boarded: Array[int] = []
	sim.lift_event.connect(func(e: LiftEvent) -> void:
		if e.kind == LiftEvent.Kind.BOARDED:
			boarded.append(e.uid))
	_watch(sim, func() -> void:
		for v: PersonView in sim.people_views():
			seen[v.state] = true
			if v.state == Person.State.LIFT_RIDE:
				# a ride that ended exactly on this minute boundary has no car any more (-1)
				if sim.lifts.rides_in_flight() > 0:
					assert_int(v.car_index).is_greater_equal(0)
				assert_float(v.x).is_equal(SHAFT_X + 2.0))
	assert_int(sim.population()).is_equal(6)
	assert_bool(seen.has(Person.State.LIFT_WAIT)).is_true()
	assert_bool(seen.has(Person.State.LIFT_RIDE)).is_true()
	var fs: FacilityState = _office_state(sim)
	assert_int(fs.completed).is_equal(6)
	assert_int(fs.failed_trips).is_equal(0)
	assert_int(boarded.size()).is_equal(6)
	assert_float(fs.wait_minutes).is_greater(0.0)
	for uid: int in sim.person_ids():
		var p: Person = sim.person(uid)
		assert_object(p.trip).is_null()
		assert_object(p.run).is_null()
		assert_int(p.loc).is_equal(Person.Loc.HOME)
		assert_float(p.stress).is_greater(0.0)
	assert_int(sim.lifts.rides_in_flight()).is_equal(0)


func test_rider_sits_in_the_car_at_its_floor() -> void:
	var sim: Simulation = _sim(1)
	var top: Dictionary = {"max": 0.0}
	_watch(sim, func() -> void:
		for v: PersonView in sim.people_views():
			if v.state == Person.State.LIFT_RIDE:
				top["max"] = maxf(top["max"] as float, v.floor_pos))
	# sampled once a minute, so the car is seen near, not necessarily at, the top
	assert_float(top["max"] as float).is_between(5.0, 6.0)


func test_overlay_wait_is_recorded_at_the_lobby() -> void:
	var sim: Simulation = _sim(1)
	SimFixtures.run_to(sim, 1, 540)  # inside the rush: boardings are within the last hour
	assert_float(sim.lift_avg_wait_s(0)).is_greater_equal(0.0)
	assert_int(sim.lift_overlay_level(0)).is_not_equal(LiftSystem.Level.GREY)
	assert_int(sim.lift_overlay_level(3)).is_equal(LiftSystem.Level.GREY)


func test_giving_up_fails_the_trip_with_the_flat_penalty() -> void:
	# one minute patience, one slot per car and slow floors: riders queued behind others give up
	var sim: Simulation = _sim(1, {"lifts": {"lift_giveup_minutes": 1, "car_capacity": 1, "floor_steps": 3}})
	_morning(sim)
	var fs: FacilityState = _office_state(sim)
	assert_int(fs.failed_trips).is_greater(0)
	for uid: int in sim.person_ids():
		assert_object(sim.person(uid).trip).is_null()
	assert_int(sim.lifts.rides_in_flight()).is_equal(0)


func test_bulldozing_the_shaft_mid_wait_aborts_the_trip() -> void:
	var sim: Simulation = _sim(1)
	var found: int = 0
	SimFixtures.run_to(sim, 1, 360)
	for i: int in range(240):
		SimFixtures.run(sim, 1)
		for v: PersonView in sim.people_views():
			if v.state == Person.State.LIFT_WAIT or v.state == Person.State.LIFT_RIDE:
				found = v.uid
		if found != 0:
			break
	assert_int(found).is_not_equal(0)
	assert_int(sim.model.bulldoze(Vector2i(SHAFT_X, 3))).is_equal(R.OK)
	for i: int in range(5):
		sim.step_minute()
	assert_object(sim.person(found).trip).is_null()
	assert_int(sim.lifts.rides_in_flight()).is_equal(0)
	assert_int(_office_state(sim).failed_trips).is_greater(0)


func test_same_result_twice_and_with_other_step_slicing() -> void:
	var a: Simulation = _sim(2)
	var b: Simulation = _sim(2)
	SimFixtures.run_to(a, 1, 600)
	SimFixtures.run_to(b, 1, 360)
	b.set_speed(10)
	var guard: int = 0
	while b.clock.minute < a.clock.minute and guard < 10000:
		b.advance(0.05)
		guard += 1
	assert_int(b.lifts.state_hash()).is_equal(a.lifts.state_hash())
	assert_int(b.model.funds).is_equal(a.model.funds)
