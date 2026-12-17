extends GdUnitTestSuite
## Hotel booking, stay cycle and room evaluation (spec m4 FH1-FH3). Story type: Logic (BLOCKING).


func _room_tower() -> TowerModel:
	var m: TowerModel = HotelFixtures.make_model(2, 2)
	assert(m.place("hotel_single", Vector2i(HotelFixtures.ROOM_X, 2)) == TowerModel.Result.OK)
	return m


# --- FH1 -----------------------------------------------------------------------------------

func test_booking_percent_values() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	assert_int(cfg.booking_percent(FacilityState.Grade.AMBER, true)).is_equal(56)  # 0.60 * 0.75 * 1.25
	assert_int(cfg.booking_percent(FacilityState.Grade.RED, false)).is_equal(24)  # minimum
	assert_int(cfg.booking_percent(FacilityState.Grade.GREEN, true)).is_equal(75)  # maximum
	assert_int(cfg.booking_percent(FacilityState.Grade.GREY, false)).is_equal(54)


func test_red_grade_lowers_next_quarter_bookings() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	assert_bool(cfg.booking_percent(FacilityState.Grade.RED, false) < cfg.booking_percent(FacilityState.Grade.GREEN, false)).is_true()


func test_roll_is_deterministic_and_differs_between_rooms() -> void:
	var seed_value: int = SimFixtures.make_config().rng_seed
	assert_int(SimHash.hash_range(seed_value, 5, 3, 7, 100)).is_equal(SimHash.hash_range(seed_value, 5, 3, 7, 100))
	var distinct: Dictionary = {}
	for uid: int in range(1, 30):
		distinct[SimHash.hash_range(seed_value, uid, 3, 7, 100)] = true
	assert_bool(distinct.size() > 10).is_true()


func test_dirty_room_loses_the_night() -> void:
	var m: TowerModel = _room_tower()
	var sim: Simulation = HotelFixtures.make_sim(m)
	var uid: int = HotelFixtures.uid_at(m, HotelFixtures.ROOM_X, 2)
	var fs: FacilityState = sim._state_for(m.placement_at(Vector2i(HotelFixtures.ROOM_X, 2)))
	fs.room = FacilityState.Room.DIRTY
	SimFixtures.run_to(sim, 0, 961)
	assert_int(fs.lost_nights).is_equal(1)
	assert_int(fs.booked_nights).is_equal(0)
	assert_int(sim.room_state(uid)).is_equal(FacilityState.Room.DIRTY)
	assert_int(HotelFixtures.count_role(sim, "guest")).is_equal(0)


func test_unreachable_room_is_skipped() -> void:
	var m: TowerModel = HotelFixtures.make_model(3, 2)  # no stairs to floor 3
	assert(m.place("hotel_single", Vector2i(HotelFixtures.ROOM_X, 3)) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 0, 961)
	var fs: FacilityState = sim.facility_state(HotelFixtures.uid_at(m, HotelFixtures.ROOM_X, 3))
	assert_bool(fs.unreachable).is_true()
	assert_int(fs.room).is_equal(FacilityState.Room.CLEAN)
	assert_int(HotelFixtures.count_role(sim, "guest")).is_equal(0)


# --- stay cycle ------------------------------------------------------------------------------

