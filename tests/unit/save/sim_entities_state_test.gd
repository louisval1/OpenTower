extends GdUnitTestSuite
## to_dict()/load_dict() of people, lifts and facilities state (SaveSystem sections): canonical JSON
## round trips on populated states, and rejection of bad data that leaves state unchanged.
## Story type: Logic (BLOCKING).

const SHAFT_X: int = 12


func _canon(d: Variant) -> String:
	return JSON.stringify(d, "", true)


## Round trip through real JSON text, as a save file does (ints come back as floats).
func _through_json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d)) as Dictionary


## 8-floor tower, one 2-car shaft, one office on floor 6; runs until somebody is riding or waiting.
func _busy_sim() -> Simulation:
	var m: TowerModel = SimFixtures.make_tower(8)
	var uid: int = LiftFixtures.place(m, SHAFT_X, 8)
	assert_int(m.set_shaft_cars(uid, 2)).is_equal(TowerModel.Result.OK)
	assert_int(m.place("office", Vector2i(30, 6))).is_equal(TowerModel.Result.OK)
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 360)
	for i: int in range(240):
		SimFixtures.run(sim, 1)
		if sim.lifts.rides_in_flight() >= 1 and _any_run(sim):
			return sim
	return sim


func _any_run(sim: Simulation) -> bool:
	for uid: int in sim._persons:
		if (sim._persons[uid] as Person).run != null:
			return true
	return false


## A second simulation over a copy of the first one's tower.
func _twin(sim: Simulation) -> Simulation:
	var m2: TowerModel = SimFixtures.make_tower(8)
	assert_bool(m2.load_dict(_through_json(sim.model.to_dict()))).is_true()
	return SimFixtures.make_sim(m2)


func test_busy_sim_fixture_has_people_runs_and_queues() -> void:
	var sim: Simulation = _busy_sim()
	assert_int(sim.population()).is_greater(0)
	assert_bool(_any_run(sim)).is_true()
	assert_int(sim.lifts.rides_in_flight()).is_greater(0)


func test_people_round_trip_canonical_json() -> void:
	var sim: Simulation = _busy_sim()
	var saved: Dictionary = _through_json(sim._people_to_dict())
	var twin: Simulation = _twin(sim)
	assert_bool(twin._people_load_dict(saved)).is_true()
	assert_str(_canon(twin._people_to_dict())).is_equal(_canon(sim._people_to_dict()))
	assert_int(twin.population()).is_equal(sim.population())
	assert_int(twin.crowd.total()).is_equal(sim.crowd.total())
	assert_bool(_any_run(twin)).is_true()


func test_lifts_round_trip_canonical_json() -> void:
	var sim: Simulation = _busy_sim()
	var saved: Dictionary = _through_json(sim._lifts_to_dict())
	var twin: Simulation = _twin(sim)
	assert_bool(twin._lifts_load_dict(saved)).is_true()
	assert_str(_canon(twin._lifts_to_dict())).is_equal(_canon(sim._lifts_to_dict()))
	assert_int(twin.lifts.rides_in_flight()).is_equal(sim.lifts.rides_in_flight())
	var uid: int = sim.lifts.shaft_uids()[0]
	assert_int(twin.lifts.shaft(uid).cars.size()).is_equal(2)


func test_facilities_round_trip_canonical_json() -> void:
	var sim: Simulation = _busy_sim()
	var saved: Dictionary = _through_json(sim._facilities_to_dict())
	var twin: Simulation = _twin(sim)
	assert_bool(twin._facilities_load_dict(saved)).is_true()
	assert_str(_canon(twin._facilities_to_dict())).is_equal(_canon(sim._facilities_to_dict()))
	var office: int = sim.model.placement_at(Vector2i(30, 6)).uid
	assert_int(twin.facility_state(office).completed).is_equal(sim.facility_state(office).completed)
	assert_int((saved["states"] as Array).size()).is_greater(0)


func test_stairs_pool_and_seat_pool_round_trip() -> void:
	var pool := ServerPool.new(2)
	pool.reserve(10.0, 5.0)
	pool.reserve(10.0, 5.0)
	pool.reserve(10.0, 5.0)
	var copy := ServerPool.new(1)
	assert_bool(copy.load_dict(_through_json(pool.to_dict()))).is_true()
	assert_int(copy.capacity()).is_equal(2)
	assert_str(_canon(copy.to_dict())).is_equal(_canon(pool.to_dict()))
	assert_float(copy.peek_wait(10.0, 5.0)).is_equal(pool.peek_wait(10.0, 5.0))


