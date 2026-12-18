extends GdUnitTestSuite
## Shop clerks (owner request: nobody works in the shops). Story type: Logic (BLOCKING).
## Fixture bistro: windows 690-840 and 1050-1290, dwell 50, gap 210 > 60 (stints depend on shipped lead/tail/dwell).

const BAR_X: int = 20


func _model(staff: int) -> TowerModel:
	var d: Dictionary = VisitFixtures.catalog_dict()
	for f: Dictionary in d["facilities"] as Array:
		if f["id"] == "bistro":
			(f["sim"] as Dictionary)["staff"] = staff
	var m := TowerModel.new(FacilityCatalog.from_dict(d))
	m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, 1, SimFixtures.LOBBY_W))
	SimFixtures.add_stairs_chain(m, 1)
	assert(m.place("bistro", Vector2i(BAR_X, 1)) == TowerModel.Result.OK)
	return m


func _clerks(sim: Simulation) -> Array[Person]:
	var out: Array[Person] = []
	for uid: int in sim.person_ids():
		if sim.person(uid).role == "clerk":
			out.append(sim.person(uid))
	return out


func test_closed_before_lead_has_no_clerks() -> void:
	var sim: Simulation = VisitFixtures.make_sim(_model(2))
	SimFixtures.run_to(sim, 1, 500)
	assert_int(_clerks(sim).size()).is_equal(0)


func test_open_hours_have_clerks_standing_in_the_room() -> void:
	var sim: Simulation = VisitFixtures.make_sim(_model(2))
	SimFixtures.run_to(sim, 1, 720)
	var cl: Array[Person] = _clerks(sim)
	assert_int(cl.size()).is_equal(2)
	for p: Person in cl:
		assert_int(p.loc).is_equal(Person.Loc.HOME)
		assert_object(p.trip).is_null()
	var drawn: int = 0
	for v: PersonView in sim.people_views():
		if v.role == "clerk" and v.state == Person.State.USING:
			drawn += 1
	assert_int(drawn).is_equal(2)


func test_count_comes_from_data() -> void:
	var sim: Simulation = VisitFixtures.make_sim(_model(3))
	SimFixtures.run_to(sim, 1, 720)
	assert_int(_clerks(sim).size()).is_equal(3)
	var none: Simulation = VisitFixtures.make_sim(_model(0))
	SimFixtures.run_to(none, 1, 720)
	assert_int(_clerks(none).size()).is_equal(0)


func test_clerks_walk_in_from_the_street_and_out_again() -> void:
	var sim: Simulation = VisitFixtures.make_sim(_model(2))
	SimFixtures.run_to(sim, 1, 571)
	var cl: Array[Person] = _clerks(sim)
	assert_int(cl.size()).is_equal(2)
	var seg: Person.Seg = cl[0].trip.segs[0]
	assert_bool(absf(seg.x0 - cl[0].home_x) > 3.0).is_true()  # first piece is away from the room: spawned at the street
	SimFixtures.run_to(sim, 1, 906)
	for p: Person in _clerks(sim):
		assert_object(p.trip).is_not_null()  # walking out
	SimFixtures.run_to(sim, 1, 929)
	assert_int(_clerks(sim).size()).is_equal(0)


func test_long_gap_sends_clerks_out_and_back() -> void:
	var sim: Simulation = VisitFixtures.make_sim(_model(2))
	SimFixtures.run_to(sim, 1, 929)
	assert_int(_clerks(sim).size()).is_equal(0)
	SimFixtures.run_to(sim, 1, 1100)
	assert_int(_clerks(sim).size()).is_equal(2)


func test_short_gap_keeps_clerks() -> void:
	var fs := FacilitySim.from_dict({"staff": 1, "windows": [{"from": 600, "to": 700, "weight": 1.0}, {"from": 750, "to": 800, "weight": 1.0}]})
	var stints: Array[Vector2i] = fs.clerk_stints(false, 15, 15, 60)
	assert_int(stints.size()).is_equal(1)
	assert_int(stints[0].x).is_equal(585)
	assert_int(stints[0].y).is_equal(815)


