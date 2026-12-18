extends GdUnitTestSuite
## Critic visit (spec m6 3.6, FC1). Story type: Logic (BLOCKING).

const TOP: int = 12


## World: floors 1..12, stairs and one lift (when `connected`), a Penthouse on floor 8, a Clinic and a Recycling Plant.
## Returns {sim, pent, clinic, plant}.
func _world(connected: bool = true) -> Dictionary:
	var cat: Dictionary = SimFixtures.catalog_dict()
	for def: Dictionary in [
			{"id": "penthouse_critic", "kind": "facility", "tab": "structure", "width": 6, "cost": 28000, "floors": "above",
					"sim": {"role": "guest", "occupants": 2, "price_per_night": 3000, "clean_minutes": 45, "upkeep_per_quarter": 600}},
			{"id": "clinic", "kind": "facility", "tab": "structure", "width": 4, "cost": 50000, "floors": "any", "sim": {"upkeep_per_quarter": 100}},
			{"id": "recycling_plant", "kind": "facility", "tab": "structure", "width": 4, "cost": 70000, "floors": "any", "sim": {"upkeep_per_quarter": 100}}]:
		(cat["facilities"] as Array).append(def)
	var m: TowerModel = TowerModel.new(FacilityCatalog.from_dict(cat))
	for f: int in range(1, TOP + 1):
		m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, f, SimFixtures.LOBBY_W))
	if connected:
		SimFixtures.add_stairs_chain(m, TOP)
		m.place_shaft("lift", Vector2i(34, 0), TOP + 1)
	m.credit(1000000)
	m.place("penthouse_critic", Vector2i(20, 8))
	m.place("clinic", Vector2i(20, 3))
	m.place("recycling_plant", Vector2i(26, 3))
	var sim: Simulation = PrestigeFixtures.make_sim(m)
	sim.tier_state.current = 3
	sim.events.natural_rolls = false
	return {"sim": sim, "pent": m.placement_at(Vector2i(20, 8)).uid}


func _force(w: Dictionary) -> CriticEvent:
	var sim: Simulation = w["sim"]
	return sim.events.force(sim, "critic", w["pent"]) as CriticEvent


func _run_to_end(w: Dictionary, rec: CriticEvent) -> void:
	var sim: Simulation = w["sim"]
	SimFixtures.run_to(sim, rec.visit_day + 1, 0)


func test_fc1_worked_examples() -> void:
	var cfg: EventConfig = EventConfig.load_default()
	assert_float(CriticEvent.fc1(cfg, 118.5, 22.0, true, false)).is_equal_approx(63.0, 0.001)  # trip 118.5 = trip_free 116 + 2.5: 100 - 15 - 22
	assert_float(CriticEvent.fc1(cfg, 120.0, 30.0, false, false)).is_equal_approx(21.0, 0.001)  # trip 120 = trip_free 116 + 4: 100 - 24 - 30 - 25
	assert_float(CriticEvent.fc1(cfg, 170.0, 100.0, false, true)).is_equal_approx(0.0, 0.001)  # clamped
	assert_float(CriticEvent.fc1(cfg, 0.0, 0.0, true, false)).is_equal_approx(100.0, 0.001)
	assert_float(CriticEvent.fc1(cfg, 77.0, 0.0, true, true)).is_equal_approx(85.0, 0.001)  # trip_free 77, neighbour 15


func test_visit_is_one_to_three_days_ahead_with_a_notice_line() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: CriticEvent = _force(w)
	assert_int(rec.visit_day).is_between(1, 3)
	assert_int(rec.phase).is_equal(EventRecord.Phase.WARNING)
	assert_int(rec.deadline_min).is_equal(rec.visit_day * 1440 + 600)
	assert_array(sim.events.critic_days).contains_exactly([rec.visit_day])
	assert_bool(rec.is_major).is_false()


