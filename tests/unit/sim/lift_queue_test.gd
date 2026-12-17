extends GdUnitTestSuite
## Hall queues: FIFO, directions, give-up, calls. Story type: Logic (BLOCKING).

const K := LiftEvent.Kind


func test_fifo_order_of_boarding() -> void:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	for p: int in [13, 11, 12, 10]:
		sys.request_ride(p, w["uid"] as int, 0, 5)
	LiftFixtures.run(sys, 10)
	var order: Array[int] = []
	for e: LiftEvent in LiftFixtures.of_kind(sys.drain_events(), K.BOARDED):
		order.append(e.uid)
	assert_array(order).is_equal([10, 11, 12, 13]) # same step: ascending uid, then arrival order


func test_fifo_by_join_step() -> void:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	sys.request_ride(1, w["uid"] as int, 0, 5, 3)
	sys.request_ride(2, w["uid"] as int, 0, 5, 2)
	LiftFixtures.run(sys, 12)
	var order: Array[int] = []
	for e: LiftEvent in LiftFixtures.of_kind(sys.drain_events(), K.BOARDED):
		order.append(e.uid)
	assert_array(order).is_equal([2, 1])


func test_opposite_directions_use_separate_queues() -> void:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sh.cars.clear()
	sys.request_ride(1, w["uid"] as int, 3, 8)
	sys.request_ride(2, w["uid"] as int, 3, 0)
	sys.request_ride(3, w["uid"] as int, 3, 0)
	sys.step_once()
	assert_int(sh.queue_length(3, 1)).is_equal(1)
	assert_int(sh.queue_length(3, -1)).is_equal(2)
	assert_int(sys.queue_length(w["uid"] as int, 3)).is_equal(3)
	assert_bool(sh.has_call(3, 1)).is_true()
	assert_bool(sh.has_call(3, -1)).is_true()


func test_give_up_after_thirty_minutes_and_call_disappears() -> void:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sh.cars.clear()
	sys.request_ride(1, w["uid"] as int, 4, 0)
	LiftFixtures.run(sys, 361) # steps 0..360: waited exactly 360 steps, not more
	assert_int(sh.queue_length(4)).is_equal(1)
	assert_int(sys.drain_events().size()).is_equal(0)
	LiftFixtures.run(sys, 1)
	var ev: Array[LiftEvent] = LiftFixtures.of_kind(sys.drain_events(), K.GAVE_UP)
	assert_int(ev.size()).is_equal(1)
	assert_int(ev[0].step).is_equal(361)
	assert_int(sh.gave_up).is_equal(1)
	assert_bool(sh.has_call(4, -1)).is_false()
	assert_bool(sys.has_ride(1)).is_false()


func test_tombstone_skips_cancelled_person_and_call_follows_queue() -> void:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sh.cars.clear()
	for p: int in [1, 2, 3]:
		sys.request_ride(p, w["uid"] as int, 2, 6)
	sys.step_once()
	assert_bool(sys.cancel_ride(2)).is_true()
	assert_int(sh.queue_length(2)).is_equal(2)
	assert_bool(sys.cancel_ride(1)).is_true()
	assert_bool(sys.cancel_ride(3)).is_true()
	assert_bool(sh.has_call(2, 1)).is_false()
	assert_int(sys.rides_in_flight()).is_equal(0)


func test_cancelled_person_never_boards() -> void:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	for p: int in [1, 2, 3]:
		sys.request_ride(p, w["uid"] as int, 0, 6)
	sys.step_once()
	sys.cancel_ride(2)
	LiftFixtures.run(sys, 30)
	var order: Array[int] = []
	for e: LiftEvent in LiftFixtures.of_kind(sys.drain_events(), K.BOARDED):
		order.append(e.uid)
	assert_array(order).is_equal([1, 3])


func test_draw_cap_does_not_change_logic() -> void:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sh.cars.clear()
	for p: int in range(1, 21):
		sys.request_ride(p, w["uid"] as int, 0, 5)
	sys.step_once()
	assert_int(sys.cfg.queue_draw_max).is_equal(12)
	assert_int(sh.queue_length(0)).is_equal(20)