func test_snack_bar_open_hours_from_data_every_day() -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/facilities.json"))
	var staff_by_id: Dictionary = {}
	for f: Variant in (raw as Dictionary)["facilities"]:
		var sd: Dictionary = (f as Dictionary).get("sim", {})
		if sd.has("staff"):
			staff_by_id[(f as Dictionary)["id"]] = FacilitySim.from_dict(sd)
	assert_int((staff_by_id["snack_bar"] as FacilitySim).staff).is_equal(1)
	assert_int((staff_by_id["boutique"] as FacilitySim).staff).is_equal(1)
	assert_int((staff_by_id["clinic"] as FacilitySim).staff).is_equal(1)
	assert_int((staff_by_id["bistro"] as FacilitySim).staff).is_equal(2)
	assert_int((staff_by_id["event_hall"] as FacilitySim).staff).is_equal(2)
	assert_int((staff_by_id["cinema"] as FacilitySim).staff).is_equal(2)
	var snack: FacilitySim = staff_by_id["snack_bar"]
	for weekend: bool in [false, true]:
		var st: Array[Vector2i] = snack.clerk_stints(weekend, 15, 15, 60)
		assert_int(st.size()).is_equal(1)
		assert_int(st[0].x).is_equal(615)  # 10:30 - 15
		assert_int(st[0].y).is_equal(915)  # 15:00 + 15


func test_clerks_are_not_population_or_census() -> void:
	var m: TowerModel = _model(2)
	var sim: Simulation = VisitFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 720)
	assert_int(_clerks(sim).size()).is_equal(2)
	var non_clerk: int = sim.person_ids().size() - 2
	assert_int(sim.population()).is_equal(non_clerk)
	assert_int(m.population()).is_equal(non_clerk)
	var c: Dictionary = sim._count_roles()
	assert_int(int(c["total"])).is_equal(int(c["worker"]) + int(c["resident"]) + int(c["guest"]) + int(c["visitor"]))
	var base: Simulation = VisitFixtures.make_sim(_model(0))
	SimFixtures.run_to(base, 1, 720)
	assert_int(int(sim._count_roles()["worker"])).is_equal(int(base._count_roles()["worker"]))
	assert_int(sim.population() - HotelFixtures.count_role(sim, "visitor")).is_equal(base.population() - HotelFixtures.count_role(base, "visitor"))


func test_save_round_trip_keeps_clerks() -> void:
	var m: TowerModel = _model(2)
	var sim: Simulation = VisitFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 573)  # mid walk-in
	var data: Variant = JSON.parse_string(JSON.stringify(sim.to_dict()))
	var back: Simulation = VisitFixtures.make_sim(m)
	assert_bool(back.load_dict(data as Dictionary)).is_true()
	assert_int(_clerks(back).size()).is_equal(2)
	assert_int(back.population()).is_equal(sim.population())
	SimFixtures.run_to(sim, 1, 720)
	SimFixtures.run_to(back, 1, 720)
	assert_int(_clerks(back).size()).is_equal(2)
	for p: Person in _clerks(back):
		assert_int(p.loc).is_equal(Person.Loc.HOME)
	SimFixtures.run_to(back, 1, 929)
	assert_int(_clerks(back).size()).is_equal(0)
	assert_int(back.population()).is_equal(HotelFixtures.count_role(back, "visitor"))


func test_visit_stint_covers_dwell_after_last_arrival_window() -> void:
	# Event-hall style: arrival window 1080-1170, dwell 120 -> customers leave by 1290; stint ends 1290 + tail.
	var fs := FacilitySim.from_dict({"staff": 2, "dwell_min": 120, "windows": [{"from": 1080, "to": 1170, "weight": 1.0}]})
	var stints: Array[Vector2i] = fs.clerk_stints(false, 120, 15, 60)
	assert_int(stints.size()).is_equal(1)
	assert_int(stints[0].x).is_equal(960)
	assert_int(stints[0].y).is_equal(1305)


func test_open_hours_stint_ignores_dwell() -> void:
	var fs := FacilitySim.from_dict({"staff": 1, "dwell_min": 99, "open_hours": [{"from": 630, "to": 900}]})
	var stints: Array[Vector2i] = fs.clerk_stints(false, 15, 15, 60)
	assert_int(stints[0].y).is_equal(915)


func test_shipped_lead_covers_a_lift_trip_to_the_shop_before_opening() -> void:
	# Bistro on floor 1 via the fixture: the clerk must be standing in the room by the first window start.
	var sim: Simulation = VisitFixtures.make_sim(_model(2))
	var first: int = (sim._fsim("bistro").windows[0] as Dictionary)["from"]
	SimFixtures.run_to(sim, 1, first)
	var cl: Array[Person] = _clerks(sim)
	assert_int(cl.size()).is_equal(2)
	for p: Person in cl:
		assert_int(p.loc).is_equal(Person.Loc.HOME)
		assert_object(p.trip).is_null()
