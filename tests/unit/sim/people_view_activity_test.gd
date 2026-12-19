extends GdUnitTestSuite
## people_view_rows activity field (index 6): 0 none, 1 work, 2 eat, 3 rest, from the facility being USED
## (table: assets/data/simulation.json "activity"). Art picks work/eat/rest frames from it.

const FULL := Rect2(-1000.0, -1000.0, 4000.0, 4000.0)
const ACTIVITY_INDEX := 6
const ARRIVE_INDEX := 7


func _add_facility(sim: Simulation, uid: int, def_id: String) -> void:
	var pl := TowerModel.Placement.new()
	pl.uid = uid
	pl.def_id = def_id
	sim.model._placements[uid] = pl


func _person(sim: Simulation, uid: int, fac_uid: int, at_home: bool, kind: Person.State) -> void:
	var t: float = sim.clock.time_minutes()
	var p := Person.new()
	p.uid = uid
	p.role = "office_worker"
	p.home_floor = 2
	p.home_x = float(uid)
	p.home_uid = fac_uid
	p.loc = Person.Loc.HOME
	if not at_home:
		var tr := Person.Trip.new()
		tr.add(kind, t - 2.0, t + 5.0, 2, p.home_x, p.home_x, fac_uid)
		p.trip = tr
	sim._persons[uid] = p
	sim._floor_index_dirty = true


func _activity_of(sim: Simulation, uid: int) -> int:
	var rows := PackedFloat32Array()
	var n := sim.people_view_rows(FULL, rows)
	for i in n:
		if int(rows[i * Simulation.VIEW_ROW_STRIDE + 5]) == uid:
			return int(rows[i * Simulation.VIEW_ROW_STRIDE + ACTIVITY_INDEX])
	return -1


func test_stride_is_eight_and_activity_is_index_six() -> void:
	assert_int(Simulation.VIEW_ROW_STRIDE).is_equal(8)
	assert_int(ACTIVITY_INDEX).is_equal(6)


func test_using_facility_maps_to_activity() -> void:
	var sim := PeopleSynth.make_sim()
	_add_facility(sim, 100, "office")
	_add_facility(sim, 101, "snack_bar")
	_add_facility(sim, 102, "apartment")
	_add_facility(sim, 103, "mystery_room")
	_person(sim, 1, 100, false, Person.State.USING)
	_person(sim, 2, 101, false, Person.State.USING)
	_person(sim, 3, 102, false, Person.State.USING)
	_person(sim, 4, 103, false, Person.State.USING)
	assert_int(_activity_of(sim, 1)).is_equal(1)
	assert_int(_activity_of(sim, 2)).is_equal(2)
	assert_int(_activity_of(sim, 3)).is_equal(3)
	assert_int(_activity_of(sim, 4)).is_equal(0)  # unknown id falls back to 0


func test_at_home_without_trip_uses_home_facility() -> void:
	var sim := PeopleSynth.make_sim()
	_add_facility(sim, 102, "condo")
	_person(sim, 5, 102, true, Person.State.USING)
	assert_int(_activity_of(sim, 5)).is_equal(3)


func test_walking_and_queuing_read_zero_even_at_a_facility() -> void:
	var sim := PeopleSynth.make_sim()
	_add_facility(sim, 100, "office")
	_person(sim, 6, 100, false, Person.State.WALKING)
	_person(sim, 7, 100, false, Person.State.QUEUING)
	assert_int(_activity_of(sim, 6)).is_equal(0)
	assert_int(_activity_of(sim, 7)).is_equal(0)


func _arrive_of(sim: Simulation, uid: int) -> float:
	var rows := PackedFloat32Array()
	var n := sim.people_view_rows(FULL, rows)
	for i in n:
		if int(rows[i * Simulation.VIEW_ROW_STRIDE + 5]) == uid:
			return rows[i * Simulation.VIEW_ROW_STRIDE + ARRIVE_INDEX]
	return -999.0


func test_row_arrival_field_is_home_since_when_at_home_else_minus_one() -> void:
	var sim := PeopleSynth.make_sim()
	_add_facility(sim, 100, "apartment")
	_person(sim, 1, 100, true, Person.State.USING)
	_person(sim, 2, 100, false, Person.State.WALKING)
	(sim._persons[1] as Person).home_since = 1250.0
	(sim._persons[2] as Person).home_since = 1250.0
	assert_float(_arrive_of(sim, 1)).is_equal(1250.0)
	assert_float(_arrive_of(sim, 2)).is_equal(-1.0)
