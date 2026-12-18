extends GdUnitTestSuite
## Deterministic jitter and schedule lists. Story type: Logic (BLOCKING).


func test_jitter_stays_inside_span() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	for uid: int in range(1, 60):
		for day: int in range(0, 8):
			var j: int = cfg.jitter(uid, day, 1, 60)
			assert_bool(j >= 0 and j < 60).is_true()


func test_jitter_is_identical_for_same_inputs() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	assert_int(cfg.jitter(7, 3, 2, 90)).is_equal(cfg.jitter(7, 3, 2, 90))


func test_jitter_differs_across_uids() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	var seen: Dictionary = {}
	for uid: int in range(1, 21):
		seen[cfg.jitter(uid, 1, 0, 60)] = true
	assert_bool(seen.size() > 5).is_true()


func test_jitter_differs_across_days_and_slots() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	var seen: Dictionary = {}
	for day: int in range(0, 20):
		seen[cfg.jitter(4, day, 0, 60)] = true
	for slot: int in range(0, 20):
		seen[1000 + cfg.jitter(4, 1, slot, 60)] = true
	assert_bool(seen.size() > 10).is_true()


func test_zero_span_gives_zero_jitter() -> void:
	assert_int(SimHash.hash_range(1, 2, 3, 4, 0)).is_equal(0)


func test_weekday_and_weekend_event_lists_differ_for_residents() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	var weekday: Array[SimConfig.ScheduleEntry] = cfg.events_for("resident", false)
	var weekend: Array[SimConfig.ScheduleEntry] = cfg.events_for("resident", true)
	assert_int(weekday[0].base).is_equal(450)
	assert_int(weekend[0].base).is_equal(600)
	assert_int(weekday.size()).is_equal(2)
	assert_int(weekend.size()).is_equal(2)


func test_workers_have_no_weekend_events() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	assert_array(cfg.events_for("office_worker", true)).is_empty()
	assert_array(cfg.events_for("nobody", false)).is_empty()


func test_event_minute_is_inside_its_day_window() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	var entry: SimConfig.ScheduleEntry = cfg.events_for("office_worker", false)[0]
	var t: int = cfg.event_minute(5, 2, 0, entry)
	assert_bool(t >= 2 * 1440 + 480 and t < 2 * 1440 + 540).is_true()


func test_event_skipped_while_still_travelling() -> void:
	# A glacial walk keeps the worker travelling all day: arrive counts, lunch and leave are skipped.
	var m: TowerModel = SimFixtures.make_tower(1)
	SimFixtures.add_stairs_chain(m, 1)
	m.place("office", Vector2i(30, 1))
	var sim: Simulation = SimFixtures.make_sim(m, {"movement": {"walk_speed": 0.01}})
	SimFixtures.run_to(sim, 0, 1400)  # day 0: workers move in 10-30 min after the build
	var fs: FacilityState = sim.facility_state(m.placements()[1].uid)
	assert_int(fs.scheduled).is_equal(6)  # six workers, one counted event each


func test_arrive_by_keys_parse_and_default_off() -> void:
	var legacy: SimConfig = SimFixtures.make_config()
	assert_array(legacy.arrive_by_events).is_empty()
	assert_float(legacy.lunch_trip_max_minutes).is_equal(0.0)
	var d: Dictionary = SimFixtures.config_dict()
	(d["schedules"] as Dictionary).merge({"commute_earliest": 300, "arrive_by_margin": 1.2,
			"arrive_by_events": ["arrive"], "lunch_trip_max_minutes": 40}, true)
	var c: SimConfig = SimConfig.from_dict(d)
	assert_int(c.commute_earliest).is_equal(300)
	assert_float(c.arrive_by_margin).is_equal(1.2)
	assert_array(c.arrive_by_events).contains_exactly(["arrive"])
	assert_float(c.lunch_trip_max_minutes).is_equal(40.0)


## Office on floor 10, snack bar on floor 1, stairs 3 min/floor: the bar is ~27+ minutes away. With the
## reach limit under that, the worker eats at the desk and `no_lunch_stress` is NOT charged (D2 a).
func _lunch_stress(reach: float) -> float:
	var m: TowerModel = SimFixtures.make_tower(10, 5000000)
	SimFixtures.add_stairs_chain(m, 10)
	m.place("office", Vector2i(30, 10))
	m.place("snack_bar", Vector2i(60, 1))
	var sim: Simulation = SimFixtures.make_sim(m, {"schedules": {"lunch_trip_max_minutes": reach},
			"stress": {"lunch_relief": 0, "unreachable_stress": 0, "wait_rate": 0, "long_rate": 0,
			"crowd_rate": 0, "home_recovery_per_hour": 0, "idle_decay_per_hour": 0}})
	SimFixtures.run_to(sim, 1, 840)
	var worst: float = 0.0
	for uid: int in sim._persons:
		var p: Person = sim.person(uid)
		if p.role == "office_worker":
			worst = maxf(worst, p.day_peak)
	return worst


func test_lunch_out_of_reach_means_desk_lunch_without_stress() -> void:
	assert_float(_lunch_stress(5.0)).is_equal(0.0)


func test_lunch_with_no_venue_at_all_keeps_the_stress_penalty() -> void:
	var m: TowerModel = SimFixtures.make_tower(3, 5000000)
	SimFixtures.add_stairs_chain(m, 3)
	m.place("office", Vector2i(30, 3))
	var sim: Simulation = SimFixtures.make_sim(m, {"schedules": {"lunch_trip_max_minutes": 5.0}})
	SimFixtures.run_to(sim, 1, 840)
	var any_stress: bool = false
	for uid: int in sim._persons:
		if sim.person(uid).day_peak >= sim.config.no_lunch_stress:
			any_stress = true
	assert_bool(any_stress).is_true()
