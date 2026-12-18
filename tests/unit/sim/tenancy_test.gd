extends GdUnitTestSuite
## Move-in, reachability, sale-once, removal, population. Story type: Logic (BLOCKING).

const DAY1_0600: int = 1440 + 360


func _reachable_tower() -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	return m


func test_reachable_office_gets_tenants_within_move_in_window() -> void:
	var m: TowerModel = _reachable_tower()
	m.place("office", Vector2i(20, 2))
	var sim: Simulation = SimFixtures.make_sim(m)
	var cfg: SimConfig = sim.config
	var start: int = sim.clock.minute  # the game opens at 06:00 on day 0
	SimFixtures.run_to(sim, 0, start + cfg.move_in_min_minutes - 1)
	assert_int(sim.population()).is_equal(0)
	var fs0: FacilityState = sim.facility_state(m.placement_at(Vector2i(20, 2)).uid)
	assert_int(fs0.move_in_minute).is_between(start + cfg.move_in_min_minutes,
			start + cfg.move_in_max_minutes + cfg.move_in_check_minutes)
	assert_str(fs0.status_text(sim.clock.minute)).contains("arriving in about")
	SimFixtures.run_to(sim, 0, start + cfg.move_in_max_minutes + 2 * cfg.move_in_check_minutes)
	assert_int(sim.population()).is_equal(6)
	assert_int(m.population()).is_equal(6)
	var fs: FacilityState = sim.facility_state(m.placement_at(Vector2i(20, 2)).uid)
	assert_bool(fs.occupied).is_true()
	assert_int(fs.tenants.size()).is_equal(6)


func test_building_mid_day_moves_in_within_window_not_next_0600() -> void:
	var m: TowerModel = _reachable_tower()
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 600)
	m.place("apartment", Vector2i(20, 1))
	SimFixtures.run_to(sim, 1, 600 + sim.config.move_in_min_minutes - 1)
	assert_int(sim.population()).is_equal(0)
	SimFixtures.run_to(sim, 1, 600 + sim.config.move_in_max_minutes + sim.config.move_in_check_minutes)
	assert_int(sim.population()).is_equal(2)


func test_unreachable_office_stays_vacant_with_reason() -> void:
	var m: TowerModel = SimFixtures.make_tower(2)
	m.place("office", Vector2i(20, 2))
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 3, 400)
	assert_int(sim.population()).is_equal(0)
	var fs: FacilityState = sim.facility_state(m.placement_at(Vector2i(20, 2)).uid)
	assert_bool(fs.occupied).is_false()
	assert_str(fs.status_text()).is_equal("No tenants: unreachable")


func test_unreachable_office_fills_within_move_in_window_once_stairs_arrive() -> void:
	var m: TowerModel = SimFixtures.make_tower(1)
	m.place("office", Vector2i(20, 1))
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 2, 400)
	assert_int(sim.population()).is_equal(0)
	m.place("stairs", Vector2i(12, 0))
	SimFixtures.run_to(sim, 2, 400 + sim.config.move_in_min_minutes - 1)
	assert_int(sim.population()).is_equal(0)
	SimFixtures.run_to(sim, 2, 400 + sim.config.move_in_max_minutes + 2 * sim.config.move_in_check_minutes + sim.config.move_in_check_minutes)
	assert_int(sim.population()).is_equal(6)


func test_bulldozing_a_facility_removes_its_people() -> void:
	var m: TowerModel = _reachable_tower()
	m.place("office", Vector2i(20, 2))
	m.place("apartment", Vector2i(26, 1))
	var sim: Simulation = SimFixtures.make_sim(m)
	var removed: Array[int] = []
	sim.person_removed.connect(func(uid: int) -> void: removed.append(uid))
	SimFixtures.run_to(sim, 1, 361)
	assert_int(m.population()).is_equal(8)
	m.bulldoze(Vector2i(20, 2))
	sim.step_minute()
	assert_int(sim.population()).is_equal(2)
	assert_int(m.population()).is_equal(2)
	assert_int(removed.size()).is_equal(6)


func test_undo_of_a_placement_removes_its_people_too() -> void:
	var m: TowerModel = _reachable_tower()
	m.place("office", Vector2i(20, 2))
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 361)
	assert_bool(m.undo()).is_true()
	sim.step_minute()
	assert_int(sim.population()).is_equal(0)


func test_spawn_signal_fires_per_person() -> void:
	var m: TowerModel = _reachable_tower()
	m.place("apartment", Vector2i(20, 1))
	var sim: Simulation = SimFixtures.make_sim(m)
	var spawned: Array[int] = []
	sim.person_spawned.connect(func(uid: int) -> void: spawned.append(uid))
	SimFixtures.run_to(sim, 1, 361)
	assert_array(spawned).is_equal([1, 2])


