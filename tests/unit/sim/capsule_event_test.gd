extends GdUnitTestSuite
## Time capsule (spec m6 3.7). Story type: Logic (BLOCKING).


func _sim(top: int = 12) -> Simulation:
	return FireTestKit.world(top)["sim"] as Simulation


func test_roll_uses_hash_slot_15_against_two_percent() -> void:
	var sim: Simulation = _sim()
	var dir: EventDirector = sim.events
	for f: int in [-1, -2, -3]:
		var expect: bool = SimHash.hash_range(dir.seed_value, f, 5, 15, 100) < 2
		assert_bool(TimeCapsuleEvent.basement_first_built(sim, dir, f, 5 * 1440 + 360)).is_equal(expect)


func test_pity_on_the_fourth_distinct_basement_floor() -> void:
	var sim: Simulation = _sim()
	sim.event_config.events["time_capsule"]["p"] = 0.0
	var dir: EventDirector = sim.events
	var now: int = 1000
	assert_bool(TimeCapsuleEvent.basement_first_built(sim, dir, -1, now)).is_false()
	assert_bool(TimeCapsuleEvent.basement_first_built(sim, dir, -1, now)).is_false()  # same floor: counted once
	assert_bool(TimeCapsuleEvent.basement_first_built(sim, dir, -2, now)).is_false()
	assert_bool(TimeCapsuleEvent.basement_first_built(sim, dir, -3, now)).is_false()
	assert_bool(TimeCapsuleEvent.basement_first_built(sim, dir, -4, now)).is_true()
	assert_int(dir.capsules_found).is_equal(1)


func test_bonus_goes_to_funds_and_the_event_bonus_line_and_the_log() -> void:
	var sim: Simulation = _sim()
	sim.event_config.events["time_capsule"]["p"] = 1.0
	var funds: int = sim.model.funds
	assert_bool(TimeCapsuleEvent.basement_first_built(sim, sim.events, -1, 0)).is_true()  # day 0: exempt from grace
	assert_int(sim.model.funds).is_equal(funds + 20000)
	assert_int(sim.settlement.current.event_bonus).is_equal(20000)
	var row: Dictionary = sim.event_log.row(1)
	assert_str(str(row["type"])).is_equal("time_capsule")
	assert_str(str(row["outcome"])).is_equal(EventRecord.FOUND)
	assert_array(sim.events.active()).is_empty()


func test_at_most_three_capsules() -> void:
	var sim: Simulation = _sim()
	sim.event_config.events["time_capsule"]["p"] = 1.0
	for f: int in [-1, -2, -3, -4, -5]:
		TimeCapsuleEvent.basement_first_built(sim, sim.events, f, 0)
	assert_int(sim.events.capsules_found).is_equal(3)
	assert_int(sim.settlement.current.event_bonus).is_equal(60000)


func test_milestone_fallback_at_20_and_40_floors() -> void:
	var sim: Simulation = _sim(20)
	var dir: EventDirector = sim.events
	assert_int(sim.model.min_build_floor).is_equal(0)  # basements are not buildable in M6
	TimeCapsuleEvent.daily_milestones(sim, 0, 360, dir)
	assert_int(dir.capsules_found).is_equal(1)
	TimeCapsuleEvent.daily_milestones(sim, 1, 1800, dir)  # once per milestone
	assert_int(dir.capsules_found).is_equal(1)
	for f: int in range(21, 41):
		sim.model.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, f, SimFixtures.LOBBY_W))
	TimeCapsuleEvent.daily_milestones(sim, 2, 3240, dir)
	assert_int(dir.capsules_found).is_equal(2)
	assert_int(sim.settlement.current.event_bonus).is_equal(40000)


func test_no_milestone_below_20_floors_or_when_basements_are_buildable() -> void:
	var sim: Simulation = _sim(12)
	TimeCapsuleEvent.daily_milestones(sim, 0, 360, sim.events)
	assert_int(sim.events.capsules_found).is_equal(0)
	var sim2: Simulation = _sim(20)
	sim2.model.min_build_floor = -4
	TimeCapsuleEvent.daily_milestones(sim2, 0, 360, sim2.events)
	assert_int(sim2.events.capsules_found).is_equal(0)


func test_counters_survive_a_save_round_trip() -> void:
	var sim: Simulation = _sim()
	sim.event_config.events["time_capsule"]["p"] = 1.0
	TimeCapsuleEvent.basement_first_built(sim, sim.events, -1, 0)
	var d: Dictionary = sim.events.to_dict()
	sim.events.capsules_found = 0
	sim.events.basements_built.clear()
	assert_bool(sim.events.load_dict(d)).is_true()
	assert_int(sim.events.capsules_found).is_equal(1)
	assert_array(sim.events.basements_built).contains_exactly([-1])
