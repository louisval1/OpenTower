extends GdUnitTestSuite
## Up-peak, down-peak, sweeper car 0 and single-car behaviour. Story type: Logic (BLOCKING).

const K := LiftEvent.Kind


func _opens(sys: LiftSystem, car: LiftCar, steps: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(steps):
		sys.step_once()
		if car.state == LiftCar.State.DOORS_OPENING and car.timer == 0:
			out.append(car.floor)
	return out


func test_block_lookup_through_system() -> void:
	var w: Dictionary = LiftFixtures.world(6, 2)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var uid: int = w["uid"] as int
	assert_str(sys.mode_at(uid, 365)).is_equal("up_peak")
	assert_str(sys.mode_at(uid, 1200)).is_equal("normal")
	assert_str(sys.mode_at(uid, 1440 + 100)).is_equal("normal")
	assert_str(sys.mode_at(uid, 960)).is_equal("down_peak")
	assert_str(sys.mode_at(uid, 3 * 1440 + 365)).is_equal("normal") # weekend day
	assert_int((w["model"] as TowerModel).set_shaft_mode(uid, "weekday_midday", "up_peak")).is_equal(TowerModel.Result.OK)
	assert_str(sys.mode_at(uid, 700)).is_equal("up_peak")


func test_up_peak_parks_at_lowest_loads_until_wait_then_leaves() -> void:
	var w: Dictionary = LiftFixtures.world(10, 2)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sys.seek_minute(365)
	LiftFixtures.run(sys, 2)
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.LOADING)
	assert_int(sh.cars[0].state).is_equal(LiftCar.State.IDLE)
	assert_bool(sh.is_active()).is_false()
	sys.request_ride(1, w["uid"] as int, 0, 5)
	sys.request_ride(2, w["uid"] as int, 0, 6)
	LiftFixtures.run(sys, 4) # steps 2..5: boarded at 2, dwell 1..3
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.LOADING)
	assert_int(sh.cars[1].riders.size()).is_equal(2)
	LiftFixtures.run(sys, 1) # step 6: dwell 4 = peak_depart_wait_s 20 s
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.DOORS_CLOSING)
	assert_int(sh.cars[0].state).is_equal(LiftCar.State.IDLE)


func test_up_peak_car_returns_non_stop_ignoring_down_calls() -> void:
	var w: Dictionary = LiftFixtures.world(10, 2)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sys.seek_minute(365)
	LiftFixtures.run(sys, 2)
	sys.request_ride(1, w["uid"] as int, 0, 5)
	sys.request_ride(2, w["uid"] as int, 3, 0, sys.next_step() + 12)
	var opened: Array[int] = _opens(sys, sh.cars[1], 50)
	assert_array(opened).is_equal([5, 0])
	assert_int(sh.cars[1].floor).is_equal(0)
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.LOADING)
	var alighted: Array[int] = []
	for e: LiftEvent in LiftFixtures.of_kind(sys.drain_events(), K.ALIGHTED):
		alighted.append(e.uid)
	assert_array(alighted).contains_exactly_in_any_order([1, 2])


func test_down_peak_parks_at_highest_sweeps_down_and_goes_back_up() -> void:
	var w: Dictionary = LiftFixtures.world(10, 2)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sys.seek_minute(970)
	LiftFixtures.run(sys, 12)
	assert_int(sh.cars[1].floor).is_equal(9)
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.LOADING)
	assert_int(sh.cars[0].floor).is_equal(0)
	sys.request_ride(1, w["uid"] as int, 6, 0)
	sys.request_ride(2, w["uid"] as int, 3, 8) # up call: only the sweeper serves it
	LiftFixtures.run(sys, 1)
	assert_int(sh.cars[0].target).is_equal(3)
	LiftFixtures.run(sys, 79)
	var ev: Array[LiftEvent] = sys.drain_events()
	assert_int(LiftFixtures.of_kind(ev, K.ALIGHTED).size()).is_equal(2)
	assert_int(sh.cars[1].floor).is_equal(9)
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.LOADING)


func test_single_car_behaves_as_normal_in_peak_blocks() -> void:
	var w: Dictionary = LiftFixtures.world(10, 1)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sh.cars[0].floor = 5
	sys.seek_minute(365)
	LiftFixtures.run(sys, 20)
	assert_int(sh.cars[0].floor).is_equal(5)
	assert_int(sh.cars[0].state).is_equal(LiftCar.State.IDLE)
