extends GdUnitTestSuite
## Dispatch: nearest car moving the right way, else nearest idle, ties to the lowest index.
## Story type: Logic (BLOCKING).


func _world(cars: int) -> Dictionary:
	return LiftFixtures.world(25, cars)


func _rider(car: LiftCar, dest: int) -> void:
	var r := LiftCar.Rider.new()
	r.uid = 900 + car.riders.size()
	r.dest = dest
	car.riders.append(r)


func _moving(car: LiftCar, floor_index: int, dir: int, dest: int) -> void:
	car.floor = floor_index
	car.dir = dir
	car.state = LiftCar.State.MOVING
	_rider(car, dest)


func test_moving_car_with_call_ahead_beats_idle_cars() -> void:
	var w: Dictionary = _world(3)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	_moving(sh.cars[0], 5, 1, 20)
	sh.cars[1].floor = 9
	sh.cars[2].floor = 11
	sys.request_ride(1, w["uid"] as int, 10, 15)
	sys.step_once()
	assert_int(sh.cars[1].target).is_equal(-1)
	assert_int(sh.cars[2].target).is_equal(-1)
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.IDLE)
	LiftFixtures.run(sys, 6)
	assert_int(sh.cars[0].floor).is_equal(10)
	assert_int(sh.cars[0].state).is_not_equal(LiftCar.State.MOVING)


func test_nearest_idle_car_chosen() -> void:
	var w: Dictionary = _world(2)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sh.cars[0].floor = 2
	sh.cars[1].floor = 8
	sys.request_ride(1, w["uid"] as int, 9, 3)
	sys.step_once()
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.MOVING)
	assert_int(sh.cars[0].state).is_equal(LiftCar.State.IDLE)


func test_tie_goes_to_lowest_index() -> void:
	var w: Dictionary = _world(2)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sh.cars[0].floor = 2
	sh.cars[1].floor = 6
	sys.request_ride(1, w["uid"] as int, 4, 10)
	sys.step_once()
	assert_int(sh.cars[0].state).is_equal(LiftCar.State.MOVING)
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.IDLE)


func test_call_behind_a_moving_car_goes_to_another() -> void:
	var w: Dictionary = _world(2)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	_moving(sh.cars[0], 5, 1, 20)
	sh.cars[1].floor = 15
	sys.request_ride(1, w["uid"] as int, 3, 8)
	sys.step_once()
	assert_int(sh.cars[1].state).is_equal(LiftCar.State.MOVING)
	assert_int(sh.cars[1].dir).is_equal(-1)
	assert_int(sh.cars[1].target).is_equal(3)


func test_call_is_re_evaluated_when_all_cars_are_busy() -> void:
	var w: Dictionary = _world(1)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	_moving(sh.cars[0], 5, 1, 7)
	sys.request_ride(1, w["uid"] as int, 3, 8)
	sys.step_once()
	assert_int(sh.cars[0].target).is_equal(-1)
	assert_bool(sh.has_call(3, 1)).is_true()
	LiftFixtures.run(sys, 60)
	assert_bool(sh.has_call(3, 1)).is_false()
