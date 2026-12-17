extends GdUnitTestSuite
## Ledger lines event_costs, event_losses, event_bonus (spec m6 2, 9). Story type: Logic (BLOCKING).


func test_lines_sum_to_net_funds_change() -> void:
	var sim: Simulation = EventTestKit.make_sim()
	EventTestKit.register_all(sim)
	var start: int = sim.model.funds
	var rec: EventRecord = sim.events.force(sim, "fire")
	sim.events.charge(sim, rec, 20000, false)
	sim.events.charge(sim, rec, 13500, true)
	sim.events.pay_bonus(sim, rec, 20000)
	var l: Ledger = sim.settlement.current
	assert_int(l.event_costs).is_equal(20000)
	assert_int(l.event_losses).is_equal(13500)
	assert_int(l.event_bonus).is_equal(20000)
	assert_int(l.event_net()).is_equal(-13500)
	assert_int(sim.model.funds - start).is_equal(l.event_net())


func test_event_lines_do_not_enter_quarter_posting() -> void:
	var l := Ledger.new()
	l.rent = 1000
	l.event_costs = 500
	l.event_bonus = 700
	assert_int(l.net()).is_equal(1000)
	assert_int(Settlement.amount_to_post(l)).is_equal(1000)


func test_ledger_round_trip_and_old_saves() -> void:
	var l := Ledger.new()
	l.event_costs = 5
	l.event_losses = 6
	l.event_bonus = 7
	var m := Ledger.new()
	assert_bool(m.load_dict(JSON.parse_string(JSON.stringify(l.to_dict())))).is_true()
	assert_int(m.event_losses).is_equal(6)
	var old: Dictionary = l.to_dict()
	for k: String in ["event_costs", "event_losses", "event_bonus"]:
		old.erase(k)
	assert_bool(m.load_dict(old)).is_true()
	assert_int(m.event_costs).is_equal(0)
