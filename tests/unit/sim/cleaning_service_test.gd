extends GdUnitTestSuite
## Cleaning crew, service lift and security post (spec m4 3.4 - 3.6). Story type: Logic (BLOCKING).

const CREW_X: int = 24  ## anchor 27 on floor 1


func _data_defs() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/facilities.json"))
	var out: Dictionary = {}
	for item: Variant in (parsed as Dictionary)["facilities"]:
		var def: FacilityDef = FacilityDef.from_dict(item as Dictionary)
		out[def.id] = def
	return out


func _tower() -> TowerModel:
	var m: TowerModel = HotelFixtures.make_model(2, 2)
	assert(m.place("cleaning_crew", Vector2i(CREW_X, 1)) == TowerModel.Result.OK)
	assert(m.place("hotel_single", Vector2i(31, 1)) == TowerModel.Result.OK)  # near: same floor
	assert(m.place("hotel_single", Vector2i(20, 2)) == TowerModel.Result.OK)  # floor 2, x 22
	assert(m.place("hotel_single", Vector2i(30, 2)) == TowerModel.Result.OK)  # floor 2, x 32
	return m


func _make_dirty(sim: Simulation, m: TowerModel) -> Array[FacilityState]:
	var out: Array[FacilityState] = []
	for cell: Vector2i in [Vector2i(31, 1), Vector2i(20, 2), Vector2i(30, 2)]:
		var fs: FacilityState = sim._state_for(m.placement_at(cell))
		fs.room = FacilityState.Room.DIRTY
		out.append(fs)
	return out


# --- data ------------------------------------------------------------------------------------

func test_data_rows_tier_two_and_costs() -> void:
	var defs: Dictionary = _data_defs()
	for id: String in ["hotel_single", "hotel_double", "hotel_penthouse", "cleaning_crew", "service_lift", "security_post"]:
		assert_bool(defs.has(id)).is_true()
		assert_int((defs[id] as FacilityDef).tier).is_equal(2)
	assert_int((defs["hotel_single"] as FacilityDef).width).is_equal(4)
	assert_int((defs["hotel_double"] as FacilityDef).width).is_equal(6)
	assert_int((defs["hotel_penthouse"] as FacilityDef).width).is_equal(10)
	assert_int(FacilitySim.from_def(defs["hotel_single"]).clean_minutes).is_equal(20)
	assert_int(FacilitySim.from_def(defs["hotel_double"]).clean_minutes).is_equal(30)
	assert_int(FacilitySim.from_def(defs["hotel_penthouse"]).clean_minutes).is_equal(45)
	assert_bool((defs["service_lift"] as FacilityDef).staff_only).is_true()
	assert_bool((defs["lift"] as FacilityDef).staff_only).is_false()
	assert_int((defs["service_lift"] as FacilityDef).cost).is_equal(2000)
	assert_int(FacilitySim.from_def(defs["service_lift"]).car_cost).is_equal(6000)
	assert_bool(FacilitySim.from_def(defs["security_post"]).has_tenants()).is_false()


func test_tier_two_item_locked_at_tier_one() -> void:
	var cat: FacilityCatalog = FacilityCatalog.from_dict(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/facilities.json")) as Dictionary)
	var m := TowerModel.new(cat)
	assert_int(m.check_place("hotel_single", Vector2i(40, 1))).is_equal(TowerModel.Result.LOCKED)


func test_crew_aid_example() -> void:
	assert_int(CrewAid.rooms_per_crew(4, 25.0, 8.0, 300.0)).is_equal(28)


# --- cleaning --------------------------------------------------------------------------------

func test_job_order_floor_then_x_then_uid_and_duration() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 481)
	assert_int(HotelFixtures.count_role(sim, "staff")).is_equal(1)
	var rooms: Array[FacilityState] = _make_dirty(sim, m)
	var cleaner: int = sim.cleaner_ids()[0]
	sim.step_minute()
	assert_int(rooms[0].cleaner_uid).is_equal(cleaner)  # same floor as the crew: nearest
	assert_int(rooms[1].cleaner_uid).is_equal(0)
	assert_int(rooms[2].cleaner_uid).is_equal(0)
	var cleaning_minutes: int = 0
	var guard: int = 0
	while rooms[0].room != FacilityState.Room.CLEAN and guard < 120:
		if rooms[0].room == FacilityState.Room.CLEANING:
			cleaning_minutes += 1
		sim.step_minute()
		guard += 1
	assert_int(cleaning_minutes).is_between(20, 21)
	# next job: floor 2, x 32 is nearer to the cleaner (x 33) than x 22
	sim.step_minute()
	assert_int(rooms[2].cleaner_uid).is_equal(cleaner)
	assert_int(rooms[1].cleaner_uid).is_equal(0)
	assert_int(sim.dirty_count()).is_equal(2)


func test_shift_end_finishes_room_then_goes_home() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 1010)
	var rooms: Array[FacilityState] = _make_dirty(sim, m)
	SimFixtures.run_to(sim, 1, 1030)
	assert_int(rooms[0].room).is_equal(FacilityState.Room.CLEANING)  # past 17:00, still finishing
	SimFixtures.run_to(sim, 1, 1100)
	assert_int(rooms[0].room).is_equal(FacilityState.Room.CLEAN)
	assert_int(rooms[1].cleaner_uid).is_equal(0)  # no new job after shift end
	assert_int(sim.person(sim.cleaner_ids()[0]).loc).is_equal(Person.Loc.OFFSITE)


