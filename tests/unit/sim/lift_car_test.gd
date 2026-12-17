extends GdUnitTestSuite
## Car state machine in 5-second steps. Story type: Logic (BLOCKING).

const K := LiftEvent.Kind


func _ride(sys: LiftSystem, uid: int, person: int, a: int, b: int) -> void:
	assert_bool(sys.request_ride(person, uid, a, b)).is_true()


func _evs(events: Array[LiftEvent], kind: LiftEvent.Kind) -> Array[LiftEvent]:
	return LiftFixtures.of_kind(events, kind)


func test_single_ride_exact_step_counts() -> void:
	var w: Dictionary = LiftFixtures.world(6)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	_ride(sys, w["uid"] as int, 1, 0, 5)
	LiftFixtures.run(sys, 14)
	var ev: Array[LiftEvent] = sys.drain_events()
	# step 0 dispatch+open, 1 open->loading, 2 boards, 3-4 depart wait (2 steps), close, 5 moves, arrive 5 at step 10
	assert_int(_evs(ev, K.BOARDED)[0].step).is_equal(2)
	assert_int(_evs(ev, K.BOARDED)[0].wait_steps).is_equal(2)
	assert_int(_evs(ev, K.ALIGHTED)[0].step).is_equal(12)
	assert_int(_evs(ev, K.ALIGHTED)[0].ride_steps).is_equal(10)
	assert_int(sh.cars[0].state).is_equal(LiftCar.State.IDLE)
	assert_int(sh.cars[0].floor).is_equal(5)
	assert_bool(sys.has_ride(1)).is_false()


func test_car_only_opens_at_stops() -> void:
	var w: Dictionary = LiftFixtures.world(6)
	var m: TowerModel = w["model"] as TowerModel
	var stops: Array[int] = [0, 5]
	assert_int(m.set_shaft_stops(w["uid"] as int, stops)).is_equal(TowerModel.Result.OK)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	assert_bool(sys.request_ride(1, w["uid"] as int, 0, 3)).is_false()
	_ride(sys, w["uid"] as int, 1, 0, 5)
	var opened: Array[int] = []
	for i: int in range(20):
		sys.step_once()
		if sh.cars[0].state == LiftCar.State.DOORS_OPENING and sh.cars[0].timer == 0:
			opened.append(sh.cars[0].floor)
	assert_array(opened).is_equal([0, 5])


func test_full_car_leaves_without_waiting_and_call_stays() -> void:
	var w: Dictionary = LiftFixtures.world(6)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	for p: int in range(1, 13):
		_ride(sys, w["uid"] as int, p, 0, 5)
	LiftFixtures.run(sys, 7) # boards 2 per step on steps 2..6 -> full at step 6
	assert_int(sh.cars[0].riders.size()).is_equal(10)
	assert_int(sh.cars[0].state).is_equal(LiftCar.State.DOORS_CLOSING)
	assert_bool(sh.has_call(0, 1)).is_true()
	assert_int(sh.queue_length(0)).is_equal(2)
	assert_int(sh.full_skips).is_equal(1)
	LiftFixtures.run(sys, 120)
	assert_int(_evs(sys.drain_events(), K.ALIGHTED).size()).is_equal(12)


func test_depart_wait_zero_and_sixty() -> void:
	for secs: int in [0, 60]:
		var w: Dictionary = LiftFixtures.world(6)
		var sys: LiftSystem = w["sys"] as LiftSystem
		var sh: LiftShaft = w["shaft"] as LiftShaft
		assert_int((w["model"] as TowerModel).set_shaft_depart_wait(w["uid"] as int, secs)).is_equal(TowerModel.Result.OK)
		_ride(sys, w["uid"] as int, 1, 0, 5)
		var closing_step: int = -1
		for i: int in range(40):
			sys.step_once()
			if closing_step < 0 and sh.cars[0].state == LiftCar.State.DOORS_CLOSING:
				closing_step = i
		# boards at step 2; closes when quiet dwell reaches the wait in steps
		assert_int(closing_step).is_equal(2 + maxi(secs / 5, 1))


func test_board_two_and_alight_three_per_step() -> void:
	var w: Dictionary = LiftFixtures.world(6)
	var sys: LiftSystem = w["sys"] as LiftSystem
	for p: int in range(1, 8):
		_ride(sys, w["uid"] as int, p, 0, 5)
	LiftFixtures.run(sys, 40)
	var ev: Array[LiftEvent] = sys.drain_events()
	var board_by_step: Dictionary = {}
	for e: LiftEvent in _evs(ev, K.BOARDED):
		board_by_step[e.step] = int(board_by_step.get(e.step, 0)) + 1
	assert_array(board_by_step.values()).is_equal([2, 2, 2, 1])
	var alight_by_step: Dictionary = {}
	for e2: LiftEvent in _evs(ev, K.ALIGHTED):
		alight_by_step[e2.step] = int(alight_by_step.get(e2.step, 0)) + 1
	assert_array(alight_by_step.values()).is_equal([3, 3, 1])


func test_reverses_at_last_call() -> void:
	var w: Dictionary = LiftFixtures.world(8)
	var sys: LiftSystem = w["sys"] as LiftSystem
	_ride(sys, w["uid"] as int, 1, 0, 3)
	_ride(sys, w["uid"] as int, 2, 5, 0)
	LiftFixtures.run(sys, 60)
	var seq: Array[String] = []
	for e: LiftEvent in sys.drain_events():
		seq.append("%d:%d:%d" % [e.kind, e.uid, e.floor])
	assert_array(seq).is_equal(["0:1:0", "1:1:3", "0:2:5", "1:2:0"])


func test_retiring_car_delivers_riders_then_goes() -> void:
	var w: Dictionary = LiftFixtures.world(8, 2)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	var m: TowerModel = w["model"] as TowerModel
	_ride(sys, w["uid"] as int, 1, 0, 6)
	_ride(sys, w["uid"] as int, 2, 3, 0)
	for i: int in range(60):  # until car 1 has boarded person 2 and is on its way down
		sys.step_once()
		if sh.car(1) != null and sh.car(1).riders.size() == 1:
			break
	assert_int(sh.cars.size()).is_equal(2)
	assert_int(sh.car(1).riders.size()).is_equal(1)
	assert_int(m.set_shaft_cars(w["uid"] as int, 1)).is_equal(TowerModel.Result.OK)
	LiftFixtures.run(sys, 1)
	assert_bool(sh.car(1).retiring).is_true()
	assert_int(sh.car(1).riders.size()).is_equal(1)
	LiftFixtures.run(sys, 60)
	assert_int(sh.cars.size()).is_equal(1)
	assert_int(_evs(sys.drain_events(), K.ALIGHTED).size()).is_equal(2)
