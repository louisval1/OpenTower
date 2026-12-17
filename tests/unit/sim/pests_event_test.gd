extends GdUnitTestSuite
## Pests (spec m6 3.5). Story type: Logic (BLOCKING).


## World with hotel rooms r1..r3 side by side on floor 6 (uids ascending), r4 above r1, an apartment above r4 row.
func _world() -> Dictionary:
	var w: Dictionary = FireTestKit.world(12)
	var sim: Simulation = w["sim"]
	sim.model.credit(1000000)
	var cells: Dictionary = {"r1": Vector2i(20, 6), "r2": Vector2i(24, 6), "r3": Vector2i(28, 6), "apt": Vector2i(20, 7)}
	for k: String in cells:
		var kind: String = "apartment" if k == "apt" else "hotel_single"
		assert_int(sim.model.place(kind, cells[k])).is_equal(TowerModel.Result.OK)
		w[k] = sim.model.placement_at(cells[k]).uid
	return w


func _dirty(w: Dictionary, key: String, age: int) -> void:
	var sim: Simulation = w["sim"]
	var fs: FacilityState = sim._state_for(sim.model.placement(w[key]))
	fs.room = FacilityState.Room.DIRTY
	sim.dirty_since[w[key]] = -age


func _run(w: Dictionary, minutes: int) -> void:
	SimFixtures.run(w["sim"], minutes)


func test_forced_outbreak_makes_the_room_unrentable_and_flags_it() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: PestEvent = sim.events.force(sim, "pests", w["r1"]) as PestEvent
	assert_bool(sim.infested_rooms.has(w["r1"])).is_true()
	assert_int(sim.room_state(w["r1"])).is_equal(FacilityState.Room.DIRTY)
	assert_bool(rec.is_major).is_false()


func test_spawn_needs_a_day_of_dirt_and_caps_at_two_per_day() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.event_config.events["pests"]["spawn_p"] = 1.0
	sim.tier_state.current = 3
	_dirty(w, "r1", 1500)
	_dirty(w, "r2", 100)
	_dirty(w, "r3", 2000)
	PestEvent.daily_spawn(sim, 20, 20 * 1440 + 360, sim.events)
	var rec: PestEvent = sim.events.active_of_type("pests")[0] as PestEvent
	assert_array(rec.rooms.keys()).contains_exactly([w["r1"], w["r3"]])
	_dirty(w, "r2", 1500)
	PestEvent.daily_spawn(sim, 20, 20 * 1440 + 360, sim.events)
	assert_bool(rec.rooms.has(w["r2"])).is_true()  # max_spawn is per call (day); r2 is the next one


func test_spawn_is_blocked_by_the_grace_period() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.event_config.events["pests"]["spawn_p"] = 1.0
	sim.tier_state.current = 3
	_dirty(w, "r1", 5000)
	PestEvent.daily_spawn(sim, 3, 3 * 1440 + 360, sim.events)
	assert_array(sim.events.active_of_type("pests")).is_empty()


func test_spread_reaches_the_lowest_uid_neighbour_and_respects_the_cap() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	sim.event_config.events["pests"]["spread_p"] = 1.0
	var rec: PestEvent = sim.events.force(sim, "pests", w["r1"]) as PestEvent
	_run(w, 1441)
	assert_bool(rec.rooms.has(w["r2"])).is_true()
	var w2: Dictionary = _world()
	var sim2: Simulation = w2["sim"]
	sim2.event_config.events["pests"]["spread_p"] = 1.0
	sim2.event_config.events["pests"]["max_infested_total"] = 1
	var rec2: PestEvent = sim2.events.force(sim2, "pests", w2["r1"]) as PestEvent
	_run(w2, 1441)
	assert_int(rec2.rooms.size()).is_equal(1)


func test_exterminator_clears_everything_at_the_next_six() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: PestEvent = sim.events.force(sim, "pests", w["r1"]) as PestEvent
	assert_bool(sim.events.order(sim, rec.uid, PestEvent.ORDER_EXTERMINATOR, 0)).is_true()
	assert_int(rec.cost_full).is_equal(4000)
	_run(w, 1439)
	assert_bool(rec.is_active()).is_true()
	_run(w, 2)
	assert_bool(rec.is_active()).is_false()
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)
	assert_bool(sim.infested_rooms.is_empty()).is_true()


func test_adjacent_apartment_gives_notice_on_day_three_and_the_outbreak_is_lost() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: PestEvent = sim.events.force(sim, "pests", w["r1"]) as PestEvent
	sim._state_for(sim.model.placement(w["apt"])).occupied = true
	_run(w, 2 * 1440 + 361)
	assert_int(rec.vacated).is_equal(0)
	sim._state_for(sim.model.placement(w["apt"])).occupied = true
	_run(w, 1440)
	assert_int(rec.vacated).is_equal(1)
	sim.events.order(sim, rec.uid, PestEvent.ORDER_EXTERMINATOR, sim.clock.minute)
	_run(w, 1440)
	assert_str(rec.outcome).is_equal(EventRecord.LOST)


func test_bulldozed_room_ends_the_outbreak_handled() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: PestEvent = sim.events.force(sim, "pests", w["r1"]) as PestEvent
	sim.destroy_facility(w["r1"])
	_run(w, 2)
	assert_str(rec.outcome).is_equal(EventRecord.HANDLED)


func test_state_round_trip() -> void:
	var w: Dictionary = _world()
	var sim: Simulation = w["sim"]
	var rec: PestEvent = sim.events.force(sim, "pests", w["r1"]) as PestEvent
	rec.vacated = 1
	rec.lost_nights = 2
	var back := PestEvent.new()
	back.type = "pests"
	assert_bool(back.load_dict(rec.to_dict())).is_true()
	assert_dict(back.rooms).is_equal(rec.rooms)
	assert_int(back.vacated).is_equal(1)
	assert_int(back.lost_nights).is_equal(2)
