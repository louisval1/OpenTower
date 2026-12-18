extends GdUnitTestSuite
## Two-clock pace R4 (design/quick-specs/two-clock-pace.md sections 5 and 8): arrive-by departures,
## the lunch reach rule and the desk-lunch rule. Story type: Logic (BLOCKING).

const FLOORS: int = 60
const FUNDS: int = 5000000
const DAY: int = 1
const SLOW_LIFT: Dictionary = {"lifts": {"floor_steps": 6}}  ## 30 s per floor: a long trip
const ARRIVE_BY: Dictionary = {"schedules": {"commute_earliest": 300, "arrive_by_margin": 1.2,
		"arrive_by_events": ["arrive"]}}


## Floors 1..office_floor over the lobby, one 100-floor-capable lift shaft (the fixture lift stops at 30).
func _tower(office_floor: int) -> TowerModel:
	var cat: Dictionary = SimFixtures.catalog_dict(FUNDS)
	for f: Dictionary in (cat["facilities"] as Array):
		if f["id"] == "lift":
			f["floors_max"] = 100
	var m := TowerModel.new(FacilityCatalog.from_dict(cat))
	for f: int in range(1, office_floor + 1):
		m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, f, SimFixtures.LOBBY_W))
	var shaft: int = LiftFixtures.place(m, LiftFixtures.SHAFT_X, office_floor + 1)
	m.set_shaft_cars(shaft, 2)
	assert_int(m.place("office", Vector2i(30, office_floor))).is_equal(TowerModel.Result.OK)
	return m


func _office(m: TowerModel) -> TowerModel.Placement:
	for pl: TowerModel.Placement in m.placements():
		if pl.def_id == "office":
			return pl
	return null


func _first_arrival(sim: Simulation, uid: int) -> int:
	var start: int = DAY * sim.config.minutes_per_day
	SimFixtures.run_to(sim, DAY, 0)
	var fs: FacilityState = sim.facility_state(uid)
	for m: int in range(start, start + sim.config.minutes_per_day):
		sim.step_minute()
		for tuid: int in fs.tenants:
			if sim.person(tuid).loc == Person.Loc.HOME:
				return sim.clock.minute
	return -1


func test_floor_60_worker_arrives_by_nine_in_an_empty_tower() -> void:
	var m: TowerModel = _tower(FLOORS)
	var sim: Simulation = SimFixtures.make_sim(m, _with(ARRIVE_BY))
	var office: TowerModel.Placement = _office(m)
	var t: int = _first_arrival(sim, office.uid)
	var nine: int = DAY * 1440 + 540
	assert_bool(t > 0).is_true()
	assert_bool(t <= nine + 1).is_true()  # +1: the sub-minute departure offset rounds into the next step
	assert_bool(t >= DAY * 1440 + 300).is_true()  # never before commute_earliest


func test_without_arrive_by_the_same_worker_is_late() -> void:
	var m: TowerModel = _tower(FLOORS)
	var sim: Simulation = SimFixtures.make_sim(m, SLOW_LIFT)
	var office: TowerModel.Placement = _office(m)
	var t: int = _first_arrival(sim, office.uid)
	assert_bool(t > DAY * 1440 + 540).is_true()


func test_departure_is_early_deterministic_and_bounded() -> void:
	var m: TowerModel = _tower(FLOORS)
	var a: Simulation = SimFixtures.make_sim(m, _with(ARRIVE_BY))
	var b: Simulation = SimFixtures.make_sim(_tower(FLOORS), _with(ARRIVE_BY))
	var pa: Person = _worker_after_move_in(a)
	var pb: Person = _worker_after_move_in(b)
	var target: int = a.config.event_minute(pa.uid, DAY, 0, a.config.events_for("office_worker", false)[0])
	var dep: int = a._arrive_by_departure(pa, DAY, target, "arrive", DAY * 1440)
	assert_int(dep).is_equal(b._arrive_by_departure(pb, DAY, target, "arrive", DAY * 1440))
	assert_bool(dep < target).is_true()
	assert_bool(dep >= DAY * 1440 + 300).is_true()
	assert_int(a._arrive_by_departure(pa, DAY, target, "lunch", DAY * 1440)).is_equal(target)  # not an arrive-by event


func test_departure_clamps_to_commute_earliest() -> void:
	var m: TowerModel = _tower(FLOORS)
	var sim: Simulation = SimFixtures.make_sim(m, _with({"schedules": {"commute_earliest": 500,
			"arrive_by_events": ["arrive"]}}))
	var p: Person = _worker_after_move_in(sim)
	var target: int = DAY * 1440 + 530
	assert_int(sim._arrive_by_departure(p, DAY, target, "arrive", DAY * 1440)).is_equal(DAY * 1440 + 500)
	# the earliest bound never pushes the departure past the target itself
	assert_int(sim._arrive_by_departure(p, DAY, DAY * 1440 + 400, "arrive", DAY * 1440)).is_equal(DAY * 1440 + 400)


func _worker_after_move_in(sim: Simulation) -> Person:
	SimFixtures.run(sim, 120)
	for uid: int in sim._persons:
		return sim.person(uid)
	return null


func _with(extra: Dictionary) -> Dictionary:
	var d: Dictionary = SLOW_LIFT.duplicate(true)
	for k: String in extra:
		if d.has(k):
			(d[k] as Dictionary).merge(extra[k] as Dictionary, true)
		else:
			d[k] = extra[k]
	return d
