extends GdUnitTestSuite
## Fire (spec m6 3.2, FF1). Story type: Logic (BLOCKING).


func _fire(w: Dictionary, target_key: String = "o1") -> FireEvent:
	var sim: Simulation = w["sim"]
	return sim.events.force(sim, "fire", w[target_key]) as FireEvent


func _run(w: Dictionary, minutes: int) -> void:
	SimFixtures.run(w["sim"], minutes)


func test_p_try_follows_ff1_with_a_floor_of_point_two() -> void:
	var cfg: EventConfig = EventConfig.load_default()
	assert_float(FireEvent.p_try(cfg, 0)).is_equal_approx(1.0, 0.0001)
	assert_float(FireEvent.p_try(cfg, 5)).is_equal_approx(0.8, 0.0001)
	assert_float(FireEvent.p_try(cfg, 20)).is_equal_approx(0.2, 0.0001)
	assert_float(FireEvent.p_try(cfg, 60)).is_equal_approx(0.2, 0.0001)


func test_natural_ignition_is_hashed_into_the_day_window() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: FireEvent = sim.events._start(sim, "fire", w["o1"], 360, true) as FireEvent
	assert_int(rec.ignition_min).is_between(360, 1079)
	assert_bool(rec.ignited).is_equal(rec.ignition_min == 360)
	var again: FireEvent = FireEvent.new()
	again.natural = true
	again.start_min = 360
	again.target_uid = w["o1"]
	again.on_start(sim, sim.events)
	assert_int(again.ignition_min).is_equal(rec.ignition_min)


func test_forced_fire_burns_at_once_and_spreads_every_thirty_minutes_to_lowest_uid() -> void:
	var w: Dictionary = FireTestKit.world()
	var rec: FireEvent = _fire(w)
	assert_array(rec.burning).is_equal([w["o1"]])
	_run(w, 29)
	assert_int(rec.burning.size()).is_equal(1)
	_run(w, 1)
	assert_array(rec.burning).is_equal([w["o1"], w["o2"]])
	_run(w, 30)
	assert_array(rec.burning).is_equal([w["o1"], w["o2"], w["o3"]])  # o3 (uid 3) before o4 (uid 4)
	_run(w, 30)
	assert_array(rec.burning).is_equal([w["o1"], w["o2"], w["o3"], w["o4"]])


func test_fire_never_burns_more_than_max_burning() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	sim.model.place("office", Vector2i(24, 4))
	var rec: FireEvent = _fire(w)
	_run(w, 150)
	assert_int(rec.burning.size()).is_equal(4)


func test_brigade_arrives_before_that_minutes_spread_and_handles() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: FireEvent = _fire(w)
	_run(w, 60)
	assert_bool(sim.events.order(sim, rec.uid, "call_brigade", sim.clock.minute)).is_true()
	_run(w, 29)
	assert_bool(rec.is_active()).is_true()
	assert_int(rec.burning.size()).is_equal(3)
	_run(w, 1)  # minute 90 after ignition: arrival comes before the spread
	assert_bool(rec.is_active()).is_false()
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)
	assert_int(rec.destroyed).is_equal(0)
	assert_int(rec.cost_full).is_equal(20000 + 3 * 900)  # brigade plus 5 % of 18,000 per scorched survivor
	assert_int(sim.settlement.current.event_costs).is_equal(22700)


func test_late_brigade_loses_the_origin_without_refund() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: FireEvent = _fire(w)
	_run(w, 430)
	sim.events.order(sim, rec.uid, "call_brigade", sim.clock.minute)
	var refunded_before: int = sim.model.construction_refunded
	_run(w, 40)
	assert_bool(rec.is_active()).is_false()
	assert_str(rec.outcome).is_equal(EventRecord.LOST)
	assert_int(rec.destroyed).is_greater_equal(1)
	assert_object(sim.model.placement(w["o1"])).is_null()
	assert_int(sim.model.construction_refunded).is_equal(refunded_before)  # no refund for a burnt facility


func test_second_brigade_order_is_ignored() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: FireEvent = _fire(w)
	assert_bool(sim.events.order(sim, rec.uid, "call_brigade", sim.clock.minute)).is_true()
	assert_bool(sim.events.order(sim, rec.uid, "call_brigade", sim.clock.minute)).is_false()
	assert_int(sim.settlement.current.event_costs).is_equal(20000)