func test_good_review_sets_the_flag_and_leaves_after_the_stay() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.event_config.events["critic"]["pass_score"] = 0.0
	var rec: CriticEvent = _force(w)
	SimFixtures.run_to(sim, rec.visit_day, 601)
	assert_int(rec.critic_uid).is_greater(0)
	var c: Dictionary = sim._count_roles()  # the critic is in no census count
	assert_int(int(c["total"])).is_equal(0)
	_run_to_end(w, rec)
	assert_bool(rec.arrived).is_true()
	assert_bool(sim.events.critic_good).is_true()
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)
	assert_object(sim.person(rec.critic_uid)).is_null()
	var cm: Dictionary = rec.components
	assert_float(rec.score).is_equal_approx(CriticEvent.fc1(sim.event_config, float(cm["trip_min"]), float(cm["stress"]), bool(cm["clean"]), bool(cm["neighbour"])), 0.001)
	assert_array(sim.events.critic_days).is_empty()


func test_poor_review_schedules_a_retry_after_two_quarters() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.event_config.events["critic"]["pass_score"] = 101.0
	var rec: CriticEvent = _force(w)
	_run_to_end(w, rec)
	assert_bool(sim.events.critic_good).is_false()
	assert_str(rec.outcome).is_equal(EventRecord.LOST)
	assert_str(rec.note_key).is_equal("critic_poor")
	assert_int(sim.events.critic_retry_quarter).is_equal(rec.visit_day / 4 + 2)


func test_dirty_penthouse_loses_the_clean_points() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.event_config.events["critic"]["pass_score"] = 0.0
	var rec: CriticEvent = _force(w)
	sim._state_for(sim.model.placement(w["pent"])).room = FacilityState.Room.DIRTY
	SimFixtures.run_to(sim, rec.visit_day + 1, 0)
	assert_bool(bool(rec.components["clean"])).is_false()
	assert_float(rec.score).is_less_equal(75.0)


func test_no_route_gives_zero_and_could_not_reach() -> void:
	var w: Dictionary = _world(false)
	var sim: Simulation = w["sim"]
	sim.event_config.events["critic"]["pass_score"] = 0.0  # even a free pass: R = 0 is scored as 0
	var rec: CriticEvent = _force(w)
	_run_to_end(w, rec)
	assert_float(rec.score).is_equal_approx(0.0, 0.0001)
	assert_str(rec.note_key).is_equal("critic_unreachable")
	assert_str(rec.outcome).is_equal(EventRecord.LOST)
	assert_object(sim.person(rec.critic_uid)).is_null()


func test_penthouse_requirement_reads_the_critic_good_flag() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var row := PrestigeConfig.Row.new()
	row.tier = 4
	row.build.append("penthouse_critic")
	row.build.append("clinic")
	assert_bool(bool(sim._build_met_map(row)["penthouse_critic"])).is_false()  # built but no review
	assert_bool(bool(sim._build_met_map(row)["clinic"])).is_true()
	sim.events.critic_good = true
	assert_bool(bool(sim._build_met_map(row)["penthouse_critic"])).is_true()
	sim.model.bulldoze(Vector2i(20, 8))
	assert_bool(bool(sim._build_met_map(row)["penthouse_critic"])).is_false()  # a Penthouse must stand


func test_critic_suite_and_transit_hub_must_be_reachable() -> void:
	var w: Dictionary = _world(false)  # no lift or stairs: nothing is reachable from the street
	var sim: Simulation = w["sim"]
	sim.events.critic_good = true
	var row := PrestigeConfig.Row.new()
	row.tier = 4
	row.build.append("penthouse_critic")
	row.build.append("clinic")
	assert_bool(bool(sim._build_met_map(row)["penthouse_critic"])).is_false()
	assert_bool(bool(sim._build_met_map(row)["clinic"])).is_false()
	assert_array(Simulation._REACH_BUILD_IDS).contains(["transit_hub"])


func test_rush_clean_charges_and_puts_the_penthouse_first() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: CriticEvent = _force(w)
	var funds: int = sim.model.funds
	assert_bool(sim.events.order(sim, rec.uid, CriticEvent.ORDER_RUSH, 10)).is_true()
	assert_int(sim.model.funds).is_equal(funds - 2000)
	assert_int(sim.rush_room_uid).is_equal(w["pent"])
	assert_bool(sim.events.order(sim, rec.uid, CriticEvent.ORDER_RUSH, 11)).is_false()  # once
	assert_int(sim.model.funds).is_equal(funds - 2000)


