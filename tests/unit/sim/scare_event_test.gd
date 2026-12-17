extends GdUnitTestSuite
## Security scare (spec m6 3.3, FS1). Story type: Logic (BLOCKING).


func _scare(w: Dictionary) -> ScareEvent:
	var sim: Simulation = w["sim"]
	return sim.events.force(sim, "security_scare", w["o1"]) as ScareEvent


func _run(w: Dictionary, minutes: int) -> void:
	SimFixtures.run(w["sim"], minutes)


func _incomes(w: Dictionary, each: int) -> void:
	var sim: Simulation = w["sim"]
	sim.income_last_q = {w["o1"]: each, w["o2"]: each, w["o3"]: each}  # floors 2..4 earn 3 * each


func test_fs1_search_time_by_distance() -> void:
	var cfg: EventConfig = EventConfig.load_default()
	assert_int(ScareEvent.search_minutes(cfg, 4)).is_equal(48)
	assert_int(ScareEvent.search_minutes(cfg, 20)).is_equal(120)
	assert_int(ScareEvent.search_minutes(cfg, 21)).is_equal(-1)


func test_post_four_floors_away_finds_it_at_minute_48_and_closes_nothing() -> void:
	var w: Dictionary = FireTestKit.world(12, 7)
	var sim: Simulation = w["sim"]
	var rec: ScareEvent = _scare(w)
	assert_int(rec.deadline_min).is_equal(rec.start_min + 120)
	_run(w, 47)
	assert_bool(rec.is_active()).is_true()
	_run(w, 1)
	assert_bool(rec.is_active()).is_false()
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)
	assert_str(rec.note_key).is_equal("found_by_post")
	assert_array(sim.closed_floor_list()).is_empty()
	assert_bool(sim.events.order(sim, rec.uid, "evacuate", sim.clock.minute)).is_false()  # later orders ignored


func test_post_at_twenty_floors_finds_it_exactly_at_the_deadline() -> void:
	var w: Dictionary = FireTestKit.world(26, 23)
	var rec: ScareEvent = _scare(w)
	_run(w, 119)
	assert_bool(rec.is_active()).is_true()
	_run(w, 1)
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)


func test_post_out_of_range_does_not_help() -> void:
	var w: Dictionary = FireTestKit.world(26, 24)  # d = 21
	var rec: ScareEvent = _scare(w)
	_run(w, 120)
	assert_str(rec.outcome).is_equal(EventRecord.LOST)
	assert_str(rec.note_key).is_equal("evacuation_forced")


func test_police_ordered_by_minute_sixty_find_it_in_time() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: ScareEvent = _scare(w)
	_run(w, 60)
	assert_bool(sim.events.order(sim, rec.uid, "call_police", sim.clock.minute)).is_true()
	assert_bool(sim.events.order(sim, rec.uid, "call_police", sim.clock.minute)).is_false()
	_run(w, 60)
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)
	assert_str(rec.note_key).is_equal("found_by_police")
	assert_int(sim.settlement.current.event_costs).is_equal(5000)


func test_police_ordered_at_minute_sixty_one_are_too_late() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	_incomes(w, 30000)
	var rec: ScareEvent = _scare(w)
	_run(w, 61)
	sim.events.order(sim, rec.uid, "call_police", sim.clock.minute)
	_run(w, 59)
	assert_str(rec.outcome).is_equal(EventRecord.LOST)
	assert_int(rec.loss).is_equal(22500)


func test_ordered_evacuation_loses_sixty_percent_and_closes_three_floors() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	_incomes(w, 30000)
	var p: Person = FireTestKit.add_person(sim, 901, w["o1"], 3)
	var rec: ScareEvent = _scare(w)
	var funds0: int = sim.model.funds
	assert_bool(sim.events.order(sim, rec.uid, "evacuate", sim.clock.minute)).is_true()
	assert_str(rec.outcome).is_equal(EventRecord.LOST)
	assert_int(rec.loss).is_equal(13500)
	assert_int(sim.model.funds).is_equal(funds0 - 13500)
	assert_int(sim.settlement.current.event_losses).is_equal(13500)
	assert_float(p.stress).is_equal_approx(10.0, 0.001)
	_run(w, 1)
	assert_array(sim.closed_floor_list()).is_equal([2, 3, 4])
	_run(w, 178)  # 179 minutes after the order: still closed
	assert_array(sim.closed_floor_list()).is_equal([2, 3, 4])
	_run(w, 1)  # 180 minutes after the order: reopened
	assert_array(sim.closed_floor_list()).is_empty()


func test_doing_nothing_forces_evacuation_at_the_deadline_with_full_loss_and_stress() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	_incomes(w, 30000)
	var p: Person = FireTestKit.add_person(sim, 902, w["o1"], 3)
	var rec: ScareEvent = _scare(w)
	_run(w, 119)
	assert_bool(rec.is_active()).is_true()
	_run(w, 1)
	assert_str(rec.outcome).is_equal(EventRecord.LOST)
	assert_int(rec.loss).is_equal(22500)
	assert_float(p.stress).is_equal_approx(20.0, 0.001)
	assert_bool(sim.is_floor_closed(3)).is_true()


func test_loss_is_capped_and_the_funds_floor_limits_the_charge() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	_incomes(w, 3000000)
	var rec: ScareEvent = _scare(w)
	sim.events.order(sim, rec.uid, "evacuate", sim.clock.minute)
	assert_int(rec.cost_full).is_equal(150000)
	var w2: Dictionary = FireTestKit.world()
	var sim2: Simulation = w2["sim"]
	_incomes(w2, 30000)
	sim2.model.funds = -40000
	var rec2: ScareEvent = _scare(w2)
	sim2.events.order(sim2, rec2.uid, "evacuate", sim2.clock.minute)
	assert_int(rec2.cost_full).is_equal(13500)
	assert_int(rec2.cost_charged).is_equal(10000)  # headroom to -50,000
	assert_int(sim2.model.funds).is_equal(-50000)


func test_police_order_is_refused_below_the_funds_floor() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: ScareEvent = _scare(w)
	sim.model.funds = -46000
	assert_bool(sim.events.order(sim, rec.uid, "call_police", sim.clock.minute)).is_false()


func test_bulldozed_target_resolves_the_scare_handled() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: ScareEvent = _scare(w)
	sim.model.bulldoze(Vector2i(20, 3))
	_run(w, 1)
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)
	assert_str(rec.note_key).is_equal("site_removed")


func test_scare_state_round_trips() -> void:
	var w: Dictionary = FireTestKit.world()
	var sim: Simulation = w["sim"]
	var rec: ScareEvent = _scare(w)
	sim.events.order(sim, rec.uid, "call_police", sim.clock.minute)
	var copy := ScareEvent.new()
	assert_bool(copy.load_dict(JSON.parse_string(JSON.stringify(rec.to_dict())))).is_true()
	assert_int(copy.police_min).is_equal(rec.police_min)