func test_brigade_is_refused_when_the_charge_would_pass_the_funds_floor() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: FireEvent = _fire(w)
	sim.model.funds = -40000
	assert_bool(sim.events.order(sim, rec.uid, "call_brigade", sim.clock.minute)).is_false()
	assert_int(sim.model.funds).is_equal(-40000)


func test_firebreak_bulldoze_stops_the_spread_and_the_origin_burns_down() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: FireEvent = _fire(w)
	sim.model.bulldoze(Vector2i(24, 3))
	sim.model.bulldoze(Vector2i(20, 4))
	_run(w, 100)
	assert_array(rec.burning).is_equal([w["o1"]])
	_run(w, 360)
	assert_bool(rec.is_active()).is_false()
	assert_int(rec.destroyed).is_equal(1)
	assert_str(rec.outcome).is_equal(EventRecord.LOST)


func test_bulldozing_the_burning_target_ends_the_fire_handled() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: FireEvent = _fire(w)
	sim.model.bulldoze(Vector2i(20, 3))
	_run(w, 1)
	assert_bool(rec.is_active()).is_false()
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)


func test_security_post_attempts_run_every_ten_minutes_with_the_ff1_chance() -> void:
	var w: Dictionary = FireTestKit.world(12, 6)
	var sim: Simulation = w["sim"]
	var rec: FireEvent = _fire(w)
	var t0: int = sim.clock.minute
	var thr: int = roundi(FireEvent.p_try(sim.event_config, 3) * 10000.0)  # post on floor 6, fire on floor 3
	var predicted: int = -1
	for t: int in [10, 20, 30]:
		if SimHash.hash_range(sim.events.seed_value, w["post"], t0 + t, 13, 10000) < thr:
			predicted = t
			break
	if predicted < 0:
		_run(w, 30)
		assert_str(rec.note_key).is_not_equal("security")
		return
	_run(w, predicted - 1)
	assert_bool(rec.is_active()).is_true()
	_run(w, 1)
	assert_bool(rec.is_active()).is_false()
	assert_str(rec.note_key).is_equal("security")
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)


func test_burning_floor_is_closed_for_lifts_and_reopens_after_repairs() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: FireEvent = _fire(w)
	_run(w, 1)
	assert_bool(sim.is_floor_closed(3)).is_true()
	assert_bool(sim.lifts.shaft(w["lift"]).stops.has(3)).is_false()
	assert_bool(sim.lifts.shaft(w["lift"]).stops.has(0)).is_true()
	sim.events.order(sim, rec.uid, "call_brigade", sim.clock.minute)
	_run(w, 31)
	assert_bool(rec.is_active()).is_false()
	assert_bool(sim.is_floor_closed(3)).is_true()  # scorched: closed for repair_closed_min
	_run(w, 241)
	assert_bool(sim.is_floor_closed(3)).is_false()
	assert_bool(sim.lifts.shaft(w["lift"]).stops.has(3)).is_true()


func test_evacuation_stress_is_added_once_per_person() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var p: Person = FireTestKit.add_person(sim, 900, w["o1"], 3)
	_fire(w)
	assert_float(p.stress).is_equal_approx(15.0, 0.001)
	_run(w, 65)  # the fire spreads onto the person's floor again
	assert_float(p.stress).is_equal_approx(15.0, 0.001)


func test_evac_walk_is_analytic_walk_plus_stairs() -> void:
	var cfg: EventConfig = EventConfig.load_default()
	assert_float(FireEvent.evac_minutes(cfg, SimFixtures.make_config(), 10.0, 4)).is_equal_approx(24.4, 0.001)  # 10 / walk 1.0 + 3.6 x 4 (evac_floor_min x f 1.5 x 19.2... see two-clock-pace.md decision f=1.5)


func test_fire_state_round_trips_mid_fire() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: FireEvent = _fire(w)
	_run(w, 40)
	var d: Dictionary = rec.to_dict()
	var copy := FireEvent.new()
	assert_bool(copy.load_dict(JSON.parse_string(JSON.stringify(d)))).is_true()
	assert_array(copy.burning).is_equal(rec.burning)
	assert_int(copy.deadline_min).is_equal(rec.deadline_min)
	assert_array(copy.closed_floors()).is_equal(rec.closed_floors())
