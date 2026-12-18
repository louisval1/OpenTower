extends GdUnitTestSuite
## 22:00 census. Story type: Logic (BLOCKING).


func _tower() -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	m.place("office", Vector2i(20, 2))
	m.place("office", Vector2i(24, 2))
	m.place("apartment", Vector2i(20, 1))
	return m


func test_counts_workers_and_residents_at_2200() -> void:
	var sim: Simulation = PrestigeFixtures.make_sim(_tower())
	SimFixtures.run_to(sim, 1, 1319)
	assert_int(sim.last_census()["total"]).is_equal(14)  # day 0 census: first tenants move in 10-30 min after the build
	assert_int(sim.last_census()["day"]).is_equal(0)
	SimFixtures.run_to(sim, 1, 1321)
	var c: Dictionary = sim.last_census()
	assert_int(c["day"]).is_equal(1)
	assert_int(c["worker"]).is_equal(12)
	assert_int(c["resident"]).is_equal(2)
	assert_int(c["guest"]).is_equal(0)
	assert_int(c["visitor"]).is_equal(0)
	assert_int(c["total"]).is_equal(14)


func test_weekend_still_counts_roster() -> void:
	var sim: Simulation = PrestigeFixtures.make_sim(_tower())
	SimFixtures.run_to(sim, 3, 1321)
	assert_int(sim.last_census()["day"]).is_equal(3)
	assert_int(sim.last_census()["worker"]).is_equal(12)


func test_staff_are_not_counted() -> void:
	var sim: Simulation = PrestigeFixtures.make_sim(_tower())
	SimFixtures.run_to(sim, 1, 400)
	var p := Person.new()
	p.uid = 9999
	p.role = "staff"
	p.home_uid = 1
	sim._persons[p.uid] = p
	assert_int(sim._count_roles()["total"]).is_equal(14)


func test_quarter_mean_of_four_days() -> void:
	var sim: Simulation = PrestigeFixtures.make_sim(SimFixtures.make_model())
	for v: int in [1180, 1215, 1240, 1250]:
		sim._census_days.append({"total": v, "worker": v, "resident": 0, "guest": 0, "visitor": 0})
	assert_float(sim._census_stats(false)["size"]).is_equal(1221.25)
	assert_float(sim._census_stats(false)["mix"]).is_equal(1.0)


func test_census_disabled_without_prestige_data() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 1400)
	assert_that(sim.last_census()).is_empty()
