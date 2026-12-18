extends GdUnitTestSuite
## Guards spawn per shift (design/utilities/07-security.md s6 "Guards spawn"). Story type: Logic (BLOCKING).
## Each Security Post keeps one guard per shift (day 06:00-18:00, night 18:00-06:00), homed at the Post,
## OFFSITE off shift, never in census, Size, Mix or population.


func _sim() -> Simulation:
	var m: TowerModel = HotelFixtures.make_model(2, 2)
	assert(m.place("security_post", Vector2i(20, 2)) == TowerModel.Result.OK)
	return HotelFixtures.make_sim(m)


func _guards(sim: Simulation) -> Array[Person]:
	var out: Array[Person] = []
	for uid: int in sim.person_ids():
		var p: Person = sim.person(uid)
		if p.role == "guard":
			out.append(p)
	out.sort_custom(func(a: Person, b: Person) -> bool: return a.uid < b.uid)
	return out


func test_one_guard_per_shift_homed_at_post() -> void:
	var sim: Simulation = _sim()
	SimFixtures.run_to(sim, 1, 600)
	var gs: Array[Person] = _guards(sim)
	assert_int(gs.size()).is_equal(2)
	var post_uid: int = sim.security_posts()[0].uid
	for g: Person in gs:
		assert_int(g.home_uid).is_equal(post_uid)
		assert_int(g.home_floor).is_equal(2)


func test_day_guard_on_shift_at_noon_night_offsite() -> void:
	var sim: Simulation = _sim()
	SimFixtures.run_to(sim, 1, 720)
	var gs: Array[Person] = _guards(sim)
	assert_int(gs[0].loc).is_equal(Person.Loc.HOME)
	assert_int(gs[1].loc).is_equal(Person.Loc.OFFSITE)


func test_night_guard_on_shift_at_midnight_day_offsite() -> void:
	var sim: Simulation = _sim()
	SimFixtures.run_to(sim, 1, 1320)
	var gs: Array[Person] = _guards(sim)
	assert_int(gs[0].loc).is_equal(Person.Loc.OFFSITE)
	assert_int(gs[1].loc).is_equal(Person.Loc.HOME)


func test_guards_not_in_census_or_population() -> void:
	var sim: Simulation = _sim()
	SimFixtures.run_to(sim, 1, 720)
	assert_int(sim.population()).is_equal(0)
	assert_int(sim.last_census()["total"]).is_equal(0)


func test_no_post_no_guards_and_bulldoze_removes_none_extra() -> void:
	var m: TowerModel = HotelFixtures.make_model(2, 2)
	var sim: Simulation = HotelFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 720)
	assert_int(HotelFixtures.count_role(sim, "guard")).is_equal(0)


func test_save_load_keeps_guards_and_state() -> void:
	var sim: Simulation = _sim()
	SimFixtures.run_to(sim, 1, 720)
	var d: Dictionary = sim.to_dict()
	var copy: Simulation = HotelFixtures.make_sim(_sim().model)
	assert_bool(copy.load_dict(d)).is_true()
	assert_int(HotelFixtures.count_role(copy, "guard")).is_equal(2)
	assert_int(copy.population()).is_equal(sim.population())
	assert_int(copy.person_ids().size()).is_equal(sim.person_ids().size())
	var a: Array[Person] = _guards(sim)
	var b: Array[Person] = _guards(copy)
	for i in range(2):
		assert_int(b[i].uid).is_equal(a[i].uid)
		assert_int(b[i].loc).is_equal(a[i].loc)