func test_rush_clean_is_refused_below_the_funds_floor() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: CriticEvent = _force(w)
	sim.model.credit(-(sim.model.funds + 49000))  # funds -49,000: 2,000 would pass -50,000
	assert_bool(sim.events.order(sim, rec.uid, CriticEvent.ORDER_RUSH, 10)).is_false()
	assert_int(sim.rush_room_uid).is_equal(0)


func test_an_active_major_moves_the_visit_one_day_later() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.event_config.events["critic"]["pass_score"] = 0.0
	var rec: CriticEvent = _force(w)
	var day: int = rec.visit_day
	sim.events.register_kind("fire", func() -> EventRecord:
		var r := EventTestKit.StubEvent.new()
		return r)
	sim.events.force(sim, "fire", -1, day * 1440 + 100)  # a major that never ends
	SimFixtures.run_to(sim, day, 601)
	assert_int(rec.visit_day).is_equal(day + 1)
	assert_int(rec.critic_uid).is_equal(0)
	assert_array(sim.events.critic_days).contains_exactly([day + 1])


func test_bulldozed_penthouse_leaves_nobody_to_review() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: CriticEvent = _force(w)
	sim.model.bulldoze(Vector2i(20, 8))
	SimFixtures.run(sim, 3)
	assert_str(rec.note_key).is_equal("critic_nobody")
	assert_float(rec.score).is_equal_approx(-1.0, 0.0001)
	assert_int(sim.events.critic_retry_quarter).is_equal(2)
	assert_bool(sim.events.critic_good).is_false()
	assert_array(sim.events.critic_days).is_empty()


func test_schedule_needs_every_condition_and_a_quarter_aligned_day() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.tier_state.history.append({"size": 50.0})
	var day: int = 20
	var now: int = day * 1440 + 360
	CriticEvent.daily_schedule(sim, 21, 21 * 1440 + 360, sim.events)  # not quarter aligned
	assert_array(sim.events.active_of_type("critic")).is_empty()
	CriticEvent.daily_schedule(sim, 12, 12 * 1440 + 360, sim.events)  # grace
	assert_array(sim.events.active_of_type("critic")).is_empty()
	sim.tier_state.history[0]["size"] = 10.0  # below the tier IV size gate (40 in the fixture)
	CriticEvent.daily_schedule(sim, day, now, sim.events)
	assert_array(sim.events.active_of_type("critic")).is_empty()
	sim.tier_state.history[0]["size"] = 50.0
	sim.events.critic_retry_quarter = 6  # retry not due before quarter 6
	CriticEvent.daily_schedule(sim, day, now, sim.events)
	assert_array(sim.events.active_of_type("critic")).is_empty()
	sim.events.critic_retry_quarter = -1
	CriticEvent.daily_schedule(sim, day, now, sim.events)
	var rec: CriticEvent = sim.events.active_of_type("critic")[0] as CriticEvent
	assert_int(rec.visit_day).is_between(day + 1, day + 3)
	assert_int(rec.target_uid).is_equal(w["pent"])
	CriticEvent.daily_schedule(sim, day, now, sim.events)  # one at a time
	assert_int(sim.events.active_of_type("critic").size()).is_equal(1)


func test_never_scheduled_again_once_good() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.tier_state.history.append({"size": 50.0})
	sim.events.critic_good = true
	CriticEvent.daily_schedule(sim, 20, 20 * 1440 + 360, sim.events)
	assert_array(sim.events.active_of_type("critic")).is_empty()


func test_save_round_trip_mid_notice() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: CriticEvent = _force(w)
	rec.rush = true
	var copy := CriticEvent.new()
	assert_bool(copy.load_dict(rec.to_dict())).is_true()
	assert_int(copy.visit_day).is_equal(rec.visit_day)
	assert_bool(copy.rush).is_true()
	var d: Dictionary = sim.events.to_dict()
	assert_bool(sim.events.load_dict(d)).is_true()
	assert_array(sim.events.critic_days).contains_exactly([rec.visit_day])
