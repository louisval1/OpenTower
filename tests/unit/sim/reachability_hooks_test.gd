extends GdUnitTestSuite
## Tutorial sim hooks: per-facility reachable flag and the tower-wide lift wait sample.
## Story type: Logic (BLOCKING).


func _office_sim() -> Simulation:
	var m: TowerModel = HotelFixtures.make_model(2, 2)
	assert_int(m.place("office", Vector2i(HotelFixtures.ROOM_X, 2))).is_equal(TowerModel.Result.OK)
	return HotelFixtures.make_sim(m)


func test_reachable_flag_flips_when_stairs_are_bulldozed() -> void:
	var sim: Simulation = _office_sim()
	var uid: int = HotelFixtures.uid_at(sim.model, HotelFixtures.ROOM_X, 2)
	var flips: Array = []
	sim.reachability_changed.connect(func(u: int, r: bool) -> void: flips.append([u, r]))
	SimFixtures.run(sim, 1)
	assert_bool(sim.is_facility_reachable(uid)).is_true()
	assert_bool(flips.has([uid, true])).is_true()
	var fs: FacilityState = sim._state_for(sim.model.placement_at(Vector2i(HotelFixtures.ROOM_X, 2)))
	assert_int(sim.model.bulldoze(Vector2i(SimFixtures.STAIRS_ODD_X, 1))).is_equal(TowerModel.Result.OK)
	SimFixtures.run(sim, 1)
	assert_bool(sim.is_facility_reachable(uid)).is_false()
	assert_bool(fs.reachable).is_false()
	assert_bool(flips.has([uid, false])).is_true()


func test_hotel_reachable_matches_unreachable_after_booking_roll() -> void:
	var m: TowerModel = HotelFixtures.make_model(3, 2)
	assert(m.place("hotel_single", Vector2i(HotelFixtures.ROOM_X, 3)) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 0, 961)
	var fs: FacilityState = sim.facility_state(HotelFixtures.uid_at(m, HotelFixtures.ROOM_X, 3))
	assert_bool(fs.unreachable).is_true()
	assert_bool(fs.reachable).is_false()


func test_tower_wait_is_zero_without_boardings_and_positive_after_a_ride() -> void:
	var m: TowerModel = SimFixtures.make_tower(8)
	LiftFixtures.place(m, 12, 8)
	assert_int(m.place("office", Vector2i(30, 6))).is_equal(TowerModel.Result.OK)
	var sim: Simulation = SimFixtures.make_sim(m)
	assert_float(sim.lift_avg_wait_tower_s()).is_equal(0.0)
	SimFixtures.run_to(sim, 1, 540)
	assert_float(sim.lift_avg_wait_tower_s()).is_greater(0.0)
