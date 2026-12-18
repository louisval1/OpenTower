extends GdUnitTestSuite
## Visitors: roll, arrival, dwell, income, relief, caps, census (spec m5 3.5). Story type: Logic (BLOCKING).

const DAY1: int = 1440


func _bar_uid(m: TowerModel) -> int:
	return m.placement_at(Vector2i(VisitFixtures.BAR_X, 1)).uid


func test_day_roll_serves_visitors_and_posts_income() -> void:
	var m: TowerModel = VisitFixtures.make_model()
	var sim: Simulation = VisitFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 1439)
	var fs: FacilityState = sim.facility_state(_bar_uid(m))
	assert_int(fs.wanted).is_equal(11)  # round(40 * 0.3 * 0.95 grey) = 11 -> 5 + 6
	assert_int(fs.visits_served + fs.visits_lost + fs.visits_gave_up).is_equal(11)
	assert_int(fs.visits_served).is_greater(0)
	assert_int(sim.current_ledger().visit_sales).is_equal(fs.visits_served * 36)
	assert_int(HotelFixtures.count_role(sim, "visitor")).is_equal(0)  # all walked out
	assert_int(sim.population()).is_equal(0)


func test_visit_runs_are_deterministic() -> void:
	var a: Simulation = VisitFixtures.make_sim(VisitFixtures.make_model())
	var b: Simulation = VisitFixtures.make_sim(VisitFixtures.make_model())
	SimFixtures.run_to(a, 1, 1300)
	SimFixtures.run_to(b, 1, 1300)
	assert_int(a.current_ledger().visit_sales).is_equal(b.current_ledger().visit_sales)
	assert_int(a._next_person_uid).is_equal(b._next_person_uid)


func test_unreachable_facility_loses_all_visits_with_no_income() -> void:
	var m: TowerModel = VisitFixtures.make_model()
	m.bulldoze(Vector2i(SimFixtures.STAIRS_EVEN_X, 0))
	var sim: Simulation = VisitFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 1439)
	var fs: FacilityState = sim.facility_state(_bar_uid(m))
	assert_int(fs.wanted).is_equal(11)
	assert_int(fs.visits_lost).is_equal(11)
	assert_int(sim.current_ledger().visit_sales).is_equal(0)


func test_concurrent_cap_defers_arrivals() -> void:
	var m: TowerModel = VisitFixtures.make_model()
	var sim: Simulation = VisitFixtures.make_sim(m, {"visits": {"visitors_max_concurrent": 1}})
	SimFixtures.run_to(sim, 1, 1439)
	var fs: FacilityState = sim.facility_state(_bar_uid(m))
	assert_int(fs.visits_deferred).is_greater(0)
	assert_int(fs.visits_lost).is_equal(0)


func test_bulldoze_removes_visitors_without_income() -> void:
	var m: TowerModel = VisitFixtures.make_model()
	var sim: Simulation = VisitFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 700)
	var uid: int = _bar_uid(m)
	m.bulldoze(Vector2i(VisitFixtures.BAR_X, 1))
	sim.sync_with_model()
	assert_int(HotelFixtures.count_role(sim, "visitor")).is_equal(0)
	SimFixtures.run(sim, 200)
	assert_int(HotelFixtures.count_role(sim, "visitor")).is_equal(0)
	assert_int(sim.population()).is_equal(0)
	assert_object(sim.facility_state(uid)).is_null()


func test_visitors_weigh_a_quarter_in_the_census() -> void:
	var sim: Simulation = VisitFixtures.make_sim(VisitFixtures.make_model())
	sim._visitors_served_day = 40
	var c: Dictionary = sim._count_roles()
	assert_int(c["visitor"]).is_equal(10)
	assert_int(c["total"]).is_equal(10)


func test_relief_lowers_stress_once_and_grey_under_min_samples() -> void:
	var sim: Simulation = VisitFixtures.make_sim(VisitFixtures.make_model())
	var fs := FacilityState.new()
	fs.wanted = 19
	assert_int(Evaluation.evaluate_visit(fs, sim.config)).is_equal(FacilityState.Grade.GREY)
	fs.wanted = 20
	fs.visits_served = 20
	fs.samples = 20
	fs.peak_sum = 200.0
	assert_int(Evaluation.evaluate_visit(fs, sim.config)).is_equal(FacilityState.Grade.GREEN)  # 0.6*90 + 40


