extends GdUnitTestSuite
## Save state of the simulation core (clock, ledger, tier state, settlement, Simulation scalars
## and event queue). Story type: Logic (BLOCKING).


func _json(d: Dictionary) -> String:
	return JSON.stringify(d, "", true)


## Round trip through real JSON text, as the save file does.
func _through_json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d)) as Dictionary


func _tower() -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	m.place("office", Vector2i(20, 2))
	m.place("apartment", Vector2i(20, 1))
	return m


func test_clock_round_trip_and_rejects_bad_data() -> void:
	var a := SimClock.new(SimFixtures.make_config())
	a.minute = 1234
	a.advance(0.37)
	var b := SimClock.new(SimFixtures.make_config())
	assert_bool(b.load_dict(_through_json(a.to_dict()))).is_true()
	assert_str(_json(b.to_dict())).is_equal(_json(a.to_dict()))
	var before: String = _json(b.to_dict())
	assert_bool(b.load_dict({"minute": -1, "speed": 1, "acc": 0.0})).is_false()
	assert_bool(b.load_dict({"minute": 5, "speed": 99, "acc": 0.0})).is_false()
	assert_bool(b.load_dict({"minute": 5, "speed": 1, "acc": 1.5})).is_false()
	assert_bool(b.load_dict({"minute": "x", "speed": 1, "acc": 0.0})).is_false()
	assert_bool(b.load_dict({})).is_false()
	assert_str(_json(b.to_dict())).is_equal(before)


func test_ledger_round_trip_keeps_ints() -> void:
	var a := Ledger.new()
	a.quarter = 3
	a.rent = 1000
	a.upkeep = 250
	a.closing_funds = -40
	var b := Ledger.new()
	assert_bool(b.load_dict(_through_json(a.to_dict()))).is_true()
	assert_str(_json(b.to_dict())).is_equal(_json(a.to_dict()))
	assert_int(b.rent).is_equal(1000)
	assert_int(b.closing_funds).is_equal(-40)
	assert_bool(b.load_dict({"rent": 1})).is_false()
	assert_int(b.rent).is_equal(1000)
	var bad: Dictionary = a.to_dict()
	bad["grants"] = "lots"
	assert_bool(b.load_dict(bad)).is_false()


func test_tier_state_round_trip_and_rejects_bad_data() -> void:
	var a := TierState.new()
	a.current = 2
	a.hold_count = 1
	a.awarded_quarter[2] = 4
	a.history.append({"quarter": 4, "target_tier": 2, "size": 12.5, "content": 0.5, "wait": -1.0,
			"mix": 0.75, "qualifies": true, "hold_count": 1, "build_met": false, "awarded": false})
	var b := TierState.new()
	assert_bool(b.load_dict(_through_json(a.to_dict()))).is_true()
	assert_str(_json(b.to_dict())).is_equal(_json(a.to_dict()))
	assert_int(b.awarded_quarter[2]).is_equal(4)
	var before: String = _json(b.to_dict())
	var bad: Dictionary = a.to_dict()
	bad["current"] = 9
	(bad["history"][0] as Dictionary)["qualifies"] = "yes"
	assert_bool(b.load_dict(bad)).is_false()
	assert_bool(b.load_dict({"current": 1, "hold_count": 0, "history": [], "awarded_quarter": [[1]]})).is_false()
	assert_str(_json(b.to_dict())).is_equal(before)


func test_settlement_round_trip_and_rejects_bad_data() -> void:
	var a := Settlement.new()
	a.record_snack_sale(30)
	a.close_quarter(0, 500, 100, {"spent": 40, "refunded": 5})
	a.record_hotel_stay(60)
	var b := Settlement.new()
	assert_bool(b.load_dict(_through_json(a.to_dict()))).is_true()
	assert_str(_json(b.to_dict())).is_equal(_json(a.to_dict()))
	assert_int(b.history.size()).is_equal(1)
	var before: String = _json(b.to_dict())
	assert_bool(b.load_dict({"current": {}, "history": []})).is_false()
	assert_bool(b.load_dict({"current": a.current.to_dict(), "history": [5]})).is_false()
	assert_str(_json(b.to_dict())).is_equal(before)


func test_simulation_round_trip_midrun() -> void:
	var a: Simulation = SimFixtures.make_sim(_tower())
	SimFixtures.run_to(a, 1, 400)
	var data: Dictionary = _through_json(a.to_dict())
	var b: Simulation = SimFixtures.make_sim(_tower())
	assert_bool(b.load_dict(data)).is_true()
	assert_str(_json(b.to_dict())).is_equal(_json(a.to_dict()))
	assert_int(b.clock.minute).is_equal(a.clock.minute)


func test_simulation_rejects_bad_data_and_stays_unchanged() -> void:
	var a: Simulation = SimFixtures.make_sim(_tower())
	SimFixtures.run_to(a, 1, 100)
	var before: String = _json(a.to_dict())
	var bad: Dictionary = a.to_dict()
	bad["clock"] = {"minute": -5, "speed": 1, "acc": 0.0}
	assert_bool(a.load_dict(bad)).is_false()
	var bad2: Dictionary = a.to_dict()
	bad2["people"] = {"next_person_uid": 1}
	assert_bool(a.load_dict(bad2)).is_false()
	var bad3: Dictionary = a.to_dict()
	bad3["last_content"] = [1]
	assert_bool(a.load_dict(bad3)).is_false()
	assert_bool(a.load_dict({})).is_false()
	assert_str(_json(a.to_dict())).is_equal(before)


func test_simulation_event_queue_survives() -> void:
	var a: Simulation = SimFixtures.make_sim(_tower())
	SimFixtures.run_to(a, 1, 500)
	assert_int(((a.to_dict()["people"] as Dictionary)["queue"] as Array).size()).is_greater(0)
	var b: Simulation = SimFixtures.make_sim(_tower())
	assert_bool(b.load_dict(_through_json(a.to_dict()))).is_true()
	assert_str(_json(b.to_dict())).is_equal(_json(a.to_dict()))
