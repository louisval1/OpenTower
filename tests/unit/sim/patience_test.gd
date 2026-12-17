extends GdUnitTestSuite
## Patience on long trips: give-up = base * (1 + per_leg * (legs - 1) + per_floor * floors beyond the free
## ones), clamped. Story type: Logic (BLOCKING).

const K := LiftEvent.Kind


func _cfg(patience: Dictionary) -> SimConfig:
	var d: Dictionary = SimFixtures.config_dict()
	d["patience"] = patience
	return SimConfig.from_dict(d)


func _rule() -> SimConfig:
	return _cfg({"per_leg_factor": 0.5, "per_floor_factor": 0.02, "free_floors": 10, "max_giveup_minutes": 100})


func test_missing_section_keeps_flat_give_up() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	assert_float(cfg.patience_minutes(30.0, 3, 90)).is_equal(30.0)
	assert_float(cfg.patience_minutes(30.0, 0, 4)).is_equal(30.0)


func test_short_trips_are_unchanged() -> void:
	var cfg: SimConfig = _rule()
	assert_float(cfg.patience_minutes(30.0, 0, 4)).is_equal(30.0)  # stairs
	assert_float(cfg.patience_minutes(30.0, 1, 10)).is_equal(30.0)  # one leg, at the free floors
	assert_float(cfg.patience_minutes(30.0, 0, 0)).is_equal(30.0)


func test_formula_legs_and_floors() -> void:
	var cfg: SimConfig = _rule()
	assert_float(cfg.patience_minutes(30.0, 2, 10)).is_equal_approx(45.0, 0.0001)  # 1 + 0.5
	assert_float(cfg.patience_minutes(30.0, 1, 30)).is_equal_approx(42.0, 0.0001)  # 1 + 0.02 * 20
	assert_float(cfg.patience_minutes(30.0, 3, 30)).is_equal_approx(72.0, 0.0001)  # 1 + 1.0 + 0.4


func test_clamped_to_max_and_never_below_base() -> void:
	var cfg: SimConfig = _rule()
	assert_float(cfg.patience_minutes(30.0, 3, 100)).is_equal(100.0)
	var low: SimConfig = _cfg({"per_leg_factor": 1.0, "max_giveup_minutes": 10})
	assert_float(low.patience_minutes(30.0, 3, 0)).is_equal(30.0)  # max below base never shortens


func test_trip_extent_counts_lift_legs_and_floors() -> void:
	var legs: Array[RoutePlanner.Leg] = []
	var walk := RoutePlanner.Leg.new()
	var climb := RoutePlanner.Leg.new()
	climb.kind = RoutePlanner.Leg.Kind.CLIMB
	climb.floor_index = 1
	climb.floor_to = 3
	var ride := RoutePlanner.Leg.new()
	ride.kind = RoutePlanner.Leg.Kind.LIFT
	ride.floor_index = 3
	ride.floor_to = 40
	var down := RoutePlanner.Leg.new()
	down.kind = RoutePlanner.Leg.Kind.LIFT
	down.floor_index = 40
	down.floor_to = 30
	legs.append_array([walk, climb, ride, down])
	assert_object(SimConfig.trip_extent(legs)).is_equal(Vector2i(2, 49))


func test_lift_queue_long_trip_waits_longer_but_short_trip_gives_up_at_base() -> void:
	var w: Dictionary = LiftFixtures.world(10)
	var sys: LiftSystem = w["sys"] as LiftSystem
	var sh: LiftShaft = w["shaft"] as LiftShaft
	sh.cars.clear()
	var cfg: SimConfig = _rule()
	# person 2 is on a long trip (2 lift legs): 45 minutes; person 1 keeps the base 30
	sys.giveup_minutes = func(uid: int, base: float) -> float:
		return cfg.patience_minutes(base, 2 if uid == 2 else 1, 0)
	sys.request_ride(1, w["uid"] as int, 4, 0)
	sys.request_ride(2, w["uid"] as int, 4, 0)
	LiftFixtures.run(sys, 362)
	var ev: Array[LiftEvent] = LiftFixtures.of_kind(sys.drain_events(), K.GAVE_UP)
	assert_int(ev.size()).is_equal(1)
	assert_int(ev[0].uid).is_equal(1)
	assert_int(sh.queue_length(4)).is_equal(1)
	LiftFixtures.run(sys, 360)  # 45 min = 540 steps; step 722 is past it
	ev = LiftFixtures.of_kind(sys.drain_events(), K.GAVE_UP)
	assert_int(ev.size()).is_equal(1)
	assert_int(ev[0].uid).is_equal(2)
	assert_int(sh.gave_up).is_equal(2)
