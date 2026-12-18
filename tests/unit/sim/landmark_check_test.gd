extends GdUnitTestSuite
## Landmark check FL1, latch, ceremony and save fields (spec m7-endgame 3.5, A4). Story type: Logic (BLOCKING).


## Simulation whose Sky Lobby count and garden check are set by the test.
class StubSim extends Simulation:
	var lobbies: int = 3
	var garden: bool = true

	func sky_lobby_count() -> int:
		return lobbies

	func garden_ok() -> bool:
		return garden


func _sim(tier: int = 5) -> StubSim:
	var sim := StubSim.new(SimFixtures.make_tower(2), SimFixtures.make_config(),
			PrestigeConfig.load_from_file())
	sim.tier_state.current = tier
	return sim


## One quarter: `size` people, `green` of 100 rated facilities green; runs the Landmark check at the settlement step.
func _q(sim: Simulation, q: int, size: int, green: int) -> void:
	sim._census_days.clear()
	sim._census_days.append({"total": size, "worker": size / 2, "resident": size - size / 2, "guest": 0, "visitor": 0})
	sim._last_content = Vector2i(green, 100)
	sim._tier_check(q)


func test_config_reads_landmark_block_and_legacy_alias() -> void:
	var c: PrestigeConfig = PrestigeConfig.load_from_file()
	assert_float(c.landmark_size).is_equal(1900.0)
	assert_float(c.landmark_content).is_equal(0.80)
	assert_int(c.landmark_hold_quarters).is_equal(4)
	assert_int(c.landmark_sky_lobbies).is_equal(3)
	assert_int(c.landmark_garden_min_floor).is_equal(50)
	assert_int(c.landmark_ceremony_hour).is_equal(6)
	assert_float(PrestigeConfig.from_dict({"landmark_population": 7000}).landmark_size).is_equal(7000.0)


func test_fl1_example_counter_reaches_four_and_equality_passes() -> void:
	var sim: StubSim = _sim()
	_q(sim, 40, 9620, 82)
	_q(sim, 41, 9710, 81)
	_q(sim, 42, 9640, 84)
	assert_bool(sim.tier_state.landmark_achieved).is_false()
	_q(sim, 43, 9700, 80)  # Content 0.80 passes on equality
	assert_int(sim.tier_state.landmark_count).is_equal(4)
	assert_bool(sim.tier_state.landmark_achieved).is_true()
	assert_int(sim.tier_state.landmark_quarter).is_equal(43)


func test_size_equality_1900_qualifies_and_1899_does_not() -> void:
	var sim: StubSim = _sim()
	_q(sim, 0, 1900, 80)
	assert_int(sim.tier_state.landmark_count).is_equal(1)
	_q(sim, 1, 1899, 80)
	assert_int(sim.tier_state.landmark_count).is_equal(0)


func test_one_miss_resets_the_counter() -> void:
	var sim: StubSim = _sim()
	_q(sim, 0, 9600, 82)
	_q(sim, 1, 9600, 81)
	_q(sim, 2, 9600, 79)
	assert_int(sim.tier_state.landmark_count).is_equal(0)
	for q: int in range(3, 6):
		_q(sim, q, 9600, 82)
	assert_bool(sim.tier_state.landmark_achieved).is_false()
	_q(sim, 6, 9600, 82)
	assert_int(sim.tier_state.landmark_quarter).is_equal(6)


func test_needs_tier_v() -> void:
	var sim: StubSim = _sim(4)
	for q: int in 6:
		_q(sim, q, 9600, 85)
	assert_int(sim.tier_state.landmark_count).is_equal(6)  # counts from tier IV on
	assert_bool(sim.tier_state.landmark_achieved).is_false()
	sim.tier_state.current = 5
	_q(sim, 6, 9600, 85)
	assert_bool(sim.tier_state.landmark_achieved).is_true()


func test_counter_does_not_run_below_tier_iv() -> void:
	var sim: StubSim = _sim(3)
	_q(sim, 0, 9600, 85)
	assert_int(sim.tier_state.landmark_count).is_equal(0)


func test_needs_three_lobbies_and_a_garden_with_stop() -> void:
	var sim: StubSim = _sim()
	sim.lobbies = 2
	for q: int in 4:
		_q(sim, q, 9600, 85)
	assert_bool(sim.tier_state.landmark_achieved).is_false()
	sim.lobbies = 3
	sim.garden = false
	_q(sim, 4, 9600, 85)
	assert_bool(sim.tier_state.landmark_achieved).is_false()
	sim.garden = true
	_q(sim, 5, 9600, 85)
	assert_bool(sim.tier_state.landmark_achieved).is_true()


func test_latched_never_cleared_and_pays_no_grant() -> void:
	var sim: StubSim = _sim()
	var pending: int = sim._pending_grant
	for q: int in 4:
		_q(sim, q, 9600, 85)
	assert_int(sim._pending_grant).is_equal(pending)
	_q(sim, 4, 100, 0)
	assert_bool(sim.tier_state.landmark_achieved).is_true()
	assert_int(sim.tier_state.landmark_quarter).is_equal(3)


func test_ceremony_fires_at_next_0600_once() -> void:
	var sim: StubSim = _sim()
	var fired: Array[int] = []
	sim.landmark_ceremony.connect(func(q: int) -> void: fired.append(q))
	for q: int in 4:
		_q(sim, q, 9600, 85)
	assert_bool(sim.tier_state.landmark_ceremony_pending).is_true()
	SimFixtures.run_to(sim, 1, 359)
	assert_array(fired).is_empty()
	SimFixtures.run_to(sim, 1, 362)
	assert_array(fired).contains_exactly([3])
	assert_bool(sim.tier_state.landmark_ceremony_pending).is_false()
	SimFixtures.run_to(sim, 3, 362)
	assert_array(fired).has_size(1)


func test_ceremony_waits_for_a_major_event_at_most_one_hour() -> void:
	var sim: StubSim = _sim()
	var fired: Array[int] = []
	sim.landmark_ceremony.connect(func(q: int) -> void: fired.append(q))
	for q: int in 4:
		_q(sim, q, 9600, 85)
	var rec := EventRecord.new()
	rec.is_major = true
	sim.events._active.append(rec)
	SimFixtures.run_to(sim, 1, 400)
	assert_array(fired).is_empty()
	SimFixtures.run_to(sim, 1, 421)  # 06:00 + 60 minutes
	assert_array(fired).has_size(1)


func test_save_round_trip_and_old_save_defaults() -> void:
	var sim: StubSim = _sim()
	for q: int in 4:
		_q(sim, q, 9600, 85)
	var d: Dictionary = sim.tier_state.to_dict()
	var back := TierState.new()
	assert_bool(back.load_dict(d)).is_true()
	assert_int(back.landmark_count).is_equal(4)
	assert_bool(back.landmark_achieved).is_true()
	assert_int(back.landmark_quarter).is_equal(3)
	assert_bool(back.landmark_ceremony_pending).is_true()
	for k: String in ["landmark_count", "landmark_achieved", "landmark_quarter", "landmark_ceremony_pending"]:
		d.erase(k)
	var old := TierState.new()
	assert_bool(old.load_dict(d)).is_true()
	assert_int(old.landmark_count).is_equal(0)
	assert_bool(old.landmark_achieved).is_false()
	assert_int(old.landmark_quarter).is_equal(-1)
