extends GdUnitTestSuite
## Per-minute visual samples of car travel: presentation only. Story type: Logic.


func _moving_world() -> Dictionary:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	assert_bool(sys.request_ride(1, w["uid"] as int, 0, 9)).is_true()
	return w


func test_samples_for_moving_car_monotonic() -> void:
	var w: Dictionary = _moving_world()
	var sys: LiftSystem = w["sys"] as LiftSystem
	var car: LiftCar = (w["shaft"] as LiftShaft).cars[0]
	var prev: float = 0.0
	var moved: bool = false
	for m: int in range(3):
		sys.run_minute(m)
		var s: Array[float] = sys.visual_samples(car)
		assert_int(s.size()).is_equal(sys.cfg.steps_per_minute())
		for v: float in s:
			assert_bool(v >= prev - 0.0001).is_true()
			prev = v
			moved = moved or v != 0.0
	assert_bool(moved).is_true()


func test_idle_car_integer() -> void:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	sys.run_minute(0)
	var car: LiftCar = (w["shaft"] as LiftShaft).cars[0]
	for f: float in [0.0, 0.4, 1.0]:
		assert_float(sys.car_visual_floor_pos(car, f)).is_equal(float(car.floor))


func test_visual_never_ahead_and_ends_at_state() -> void:
	var w: Dictionary = _moving_world()
	var sys: LiftSystem = w["sys"] as LiftSystem
	var car: LiftCar = (w["shaft"] as LiftShaft).cars[0]
	for m: int in range(2):
		sys.run_minute(m)
		assert_float(sys.car_visual_floor_pos(car, 1.0)).is_equal_approx(sys.car_floor_pos(car), 0.0001)
		assert_bool(sys.car_visual_floor_pos(car, 0.5) <= sys.car_floor_pos(car) + 0.0001).is_true()


func test_samples_do_not_change_state_hash() -> void:
	var a: Dictionary = _moving_world()
	var b: Dictionary = _moving_world()
	var sa: LiftSystem = a["sys"] as LiftSystem
	var sb: LiftSystem = b["sys"] as LiftSystem
	sa.run_minute(0)
	sa.run_minute(1)
	sb.seek_minute(0)
	for i: int in range(2 * sb.cfg.steps_per_minute()):
		sb.step_once()
	assert_int(sa.state_hash()).is_equal(sb.state_hash())