func test_red_twice_does_not_vacate_visit_facility() -> void:
	var m: TowerModel = VisitFixtures.make_model()
	var sim: Simulation = VisitFixtures.make_sim(m)
	var fs: FacilityState = sim._state_for(m.placement_at(Vector2i(VisitFixtures.BAR_X, 1)))
	for q: int in 2:  # two red quarters: a tenant facility would leave, a visit facility stays
		fs.wanted = 30
		fs.visits_served = 0
		fs.samples = 30
		fs.peak_sum = 30.0 * 90.0  # high stress and no service -> red
		sim._settle_quarter(4 * (q + 1))
		assert_int(fs.grade).is_equal(FacilityState.Grade.RED)
	assert_int(fs.red_streak).is_greater_equal(2)
	assert_bool(sim._live.has(fs.uid)).is_true()
	assert_object(m.placement_at(Vector2i(VisitFixtures.BAR_X, 1))).is_not_null()


func _quarter_upkeep(with_plant: bool) -> int:
	var m := TowerModel.new(FacilityCatalog.from_dict(VisitFixtures.catalog_dict()))
	m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, 1, SimFixtures.LOBBY_W))
	SimFixtures.add_stairs_chain(m, 1)
	if with_plant:
		assert_int(m.place("recycling_plant", Vector2i(16, 1))).is_equal(TowerModel.Result.OK)
	var sim: Simulation = VisitFixtures.make_sim(m)
	sim._last_census = {"total": 5000}
	sim._settle_quarter(4)
	return sim.ledgers().back().upkeep


func test_recycling_plant_halves_growth_in_ledger() -> void:
	# size 5000: no plant -> mult 1 + 0.05 * 3.8 = 1.19; one plant cuts 0.5 * 4000/5000 = 0.4 -> 1.114.
	# The plant itself (3000) is not scaled. Rounding allows 1 gold of slack.
	var raw: float = float(_quarter_upkeep(false)) / 1.19
	var expected: int = roundi(raw * 1.114) + 3000
	assert_int(_quarter_upkeep(true)).is_between(expected - 3, expected + 3)


## Visitors are drawn inside the shop during their dwell (not OFFSITE), at the shop's floor/x, and gone after.
func test_visitor_is_drawn_inside_shop_during_dwell() -> void:
	var m: TowerModel = VisitFixtures.make_model()
	var sim: Simulation = VisitFixtures.make_sim(m)
	var uid: int = _bar_uid(m)
	var seen_dwell: bool = false
	var seen_in_room: bool = false
	for minute: int in range(600, 1439):
		SimFixtures.run_to(sim, 1, minute)
		for p: Person in sim._persons.values():
			if p.role != "visitor" or p.guest_phase != 2 or p.trip != null:
				continue
			seen_dwell = true
			var v: PersonView = sim.person_view(p.uid)
			if v.state == Person.State.USING and v.facility_uid == uid and v.floor_index == 1:
				seen_in_room = true
		if seen_in_room:
			break
	assert_bool(seen_dwell).is_true()
	assert_bool(seen_in_room).is_true()
	var rows := PackedFloat32Array()
	assert_int(sim.people_view_rows(Rect2(0, 0, 200, 5), rows)).is_greater(0)
	SimFixtures.run_to(sim, 1, 1439)
	assert_int(HotelFixtures.count_role(sim, "visitor")).is_equal(0)
	assert_int(sim.people_views().size()).is_equal(0)


func test_dwelling_visitors_drawn_are_capped_at_visit_seats() -> void:
	var m: TowerModel = VisitFixtures.make_model()
	var sim: Simulation = VisitFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 1)
	var fs: FacilityState = sim.facility_state(_bar_uid(m))
	var cap: int = sim._fsim(fs.def_id).visit_seats
	for i: int in range(cap + 5):
		var p := Person.new()
		p.uid = 9000 + i
		p.role = "visitor"
		p.home_uid = fs.uid
		p.home_floor = 1
		p.home_x = 25.0
		p.guest_phase = 2
		sim._persons[p.uid] = p
	sim._floor_index_dirty = true
	var rows := PackedFloat32Array()
	assert_int(sim.people_view_rows(Rect2(0, 0, 200, 5), rows)).is_equal(cap)
