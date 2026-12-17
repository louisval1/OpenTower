extends GdUnitTestSuite
## Director, feed and log save state (spec m6 5.3). Story type: Logic (BLOCKING).


func _json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


func test_active_event_round_trips_and_resumes() -> void:
	var a: Simulation = EventTestKit.make_sim()
	EventTestKit.register_all(a, 100)
	var rec: EventRecord = a.events.force(a, "fire", 7, 1000)
	a.events.order(a, rec.uid, "ok", 1010)
	a.events.charge(a, rec, 20000, false)
	a.events.critic_days.append(30)
	a.events.basements_built.append(-1)
	a.events.capsules_found = 1
	var saved: Dictionary = _json(a.to_dict())
	var b: Simulation = EventTestKit.make_sim()
	EventTestKit.register_all(b, 100)
	assert_bool(b.load_dict(saved)).is_true()
	assert_dict(_json(b.to_dict())).is_equal(saved)
	var r2: EventRecord = b.events.active()[0]
	assert_int(r2.target_uid).is_equal(7)
	assert_int(r2.orders.size()).is_equal(1)
	assert_bool(b.problem_feed.has_key(r2.feed_key())).is_true()
	assert_int(b.event_log.size()).is_equal(1)
	# both end at the same minute after resuming
	b.events.tick(b, 1100)
	a.events.tick(a, 1100)
	assert_int(b.events.active().size()).is_equal(0)
	assert_int(a.events.active().size()).is_equal(0)
	assert_dict(_json(b.events.to_dict())).is_equal(_json(a.events.to_dict()))


func test_unregistered_kind_or_bad_data_refused_and_state_kept() -> void:
	var a: Simulation = EventTestKit.make_sim()
	EventTestKit.register_all(a)
	a.events.force(a, "fire")
	var saved: Dictionary = _json(a.to_dict())
	var b: Simulation = EventTestKit.make_sim()  # no kinds registered
	assert_bool(b.load_dict(saved)).is_false()
	assert_int(b.events.active().size()).is_equal(0)
	var bad: Dictionary = saved.duplicate(true)
	bad["events"]["active"] = "x"
	assert_bool(a.load_dict(bad)).is_false()
	assert_int(a.events.active().size()).is_equal(1)


func test_saves_without_event_sections_still_load() -> void:
	var a: Simulation = EventTestKit.make_sim()
	var d: Dictionary = _json(a.to_dict())
	for k: String in ["events", "event_log", "problem_feed"]:
		d.erase(k)
	assert_bool(EventTestKit.make_sim().load_dict(d)).is_true()


func test_inert_without_kinds_over_a_day_does_not_change_state() -> void:
	var sim: Simulation = EventTestKit.make_sim()
	var before: Dictionary = sim.events.to_dict()
	SimFixtures.run_to(sim, 2, 400)
	assert_dict(sim.events.to_dict()).is_equal(before)
	assert_int(sim.event_log.size()).is_equal(0)
	assert_int(sim.problem_feed.size()).is_equal(0)
