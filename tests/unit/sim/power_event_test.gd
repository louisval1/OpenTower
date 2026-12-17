extends GdUnitTestSuite
## Power cut (spec m6 3.4, FD1). Story type: Logic (BLOCKING).


func _world() -> Dictionary:
	var w: Dictionary = FireTestKit.world(12)
	(w["sim"] as Simulation).model.credit(1000000)
	return w


func _cut(w: Dictionary) -> PowerCutEvent:
	var sim: Simulation = w["sim"]
	return sim.events.force(sim, "power_cut") as PowerCutEvent


func _run(w: Dictionary, minutes: int) -> void:
	SimFixtures.run(w["sim"], minutes)


func test_brownout_thirty_then_outage_sixty_with_frozen_lifts_and_dim() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.income_last_q = {1: 400000}
	var rec: PowerCutEvent = _cut(w)
	_run(w, 29)
	assert_bool(sim.power_out()).is_false()
	_run(w, 1)
	assert_bool(sim.power_out()).is_true()
	assert_bool(sim.lifts.offline).is_true()
	assert_float(sim.power_dim_factor()).is_less(1.0)
	assert_float(sim.config.escalator_climb_min_floor).is_equal_approx(3.0, 0.0001)
	_run(w, 60)
	assert_bool(sim.power_out()).is_false()
	assert_bool(sim.lifts.offline).is_false()
	assert_float(sim.power_dim_factor()).is_equal_approx(1.0, 0.0001)
	assert_str(rec.outcome).is_equal(EventRecord.LOST)
	assert_int(rec.loss).is_equal(25000)  # FD1: 0.25 x 400,000 / 4


func test_outage_bumps_the_planner_version_once_each_side() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	_cut(w)
	_run(w, 29)
	var v: int = sim.model.version
	_run(w, 1)
	assert_int(sim.model.version).is_equal(v + 1)
	_run(w, 59)
	assert_int(sim.model.version).is_equal(v + 1)
	_run(w, 1)
	assert_int(sim.model.version).is_equal(v + 2)


func test_plant_room_removes_the_outage_for_the_fuel_cost() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	assert_int(sim.model.place("plant_room", Vector2i(18, 9))).is_equal(TowerModel.Result.OK)
	var rec: PowerCutEvent = _cut(w)
	_run(w, 40)
	assert_bool(sim.power_out()).is_false()
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)
	assert_str(rec.note_key).is_equal("backup_holds")
	assert_int(rec.cost_full).is_equal(1500)
	assert_int(rec.loss).is_equal(0)


func test_generator_ordered_in_the_warning_gives_zero_outage() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: PowerCutEvent = _cut(w)
	_run(w, 15)
	assert_bool(sim.events.order(sim, rec.uid, PowerCutEvent.ORDER_GENERATOR, sim.clock.minute)).is_true()
	_run(w, 20)
	assert_bool(sim.power_out()).is_false()
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)
	assert_int(rec.cost_full).is_equal(8000)


func test_generator_ten_minutes_into_the_outage_is_handled_fifteen_is_lost() -> void:
	for pair: Array in [[10, EventRecord.HANDLED], [15, EventRecord.LOST]]:
		var w: Dictionary = _world()
		var sim: Simulation = w["sim"]
		var rec: PowerCutEvent = _cut(w)
		_run(w, 30 + int(pair[0]))
		assert_bool(sim.events.order(sim, rec.uid, PowerCutEvent.ORDER_GENERATOR, sim.clock.minute)).is_true()
		_run(w, 40)
		assert_str(rec.outcome).is_equal(pair[1])
		assert_bool(sim.power_out()).is_false()


func test_generator_order_refused_below_the_funds_floor_and_twice() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: PowerCutEvent = _cut(w)
	sim.model.funds = -45000
	assert_bool(sim.events.order(sim, rec.uid, PowerCutEvent.ORDER_GENERATOR, 1)).is_false()
	sim.model.funds = 100000
	assert_bool(sim.events.order(sim, rec.uid, PowerCutEvent.ORDER_GENERATOR, 1)).is_true()
	assert_bool(sim.events.order(sim, rec.uid, PowerCutEvent.ORDER_GENERATOR, 2)).is_false()


func test_state_round_trip_keeps_the_outage_fields() -> void:
	var w: Dictionary = _world()
	var rec: PowerCutEvent = _cut(w)
	_run(w, 45)
	var back := PowerCutEvent.new()
	back.type = "power_cut"
	assert_bool(back.load_dict(rec.to_dict())).is_true()
	assert_bool(back.outage_on).is_true()
	assert_int(back.outage_start).is_equal(rec.outage_start)
	assert_int(back.outage_end).is_equal(rec.outage_end)


func test_plant_room_bulldozed_in_the_warning_does_not_count() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	assert_int(sim.model.place("plant_room", Vector2i(18, 9))).is_equal(TowerModel.Result.OK)
	var rec: PowerCutEvent = _cut(w)
	_run(w, 10)
	assert_int(sim.model.bulldoze(Vector2i(18, 9))).is_equal(TowerModel.Result.OK)
	_run(w, 21)
	assert_bool(sim.power_out()).is_true()
	assert_bool(rec.outage_on).is_true()


func test_lifts_are_released_when_the_power_returns() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	_cut(w)
	_run(w, 31)
	assert_bool(sim.lifts.offline).is_true()
	_run(w, 60)
	assert_bool(sim.lifts.offline).is_false()
