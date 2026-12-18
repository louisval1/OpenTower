extends GdUnitTestSuite
## Hotel guests are drawn inside their room in the in-room hours (AR-027, BUG-E). View-only. Story type: Logic.

const WIDE: Rect2 = Rect2(-100.0, -100.0, 400.0, 400.0)


func _guest_sim() -> Array:
	var m: TowerModel = HotelFixtures.make_model(2, 2)
	assert(m.place("hotel_single", Vector2i(HotelFixtures.ROOM_X, 2)) == TowerModel.Result.OK)
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 0, 1321)
	var guest: Person = null
	for uid: int in sim.person_ids():
		if sim.person(uid).role == "guest":
			guest = sim.person(uid)
	return [sim, guest, HotelFixtures.uid_at(m, HotelFixtures.ROOM_X, 2)]


func test_guest_drawn_in_room_in_the_evening() -> void:
	var parts: Array = _guest_sim()
	var sim: Simulation = parts[0]
	var guest: Person = parts[1]
	assert_int(guest.guest_phase).is_equal(2)
	var rows := PackedFloat32Array()
	assert_int(sim.people_view_rows(WIDE, rows)).is_equal(1)
	assert_int(sim.people_view_rows_scan(WIDE, rows)).is_equal(1)
	assert_int(int(rows[4])).is_equal(Person.State.USING)
	assert_int(int(rows[5])).is_equal(guest.uid)
	assert_float(rows[0]).is_equal(guest.home_x)
	assert_int(sim.person_view(guest.uid).state).is_equal(Person.State.USING)


func test_guest_not_drawn_at_noon_and_hours_wrap_midnight() -> void:
	var parts: Array = _guest_sim()
	var sim: Simulation = parts[0]
	var guest: Person = parts[1]
	assert_bool(sim._is_guest_in_room_drawn(guest, 1290.0)).is_true()
	assert_bool(sim._is_guest_in_room_drawn(guest, 1440.0 + 60.0)).is_true()
	assert_bool(sim._is_guest_in_room_drawn(guest, 1440.0 + 509.0)).is_true()
	assert_bool(sim._is_guest_in_room_drawn(guest, 1440.0 + 511.0)).is_false()
	assert_bool(sim._is_guest_in_room_drawn(guest, 720.0)).is_false()
	assert_bool(sim._is_guest_in_room_drawn(guest, 1079.0)).is_false()


func test_drawing_the_guest_changes_no_sim_state() -> void:
	var parts: Array = _guest_sim()
	var sim: Simulation = parts[0]
	var uid: int = parts[2]
	var rows := PackedFloat32Array()
	var room_before: int = sim.room_state(uid)
	var pop_before: int = sim.population()
	var funds_before: int = sim.model.funds
	sim.people_view_rows(WIDE, rows)
	assert_int(sim.room_state(uid)).is_equal(room_before)
	assert_int(sim.room_state(uid)).is_equal(FacilityState.Room.OCCUPIED)
	assert_int(sim.population()).is_equal(pop_before)
	assert_int(sim.model.funds).is_equal(funds_before)
	assert_int(sim.current_ledger().hotel_stays).is_equal(0)