func test_full_cycle_with_income_once_and_population_conserved() -> void:
	var m: TowerModel = _room_tower()
	assert(m.place("cleaning_crew", Vector2i(24, 1)) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	var uid: int = HotelFixtures.uid_at(m, HotelFixtures.ROOM_X, 2)
	SimFixtures.run_to(sim, 0, 959)
	assert_int(sim.room_state(uid)).is_not_equal(FacilityState.Room.BOOKED)  # no state yet (-1) or clean
	SimFixtures.run_to(sim, 0, 961)
	assert_int(sim.room_state(uid)).is_equal(FacilityState.Room.BOOKED)
	assert_int(HotelFixtures.count_role(sim, "guest")).is_equal(1)
	SimFixtures.run_to(sim, 0, 1321)
	assert_int(sim.last_census()["guest"]).is_equal(1)
	assert_int(sim.last_census()["total"]).is_equal(1)
	assert_int(sim.room_state(uid)).is_equal(FacilityState.Room.OCCUPIED)
	SimFixtures.run_to(sim, 1, 539)
	assert_int(sim.room_state(uid)).is_equal(FacilityState.Room.OCCUPIED)
	assert_int(sim.current_ledger().hotel_stays).is_equal(0)
	SimFixtures.run_to(sim, 1, 700)
	assert_int(sim.current_ledger().hotel_stays).is_equal(600)  # posted exactly once, at check-out
	assert_int(HotelFixtures.count_role(sim, "guest")).is_equal(0)
	SimFixtures.run_to(sim, 1, 800)
	assert_int(sim.room_state(uid)).is_equal(FacilityState.Room.CLEAN)
	assert_int(sim.current_ledger().hotel_stays).is_equal(600)
	assert_int(sim.dirty_count()).is_equal(0)


func test_failed_checkin_cancels_without_income() -> void:
	var m: TowerModel = _room_tower()
	var sim: Simulation = HotelFixtures.make_sim(m)
	var uid: int = HotelFixtures.uid_at(m, HotelFixtures.ROOM_X, 2)
	SimFixtures.run_to(sim, 0, 961)
	assert_int(sim.room_state(uid)).is_equal(FacilityState.Room.BOOKED)
	assert_int(m.bulldoze(Vector2i(15, 1))).is_equal(TowerModel.Result.OK)  # cut the stairs to floor 2
	SimFixtures.run_to(sim, 0, 1330)
	assert_int(sim.room_state(uid)).is_equal(FacilityState.Room.CLEAN)
	assert_int(sim.facility_state(uid).failed_checkins).is_equal(1)
	assert_int(sim.current_ledger().hotel_stays).is_equal(0)
	assert_int(HotelFixtures.count_role(sim, "guest")).is_equal(0)


func test_bulldoze_mid_stay_removes_guests_without_income() -> void:
	var m: TowerModel = _room_tower()
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 539)
	assert_int(HotelFixtures.count_role(sim, "guest")).is_equal(1)
	assert_int(m.bulldoze(Vector2i(HotelFixtures.ROOM_X, 2))).is_equal(TowerModel.Result.OK)
	sim.sync_with_model()
	assert_int(HotelFixtures.count_role(sim, "guest")).is_equal(0)
	assert_int(sim.population()).is_equal(0)
	SimFixtures.run_to(sim, 1, 800)
	assert_int(sim.current_ledger().hotel_stays).is_equal(0)


# --- FH3 evaluation ----------------------------------------------------------------------------

func _eval_state(rolls: int, booked: int, lost: int, completed: int, samples: int, peak_sum: float) -> FacilityState:
	var fs := FacilityState.new()
	fs.rolls_ok = rolls
	fs.booked_nights = booked
	fs.lost_nights = lost
	fs.completed_stays = completed
	fs.samples = samples
	fs.peak_sum = peak_sum
	return fs


func test_score_72_example_is_green() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	var fs: FacilityState = _eval_state(4, 3, 1, 3, 4, 120.0)  # A = 30, S_svc = 3/4
	assert_int(Evaluation.evaluate_hotel(fs, cfg)).is_equal(FacilityState.Grade.GREEN)
	assert_float(fs.last_score).is_equal_approx(72.0, 0.001)


func test_lost_nights_lower_service() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	var fs: FacilityState = _eval_state(4, 2, 2, 2, 4, 120.0)
	assert_float(fs.last_score).is_equal(0.0)
	Evaluation.evaluate_hotel(fs, cfg)
	assert_float(fs.last_service).is_equal_approx(0.5, 0.001)
	assert_float(fs.last_score).is_less(72.0)


func test_grey_under_min_samples() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	var fs: FacilityState = _eval_state(1, 1, 0, 1, 1, 10.0)
	assert_int(Evaluation.evaluate_hotel(fs, cfg)).is_equal(FacilityState.Grade.GREY)


func test_red_hotel_does_not_vacate_and_has_no_tenants() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	var m: TowerModel = _room_tower()
	var fsim: FacilitySim = FacilitySim.from_def(m.catalog.get_def("hotel_single"))
	assert_bool(fsim.has_tenants()).is_false()
	assert_bool(fsim.is_hotel()).is_true()
	var fs: FacilityState = _eval_state(4, 0, 4, 0, 4, 400.0)
	assert_int(Evaluation.evaluate_hotel(fs, cfg)).is_equal(FacilityState.Grade.RED)


func test_room_dirty_changed_signal_on_checkout_and_cleaned() -> void:
	var m: TowerModel = _room_tower()
	assert(m.place("cleaning_crew", Vector2i(24, 1)) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	var uid: int = HotelFixtures.uid_at(m, HotelFixtures.ROOM_X, 2)
	var seen: Array = []
	sim.room_dirty_changed.connect(func(room_uid: int, dirty: bool) -> void: seen.append([room_uid, dirty]))
	SimFixtures.run_to(sim, 1, 539)
	assert_array(seen).is_empty()  # booked and occupied: neither event yet
	SimFixtures.run_to(sim, 1, 800)  # check-out, then the crew cleans it
	assert_array(seen).is_equal([[uid, true], [uid, false]])  # cleaned
	assert_int(sim.room_state(uid)).is_equal(FacilityState.Room.CLEAN)