func test_person_round_trip_and_bad_data() -> void:
	var sim: Simulation = _busy_sim()
	var src: Person = null
	for uid: int in sim._persons:
		var p: Person = sim._persons[uid] as Person
		if p.trip != null and not p.buckets.is_empty():
			src = p
			break
	if src == null:
		src = sim._persons[sim._persons.keys()[0]] as Person
	var copy := Person.new()
	assert_bool(copy.load_dict(_through_json(src.to_dict()))).is_true()
	assert_str(_canon(copy.to_dict())).is_equal(_canon(src.to_dict()))
	var before: String = _canon(copy.to_dict())
	var bad: Dictionary = src.to_dict()
	bad["stress"] = "high"
	assert_bool(copy.load_dict(bad)).is_false()
	bad = src.to_dict()
	bad["loc"] = 9
	assert_bool(copy.load_dict(bad)).is_false()
	bad = src.to_dict()
	bad.erase("trip")
	assert_bool(copy.load_dict(bad)).is_false()
	bad = src.to_dict()
	bad["trip"] = {"segs": [{"kind": 99}], "phase_crowd": 0.0}
	assert_bool(copy.load_dict(bad)).is_false()
	assert_str(_canon(copy.to_dict())).is_equal(before)


func test_people_bad_data_leaves_state_unchanged() -> void:
	var sim: Simulation = _busy_sim()
	var before: String = _canon(sim._people_to_dict())
	var bad: Dictionary = sim._people_to_dict()
	(bad["persons"] as Array)[0]["stress"] = null
	assert_bool(sim._people_load_dict(bad)).is_false()
	bad = sim._people_to_dict()
	bad["next_person_uid"] = 1
	assert_bool(sim._people_load_dict(bad)).is_false()
	bad = sim._people_to_dict()
	bad["queue"] = [[1, [{"kind": 77}]]]
	assert_bool(sim._people_load_dict(bad)).is_false()
	bad = sim._people_to_dict()
	bad.erase("crowd")
	assert_bool(sim._people_load_dict(bad)).is_false()
	assert_bool(sim._people_load_dict({})).is_false()
	assert_str(_canon(sim._people_to_dict())).is_equal(before)


func test_lifts_bad_data_leaves_state_unchanged() -> void:
	var sim: Simulation = _busy_sim()
	var before: String = _canon(sim._lifts_to_dict())
	var bad: Dictionary = sim._lifts_to_dict()
	(bad["shafts"] as Array)[0]["mode"] = "turbo"
	assert_bool(sim._lifts_load_dict(bad)).is_false()
	bad = sim._lifts_to_dict()
	(bad["shafts"] as Array)[0]["cars"][0]["state"] = 42
	assert_bool(sim._lifts_load_dict(bad)).is_false()
	bad = sim._lifts_to_dict()
	bad["rides"] = [[1]]
	assert_bool(sim._lifts_load_dict(bad)).is_false()
	bad = sim._lifts_to_dict()
	bad.erase("pending")
	assert_bool(sim._lifts_load_dict(bad)).is_false()
	assert_str(_canon(sim._lifts_to_dict())).is_equal(before)


func test_facilities_bad_data_leaves_state_unchanged() -> void:
	var sim: Simulation = _busy_sim()
	var before: String = _canon(sim._facilities_to_dict())
	var bad: Dictionary = sim._facilities_to_dict()
	(bad["states"] as Array)[0][1]["grade"] = 17
	assert_bool(sim._facilities_load_dict(bad)).is_false()
	bad = sim._facilities_to_dict()
	(bad["states"] as Array)[0][1]["occupied"] = "yes"
	assert_bool(sim._facilities_load_dict(bad)).is_false()
	bad = sim._facilities_to_dict()
	bad["stairs_pools"] = [[1, {"slots": [["x"]]}]]
	assert_bool(sim._facilities_load_dict(bad)).is_false()
	assert_str(_canon(sim._facilities_to_dict())).is_equal(before)


func test_lift_queue_round_trip_drops_tombstones_and_rebuilds_index() -> void:
	var q := LiftQueue.new()
	q.push(5, 3, 10)
	q.push(6, 4, 11)
	q.push(7, 2, 12)
	q.remove(6)
	var copy := LiftQueue.new()
	assert_bool(copy.load_dict(_through_json(q.to_dict()))).is_true()
	assert_int(copy.size()).is_equal(2)
	assert_bool(copy.has(6)).is_false()
	assert_bool(copy.has(7)).is_true()
	assert_int(copy.pop().uid).is_equal(5)
	assert_int(copy.pop().uid).is_equal(7)
	assert_bool(LiftQueue.new().load_dict({"entries": [[1, 2, 3], [1, 4, 5]]})).is_false()
	assert_bool(LiftQueue.new().load_dict({"entries": [[1, 2]]})).is_false()


