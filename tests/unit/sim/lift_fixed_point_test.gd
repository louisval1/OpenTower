extends GdUnitTestSuite
## R2: lift motion in 1 s ticks with fixed-point (milli-floor) progress. Story type: Logic (BLOCKING).


## Sends the only car (parked at floor 0) to `floor_index` and returns ticks until it has stopped there.
## Lift numbers of the shipped data (the shared fixture keeps the old 5 s calibration).
const REAL: Dictionary = {"step_seconds": 1, "floor_s": 2.5, "express_floor_s": 0.8, "door_s": 4, "board_s": 1}


func _world(floors: int, extra: Dictionary = {}) -> Dictionary:
	var o: Dictionary = REAL.duplicate()
	o.merge(extra, true)
	return LiftFixtures.world(floors, 1, o)


func _travel_ticks(sys: LiftSystem, sh: LiftShaft, floor_index: int) -> int:
	var car: LiftCar = sh.cars[0]
	car.target = floor_index
	car.target_dir = 1
	var n: int = 0
	sys.step_once()  # IDLE -> MOVING
	while car.state == LiftCar.State.MOVING and n < 1000:
		sys.step_once()
		n += 1
	assert_int(car.floor).is_equal(floor_index)
	return n + 1


func test_data_is_one_second_ticks() -> void:
	var lc: LiftConfig = _world(3)["sys"].cfg
	assert_int(lc.step_seconds).is_equal(1)
	assert_int(lc.steps_per_minute()).is_equal(60)
	assert_float(lc.floor_s()).is_equal(2.5)
	assert_float(lc.door_s()).is_equal(4.0)
	assert_int(lc.door_steps).is_equal(4)
	assert_int(lc.board_per_step).is_equal(1)


func test_local_car_covers_30_floors_in_75_seconds() -> void:
	var w: Dictionary = _world(30)
	var t: int = _travel_ticks(w["sys"], w["shaft"], 29)
	# Shafts hold at most 30 floors (29 floor-to-floor hops = 72.5 s); 30 hops would be exactly 75 s.
	assert_int(absi(t - 73)).is_less_equal(1)
	assert_int(75 * (w["shaft"] as LiftShaft).progress_per_tick()).is_equal(30 * 1000)


func test_express_car_covers_30_floors_in_24_seconds() -> void:
	var w: Dictionary = _world(30)
	var sh: LiftShaft = w["shaft"]
	sh.speed_mult = 3.0
	assert_int(sh.progress_per_tick()).is_equal(1250)
	var t: int = _travel_ticks(w["sys"], sh, 29)
	assert_int(24 * sh.progress_per_tick()).is_equal(30 * 1000)
	assert_int(absi(t - 24)).is_less_equal(1)


func test_doors_take_four_ticks_each_way() -> void:
	var w: Dictionary = _world(5)
	var sys: LiftSystem = w["sys"]
	var car: LiftCar = (w["shaft"] as LiftShaft).cars[0]
	car.target = 0
	car.target_dir = 1
	sys.step_once()
	assert_int(car.state).is_equal(LiftCar.State.DOORS_OPENING)
	LiftFixtures.run(sys, 3)
	assert_int(car.state).is_equal(LiftCar.State.DOORS_OPENING)
	sys.step_once()
	assert_int(car.state).is_equal(LiftCar.State.LOADING)


func test_thirteen_riders_board_in_thirteen_seconds() -> void:
	var w: Dictionary = _world(10, {"car_capacity": 13})
	var sys: LiftSystem = w["sys"]
	for i: int in range(13):
		assert_bool(sys.request_ride(i + 1, w["uid"] as int, 0, 5)).is_true()
	LiftFixtures.run(sys, 40)
	var boards: Array[LiftEvent] = LiftFixtures.of_kind(sys.drain_events(), LiftEvent.Kind.BOARDED)
	assert_int(boards.size()).is_equal(13)
	assert_int(boards[12].step - boards[0].step).is_equal(12)  # one per tick: 13 ticks in all


func test_car_position_is_between_floors_mid_travel() -> void:
	var w: Dictionary = _world(10)
	var sys: LiftSystem = w["sys"]
	var car: LiftCar = (w["shaft"] as LiftShaft).cars[0]
	car.target = 5
	car.target_dir = 1
	LiftFixtures.run(sys, 2)  # start + 1 moving tick = 400 milli-floors
	assert_int(car.state).is_equal(LiftCar.State.MOVING)
	assert_float(sys.car_floor_pos(car)).is_equal_approx(0.4, 0.001)
	assert_float(sys.car_floor_pos(car, 0.5)).is_equal_approx(0.6, 0.001)
	LiftFixtures.run(sys, 2)
	assert_float(sys.car_floor_pos(car)).is_equal_approx(1.2, 0.001)
