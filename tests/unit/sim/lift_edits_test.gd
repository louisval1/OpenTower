extends GdUnitTestSuite
## Player edits against a running shaft. Story type: Logic (BLOCKING).

const K := LiftEvent.Kind


func test_added_car_appears_idle_at_lowest_stop() -> void:
	var w: Dictionary = LiftFixtures.world(8, 1)
	var m: TowerModel = w["model"] as TowerModel
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	var stops: Array[int] = [2, 4]
	m.set_shaft_stops(w["uid"] as int, stops)
	m.set_shaft_cars(w["uid"] as int, 3)
	sys.step_once()
	assert_int(sh.cars.size()).is_equal(3)
	assert_int(sh.cars[2].floor).is_equal(0) # lowest stop is always the shaft's bottom floor
	assert_int(sh.cars[2].state).is_equal(LiftCar.State.IDLE)
	assert_int(sh.cars[2].idx).is_equal(2)


func test_remove_idle_empty_car_goes_at_once() -> void:
	var w: Dictionary = LiftFixtures.world(8, 3)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	(w["model"] as TowerModel).set_shaft_cars(w["uid"] as int, 2)
	sys.step_once()
	assert_int(sh.cars.size()).is_equal(2)
	assert_int(sh.cars[1].idx).is_equal(1)


func test_remove_stop_replans_queue_and_retargets_riders() -> void:
	var w: Dictionary = LiftFixtures.world(10, 1)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	var m: TowerModel = w["model"] as TowerModel
	sh.cars.clear()
	sys.request_ride(1, w["uid"] as int, 3, 8)
	sys.step_once()
	var rider := LiftCar.Rider.new()
	rider.uid = 77
	rider.dest = 5
	var car := LiftCar.new()
	car.floor = 1
	car.dir = 1
	car.state = LiftCar.State.MOVING
	car.riders.append(rider)
	sh.cars.append(car)
	var stops: Array[int] = [0, 1, 2, 4, 6, 7, 8, 9]
	assert_int(m.set_shaft_stops(w["uid"] as int, stops)).is_equal(TowerModel.Result.OK)
	sys.step_once()
	var ev: Array[LiftEvent] = LiftFixtures.of_kind(sys.drain_events(), K.ABORTED)
	assert_int(ev.size()).is_equal(1)
	assert_int(ev[0].uid).is_equal(1)
	assert_str(ev[0].reason).is_equal("replan")
	assert_int(sh.queue_length(3)).is_equal(0)
	assert_bool(sys.has_ride(1)).is_false()
	assert_int(rider.dest).is_equal(6)


func test_bulldozing_segment_aborts_riders_and_queue() -> void:
	var w: Dictionary = LiftFixtures.world(10, 1)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var m: TowerModel = w["model"] as TowerModel
	sys.request_ride(1, w["uid"] as int, 0, 9)
	sys.request_ride(2, w["uid"] as int, 5, 0)
	sys.request_ride(3, w["uid"] as int, 5, 0, 500)
	LiftFixtures.run(sys, 6)
	assert_int(sys.rides_in_flight()).is_equal(3)
	assert_int(m.bulldoze(Vector2i(13, 4))).is_equal(TowerModel.Result.OK)
	sys.step_once()
	var ev: Array[LiftEvent] = LiftFixtures.of_kind(sys.drain_events(), K.ABORTED)
	assert_int(ev.size()).is_equal(3)
	for e: LiftEvent in ev:
		assert_str(e.reason).is_equal("shaft_removed")
	assert_int(sys.rides_in_flight()).is_equal(0)
	assert_int(sys.shaft(w["uid"] as int).top).is_equal(3)  # the lower part is rebuilt without the riders
	assert_int(sys.shaft_at(Vector2i(13, 7)).top).is_equal(9)  # the upper part is a separate shaft


func test_population_is_conserved_through_run_and_bulldoze() -> void:
	var w: Dictionary = LiftFixtures.world(10, 2)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var m: TowerModel = w["model"] as TowerModel
	var n: int = 40
	for i: int in range(1, n + 1):
		var a: int = (i * 7) % 10
		var b: int = (i * 3 + 1) % 10
		if a == b:
			b = (b + 1) % 10
		assert_bool(sys.request_ride(i, w["uid"] as int, a, b, i * 3)).is_true()
	LiftFixtures.run(sys, 100)
	m.bulldoze(Vector2i(13, 1))
	sys.step_once()
	var seen: Dictionary = {}
	for e: LiftEvent in sys.drain_events():
		if e.kind != K.BOARDED:
			assert_bool(seen.has(e.uid)).is_false()
			seen[e.uid] = true
	assert_int(seen.size()).is_equal(n)
	assert_int(sys.rides_in_flight()).is_equal(0)