func test_lift_car_round_trip_and_bad_data() -> void:
	var car := LiftCar.new()
	car.idx = 1
	car.floor = 4
	car.dir = -1
	car.state = LiftCar.State.LOADING
	car.target = 2
	car.nonstop = true
	var r := LiftCar.Rider.new()
	r.uid = 9
	r.dest = 1
	r.requested = 0
	r.board_step = 33
	car.riders.append(r)
	var copy := LiftCar.new()
	assert_bool(copy.load_dict(_through_json(car.to_dict()))).is_true()
	assert_str(_canon(copy.to_dict())).is_equal(_canon(car.to_dict()))
	var bad: Dictionary = car.to_dict()
	bad["riders"] = [[1, 2, 3]]
	assert_bool(copy.load_dict(bad)).is_false()
	assert_int(copy.riders.size()).is_equal(1)


func test_crowd_map_round_trip_and_bucket_mismatch() -> void:
	var c := CrowdMap.new(4)
	c.enter(2, 5.0)
	c.enter(2, 6.0)
	c.enter(3, 1.0)
	var copy := CrowdMap.new(4)
	assert_bool(copy.load_dict(_through_json(c.to_dict()))).is_true()
	assert_str(_canon(copy.to_dict())).is_equal(_canon(c.to_dict()))
	assert_int(copy.count_at(2, 5.0)).is_equal(2)
	assert_bool(CrowdMap.new(8).load_dict(c.to_dict())).is_false()
	assert_bool(CrowdMap.new(4).load_dict({"bucket_cells": 4, "counts": [[1, 2, 0]]})).is_false()


func test_facility_sim_and_lift_config_round_trip() -> void:
	var fs: FacilitySim = FacilitySim.from_dict({"role": "resident", "occupants": 3, "rent_per_quarter": 900,
			"seats": 4})
	var fs2 := FacilitySim.new()
	assert_bool(fs2.load_dict(_through_json(fs.to_dict()))).is_true()
	assert_str(_canon(fs2.to_dict())).is_equal(_canon(fs.to_dict()))
	assert_bool(fs2.load_dict({"role": 5})).is_false()
	var cfg: LiftConfig = SimFixtures.make_config().lifts
	var cfg2 := LiftConfig.new()
	assert_bool(cfg2.load_dict(_through_json(cfg.to_dict()))).is_true()
	assert_str(_canon(cfg2.to_dict())).is_equal(_canon(cfg.to_dict()))
	assert_int(cfg2.blocks.size()).is_equal(cfg.blocks.size())
	assert_bool(LiftConfig.new().load_dict({})).is_false()
	assert_bool(cfg2.load_dict({"step_seconds": 5})).is_false()
	assert_str(_canon(cfg2.to_dict())).is_equal(_canon(cfg.to_dict()))


func test_facility_state_round_trip_and_bad_data() -> void:
	var fs := FacilityState.new()
	fs.uid = 4
	fs.def_id = "office"
	fs.tenants = [11, 12]
	fs.occupied = true
	fs.grade = FacilityState.Grade.AMBER
	fs.vacancy = FacilityState.Vacancy.NONE
	fs.room = FacilityState.Room.DIRTY
	fs.peak_sum = 12.5
	fs.failed_trips = 3
	fs.reset_quarter()
	fs.wait_minutes = 7.25
	var copy := FacilityState.new()
	assert_bool(copy.load_dict(_through_json(fs.to_dict()))).is_true()
	assert_str(_canon(copy.to_dict())).is_equal(_canon(fs.to_dict()))
	assert_int(copy.last_causes["failed_trips"]).is_equal(3)
	var bad: Dictionary = fs.to_dict()
	bad["tenants"] = ["a"]
	assert_bool(copy.load_dict(bad)).is_false()
	assert_str(_canon(copy.to_dict())).is_equal(_canon(fs.to_dict()))


func test_route_leg_and_route_round_trip() -> void:
	var r := RoutePlanner.Route.new()
	r.ok = true
	var l := RoutePlanner.Leg.new()
	l.kind = RoutePlanner.Leg.Kind.LIFT
	l.floor_index = 1
	l.floor_to = 6
	l.shaft_uid = 3
	l.minutes = 2.5
	r.legs.append(l)
	r.minutes = 4.0
	var r2: RoutePlanner.Route = RoutePlanner.Route.from_dict(_through_json(r.to_dict()))
	assert_object(r2).is_not_null()
	assert_str(_canon(r2.to_dict())).is_equal(_canon(r.to_dict()))
	assert_object(RoutePlanner.Route.from_dict({"ok": 1})).is_null()


func test_home_since_round_trips_and_old_saves_default_to_unknown() -> void:
	var p := Person.new()
	p.uid = 5
	p.home_since = 1234.0
	var q := Person.new()
	assert_bool(q.load_dict(_through_json(p.to_dict()))).is_true()
	assert_float(q.home_since).is_equal(1234.0)
	var old: Dictionary = _through_json(p.to_dict())
	old.erase("home_since")
	var r := Person.new()
	assert_bool(r.load_dict(old)).is_true()
	assert_float(r.home_since).is_equal(-1.0)