func test_no_cleaning_before_shift() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 400)
	var rooms: Array[FacilityState] = _make_dirty(sim, m)
	SimFixtures.run_to(sim, 1, 470)
	assert_int(rooms[0].cleaner_uid).is_equal(0)


func test_unreachable_room_is_unservable() -> void:
	var m: TowerModel = HotelFixtures.make_model(3, 2)
	assert(m.place("cleaning_crew", Vector2i(CREW_X, 1)) == TowerModel.Result.OK)
	assert(m.place("hotel_single", Vector2i(20, 3)) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 481)
	var uid: int = HotelFixtures.uid_at(m, 20, 3)
	sim._state_for(m.placement_at(Vector2i(20, 3))).room = FacilityState.Room.DIRTY
	SimFixtures.run_to(sim, 1, 490)
	assert_array(sim.unservable_rooms()).contains([uid])
	assert_int(sim.dirty_count()).is_equal(1)


func test_cleaners_never_count_in_census() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 1321)
	assert_int(HotelFixtures.count_role(sim, "staff")).is_equal(1)
	assert_int(sim.last_census()["total"]).is_equal(sim.last_census()["guest"])


# --- service lift ------------------------------------------------------------------------------

func _lift_world() -> TowerModel:
	var m: TowerModel = HotelFixtures.make_model(6, 6)
	return m


func test_staff_use_service_lift_others_do_not() -> void:
	var m: TowerModel = _lift_world()
	assert(m.place_shaft("service_lift", Vector2i(35, 0), 6) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	assert_bool(sim.planner.plan(0, 20.5, 5, 22.0, true).ok).is_true()
	assert_bool(sim.planner.plan(0, 20.5, 5, 22.0, false).ok).is_false()  # five floors of stairs: over the limit
	assert_bool(sim.planner.plan(0, 20.5, 5, 22.0, true).lift_legs > 0).is_true()


func test_public_shaft_refused_for_staff() -> void:
	var m: TowerModel = _lift_world()
	assert(m.place_shaft("lift", Vector2i(35, 0), 6) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	assert_bool(sim.planner.plan(0, 20.5, 5, 22.0, false).ok).is_true()
	assert_bool(sim.planner.plan(0, 20.5, 5, 22.0, true).ok).is_false()


func test_service_lift_without_car_adds_no_edges() -> void:
	var m: TowerModel = _lift_world()
	assert(m.place_shaft("service_lift", Vector2i(35, 0), 6) == TowerModel.Result.OK)
	var uid: int = m.placement_at(Vector2i(35, 0)).uid
	var sim: Simulation = HotelFixtures.make_sim(m)
	assert_bool(sim.planner.plan(0, 20.5, 5, 22.0, true).ok).is_true()
	assert_int(m.set_shaft_cars(uid, 0)).is_not_equal(TowerModel.Result.OK)  # a shaft always keeps a car


func test_staff_boardings_excluded_from_wait() -> void:
	var m: TowerModel = _lift_world()
	assert(m.place_shaft("service_lift", Vector2i(35, 0), 6) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	var sh: LiftShaft = sim.lifts.shaft(m.placement_at(Vector2i(35, 0)).uid)
	assert_bool(sh.staff_only).is_true()
	sh.peak_boardings = 5
	sh.peak_wait_steps = 100
	assert_float(sim.lifts.lift_wait_peak_avg_s()).is_equal(-1.0)


# --- security post -----------------------------------------------------------------------------

func test_security_active_needs_reachable_post() -> void:
	var m: TowerModel = HotelFixtures.make_model(3, 2)
	assert(m.place("security_post", Vector2i(20, 3)) == TowerModel.Result.OK)  # floor 3: no stairs
	var sim: Simulation = HotelFixtures.make_sim(m)
	assert_bool(sim.security_active()).is_false()
	assert(m.place("security_post", Vector2i(20, 2)) == TowerModel.Result.OK)
	assert_bool(sim.security_active()).is_true()
	assert(m.place("security_post", Vector2i(28, 2)) == TowerModel.Result.OK)  # two posts: same flag
	assert_bool(sim.security_active()).is_true()
	var row: PrestigeConfig.Row = sim.prestige.row_for(3)
	assert_bool(bool(sim._build_met_map(row)["security_post"])).is_true()


func test_guards_are_not_persons_or_population() -> void:
	# Utilities 07 s6: guards spawn as staff (one per shift) but are not residents, census, Size, Mix or population.
	var m: TowerModel = HotelFixtures.make_model(2, 2)
	assert(m.place("security_post", Vector2i(20, 2)) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 1321)
	assert_int(HotelFixtures.count_role(sim, "guard")).is_equal(2)
	assert_int(sim.last_census()["total"]).is_equal(0)
	assert_int(sim.population()).is_equal(0)
	assert_bool(sim.prestige.content_types.has("security_post")).is_false()
