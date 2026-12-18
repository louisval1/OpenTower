extends GdUnitTestSuite
## Seating regression (R3): one person per chair in office desks, snack bar and bistro; office workers
## are drawn in back view; chairs never stack while the room has free ones.
## Covers production/qa/regression-suite-plan.md (Seating rows). Story type: Logic (BLOCKING).

const VARIANTS_PATH := "res://assets/data/room_variants.json"
const FACILITIES_PATH := "res://assets/data/facilities.json"
const SEAT_ROOMS: Array[String] = ["office", "snack_bar", "bistro"]


func _variants() -> RoomVariants:
	return RoomVariants.load_from_file(VARIANTS_PATH)


## Sim-side seat count of a facility from the shipped catalog: `seats` or `visit_seats`; office uses occupants.
func _sim_capacity(id: String) -> int:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FACILITIES_PATH)) as Dictionary
	for f: Variant in d["facilities"] as Array:
		var fd: Dictionary = f as Dictionary
		if str(fd.get("id", "")) == id:
			var s: Dictionary = fd.get("sim", {}) as Dictionary
			return maxi(int(s.get("seats", 0)), maxi(int(s.get("visit_seats", 0)), int(s.get("occupants", 0))))
	return -1


func test_full_room_gets_one_distinct_chair_per_person() -> void:
	var rv: RoomVariants = _variants()
	for id: String in SEAT_ROOMS:
		for v: int in rv.count(id):
			var n: int = rv.seat_anchors(id, v).size()
			for room_uid: int in [1, 7, 23, 1000]:
				var seen: Dictionary = {}
				for rank: int in n:
					seen[RoomVariants.seat_index(rank, room_uid, n)] = true
				assert_int(seen.size()).is_equal(n)


func test_distinct_chairs_have_distinct_drawn_x() -> void:
	var rv: RoomVariants = _variants()
	for id: String in SEAT_ROOMS:
		for v: int in rv.count(id):
			var a: PackedFloat32Array = rv.seat_anchors(id, v)
			if a.is_empty():
				continue  # a seatless variant (wave 3 snack bar l3p2)
			var xs: Dictionary = {}
			var width_cells: int = int(ceil(a[a.size() - 1] / float(TowerGrid.CELL_W))) + 1  # wide enough: no clamping
			for i: int in a.size():
				xs[RoomVariants.seat_x_at(10, width_cells, a, i)] = true
			assert_int(xs.size()).is_equal(a.size())


func test_overflow_person_is_the_only_one_to_share_a_chair() -> void:
	var a := PackedFloat32Array([100.0, 200.0, 300.0])
	var counts: Dictionary = {}
	for rank: int in a.size() + 1:
		var i: int = RoomVariants.seat_index(rank, 5, a.size())
		counts[i] = int(counts.get(i, 0)) + 1
	assert_int(counts.size()).is_equal(a.size())
	var shared: int = 0
	for k: Variant in counts:
		if int(counts[k]) > 1:
			shared += 1
	assert_int(shared).is_equal(1)


func test_no_anchors_gives_index_zero_and_unchanged_x() -> void:
	assert_int(RoomVariants.seat_index(3, 9, 0)).is_equal(0)
	assert_float(RoomVariants.seat_x(4.5, 2, 6, PackedFloat32Array(), 11)).is_equal(4.5)


func test_snack_bar_and_bistro_list_a_facing_for_every_chair() -> void:
	var rv: RoomVariants = _variants()
	for id: String in ["snack_bar", "bistro"]:
		for v: int in rv.count(id):
			var a: PackedFloat32Array = rv.seat_anchors(id, v)
			var f: PackedInt32Array = rv.seat_facings(id, v)
			assert_int(f.size()).is_equal(a.size())
			for i: int in a.size():
				assert_bool(RoomVariants.has_seat_facing(f, i)).is_true()


func test_office_chairs_list_no_facing_so_workers_use_back_view() -> void:
	var rv: RoomVariants = _variants()
	for v: int in rv.count("office"):
		assert_int(rv.seat_anchors("office", v).size()).is_greater(0)
		assert_int(rv.seat_facings("office", v).size()).is_equal(0)
		assert_bool(RoomVariants.has_seat_facing(rv.seat_facings("office", v), 0)).is_false()


func test_every_pool_sheet_has_a_deskback_sheet_that_exists() -> void:
	for idx: int in PeopleView.SHEET_COUNT:
		var p: String = PeopleView.deskback_path_for(PeopleView.sheet_path_for_index(idx))
		assert_bool(ResourceLoader.exists(p)).is_true()


func test_deskback_cells_are_typing_or_thinking_never_a_front_cell() -> void:
	for uid: int in 40:
		assert_int(PeopleView.deskback_cell(uid, 600.0 + float(uid))).is_between(0, 3)


func test_server_pool_gives_each_simultaneous_diner_a_distinct_seat() -> void:
	var pool := ServerPool.new(4)
	var slots: Dictionary = {}
	for i: int in 4:
		var s: int = pool.best_slot(100.0, 30.0)
		assert_float(pool.reserve_slot(s, 100.0, 30.0)).is_equal(0.0)
		slots[s] = true
	assert_int(slots.size()).is_equal(4)
	assert_float(pool.peek_wait(100.0, 30.0)).is_greater(0.0)  # the fifth waits


## Plans every person admitted by the sim (rank 0..capacity-1) through the real view assignment logic.
func _plans(id: String, v: int, width_cells: int, room_uid: int) -> Array[Dictionary]:
	var a: PackedFloat32Array = _variants().seat_anchors(id, v)
	var out: Array[Dictionary] = []
	for rank: int in _sim_capacity(id):
		out.append(RoomVariants.seat_plan(rank, room_uid, 10, width_cells, a))
	return out


func test_no_two_seated_people_share_a_chair_at_full_sim_capacity() -> void:
	var rv: RoomVariants = _variants()
	for id: String in SEAT_ROOMS:
		for v: int in rv.count(id):
			for room_uid: int in [1, 7, 23]:
				var chairs: Dictionary = {}
				for p: Dictionary in _plans(id, v, 20, room_uid):
					if not bool(p["standing"]):
						assert_bool(chairs.has(int(p["index"]))).is_false()
						chairs[int(p["index"])] = true
				assert_int(chairs.size()).is_equal(mini(_sim_capacity(id), rv.seat_anchors(id, v).size()))


func test_overflow_people_stand_at_distinct_positions_off_the_chairs() -> void:
	var rv: RoomVariants = _variants()
	for id: String in SEAT_ROOMS:
		for v: int in rv.count(id):
			var n: int = rv.seat_anchors(id, v).size()
			var plans := _plans(id, v, 20, 5)
			var xs: Dictionary = {}
			var standing: int = 0
			for p: Dictionary in plans:
				if bool(p["standing"]):
					standing += 1
				assert_bool(xs.has(float(p["x"]))).is_false()  # nobody stacks, seated or standing
				xs[float(p["x"])] = true
			assert_int(standing).is_equal(maxi(_sim_capacity(id) - n, 0))
			assert_int(xs.size()).is_equal(plans.size())


func test_standing_overflow_stays_inside_the_room_and_faces_the_centre() -> void:
	for slot: int in 12:
		var p := RoomVariants.seat_plan(slot, 3, 10, 9, PackedFloat32Array())
		assert_bool(bool(p["standing"])).is_true()
		assert_float(float(p["x"])).is_between(10.0, 19.0)
		if float(p["x"]) > 14.5:
			assert_bool(bool(p["faces_left"])).is_true()
		elif float(p["x"]) < 14.5:
			assert_bool(bool(p["faces_left"])).is_false()