func test_apartment_is_sold_once_even_after_tenants_leave_and_return() -> void:
	var m: TowerModel = _reachable_tower()
	m.place("apartment", Vector2i(20, 1))
	var sim: Simulation = SimFixtures.make_sim(m)
	var funds_before: int = m.funds
	SimFixtures.run_to(sim, 1, 361)
	assert_int(m.funds).is_equal(funds_before + 42000)
	assert_int(sim.current_ledger().apartment_sales).is_equal(42000)
	# Cut the stairs: residents fail every trip, two red quarters empty the apartment.
	m.bulldoze(Vector2i(12, 0))
	var uid: int = m.placement_at(Vector2i(20, 1)).uid
	var fs: FacilityState = sim.facility_state(uid)
	var guard: int = 0
	while fs.occupied and guard < 6 * 5760:
		sim.step_minute()
		guard += 1
	assert_bool(fs.occupied).is_false()
	assert_bool(fs.sold).is_true()
	# Rebuild the stairs: after the re-let delay new residents move in without a second sale.
	m.place("stairs", Vector2i(12, 0))
	var funds_after_leave: int = m.funds
	var sales_before: int = sim.current_ledger().apartment_sales
	var guard2: int = 0
	while not fs.occupied and guard2 < 20 * 1440:
		sim.step_minute()
		guard2 += 1
	assert_bool(fs.occupied).is_true()
	assert_int(sim.current_ledger().apartment_sales).is_equal(sales_before)
	assert_int(m.funds).is_greater_equal(funds_after_leave - 1000)  # no 42000 windfall
	assert_bool(m.funds < funds_after_leave + 42000).is_true()


func test_people_views_report_residents_using_their_home_slot() -> void:
	var m: TowerModel = _reachable_tower()
	m.place("apartment", Vector2i(20, 1))
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 361)
	var views: Array[PersonView] = sim.people_views()
	assert_int(views.size()).is_equal(2)
	assert_int(views[0].state).is_equal(Person.State.USING)
	assert_float(views[0].x).is_equal_approx(21.0, 0.0001)  # 20 + (0 + 0.5) * 4 / 2
	assert_float(views[1].x).is_equal_approx(23.0, 0.0001)
	assert_int(views[0].floor_index).is_equal(1)
	assert_int(views[0].lane).is_equal(views[0].uid % 3)


## Regression: an office built at 10:00 on day 0 (lobby + stairs already up) shows people inside
## within the configured first move-in window, not at the next 06:00.
func test_office_built_at_1000_day0_has_visible_people_within_window() -> void:
	var m: TowerModel = _reachable_tower()
	var sim: Simulation = SimFixtures.make_sim(m)
	var cfg: SimConfig = sim.config
	SimFixtures.run_to(sim, 0, 600)
	assert_int(m.place("office", Vector2i(20, 2))).is_equal(TowerModel.Result.OK)
	var uid: int = m.placement_at(Vector2i(20, 2)).uid
	SimFixtures.run_to(sim, 0, 600 + cfg.move_in_min_minutes - 1)
	assert_int(sim.present_count(uid)).is_equal(0)
	SimFixtures.run_to(sim, 0, 600 + cfg.move_in_max_minutes + cfg.move_in_check_minutes)
	assert_int(sim.present_count(uid)).is_greater(0)


## Playtest bug: new tenants must enter from the street, not pop into their room. Story type: Logic.
func test_new_resident_walks_in_from_street_without_teleport() -> void:
	var m: TowerModel = _reachable_tower()
	m.place("apartment", Vector2i(20, 2))
	var sim: Simulation = SimFixtures.make_sim(m)
	var guard: int = 0
	while sim.population() == 0 and guard < 3000:
		SimFixtures.run(sim, 1)
		guard += 1
	var fs: FacilityState = sim.facility_state(m.placement_at(Vector2i(20, 2)).uid)
	assert_bool(fs.tenants.is_empty()).is_false()
	var uid: int = fs.tenants[0]
	var home_floor: int = sim.person_view(uid).floor_index
	# Right at move-in nobody is inside the room.
	assert_int(sim.person_view(uid).state).is_not_equal(Person.State.USING)
	var seen_walking: bool = false
	var prev_x: float = NAN
	var prev_fp: float = NAN
	var reached: bool = false
	for i: int in range(600):
		SimFixtures.run(sim, 1)
		var v: PersonView = sim.person_view(uid)
		if v.state == Person.State.USING:
			reached = true
			break
		if v.state == Person.State.OFFSITE:
			continue
		seen_walking = true
		if not is_nan(prev_x):
			assert_float(absf(v.x - prev_x)).is_less(6.0)  # no teleport between minutes
			assert_float(absf(v.floor_pos - prev_fp)).is_less(3.0)
		prev_x = v.x
		prev_fp = v.floor_pos
	assert_bool(seen_walking).is_true()
	assert_bool(reached).is_true()
	assert_int(sim.person_view(uid).floor_index).is_equal(m.placement_at(Vector2i(20, 2)).cell.y)
	assert_int(home_floor).is_greater_equal(0)


## BUG-A (QA-PLAYTEST4): the first move-in lands 10..30 game minutes after the room becomes reachable.
## The pending check runs every minute (schedules.move_in_check_minutes = 1) so no check-cadence slack is added.
func test_first_move_in_lands_within_10_to_30_minutes_of_availability() -> void:
	for seed_value: int in range(1, 25):
		var m: TowerModel = _reachable_tower()
		m.place("office", Vector2i(20, 2))
		var sim: Simulation = SimFixtures.make_sim(m, {"schedules": {"rng_seed": seed_value * 7919}})
		var avail: int = sim.clock.minute
		var spawn: int = -1
		for i: int in range(60):
			sim.step_minute()
			if sim.population() > 0:
				spawn = sim.clock.minute
				break
		assert_int(spawn - avail).is_between(sim.config.move_in_min_minutes, sim.config.move_in_max_minutes + 1)
