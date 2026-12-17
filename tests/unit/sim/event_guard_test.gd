extends GdUnitTestSuite
## Fairness guards and lifecycle (spec m6 3.1). Story type: Logic (BLOCKING).

const DAY_OK: int = 20  ## past the 16-day grace


func _sim(targets: Callable = Callable()) -> Simulation:
	var sim: Simulation = EventTestKit.make_sim()
	EventTestKit.register_all(sim, 0, targets)
	return sim


func _ctx(sim: Simulation, day: int) -> Dictionary:
	return sim.events.build_ctx(sim, day)


func test_grace_blocks_first_sixteen_days_but_not_after() -> void:
	var sim: Simulation = _sim()
	assert_str(sim.events.guard_reason("fire", 15, _ctx(sim, 15))).is_equal("grace")
	assert_str(sim.events.guard_reason("fire", 16, _ctx(sim, 16))).is_equal("")


func test_capsule_is_not_a_rolled_type_so_grace_does_not_apply() -> void:
	var sim: Simulation = _sim()
	assert_bool(sim.event_config.rolled.has("time_capsule")).is_false()
	assert_str(sim.events.guard_reason("time_capsule", 3, _ctx(sim, 3))).is_equal("grace")  # only rolled types go through guards
	assert_bool(sim.events.force(sim, "time_capsule") != null).is_true()  # forced starts skip the guards


func test_min_tier_blocks() -> void:
	var sim: Simulation = _sim()
	sim.tier_state.current = 2
	assert_str(sim.events.guard_reason("power_cut", DAY_OK, _ctx(sim, DAY_OK))).is_equal("tier")
	assert_str(sim.events.guard_reason("fire", DAY_OK, _ctx(sim, DAY_OK))).is_equal("")


func test_one_major_at_a_time_and_one_new_major_per_day() -> void:
	var sim: Simulation = _sim()
	sim.events.force(sim, "fire", -1, DAY_OK * 1440 + 400)
	assert_str(sim.events.guard_reason("security_scare", DAY_OK, _ctx(sim, DAY_OK))).is_equal("major_active")
	assert_int(sim.events.active().size()).is_equal(1)


func test_cooldown_and_major_gap() -> void:
	var sim: Simulation = _sim()
	var rec: EventRecord = sim.events.force(sim, "fire", -1, DAY_OK * 1440 + 400)
	sim.events.end_event(sim, rec, EventRecord.HANDLED, DAY_OK * 1440 + 500)
	assert_str(sim.events.guard_reason("security_scare", DAY_OK + 1, _ctx(sim, DAY_OK + 1))).is_equal("major_gap")
	assert_str(sim.events.guard_reason("security_scare", DAY_OK + 2, _ctx(sim, DAY_OK + 2))).is_equal("")
	assert_str(sim.events.guard_reason("fire", DAY_OK + 5, _ctx(sim, DAY_OK + 5))).is_equal("cooldown")
	assert_str(sim.events.guard_reason("fire", DAY_OK + 6, _ctx(sim, DAY_OK + 6))).is_equal("")


func test_ceremony_day_blocks() -> void:
	var sim: Simulation = _sim()
	sim.tier_state.awarded_quarter[3] = 4  # awarded at the end of quarter 4: ceremony on day 20
	assert_str(sim.events.guard_reason("fire", 20, _ctx(sim, 20))).is_equal("ceremony")
	assert_str(sim.events.guard_reason("fire", 21, _ctx(sim, 21))).is_equal("")


func test_critic_day_and_day_before_block_majors_only() -> void:
	var sim: Simulation = _sim()
	sim.events.critic_days.append(25)
	assert_str(sim.events.guard_reason("fire", 23, _ctx(sim, 23))).is_equal("")
	assert_str(sim.events.guard_reason("fire", 24, _ctx(sim, 24))).is_equal("critic_quiet")
	assert_str(sim.events.guard_reason("fire", 25, _ctx(sim, 25))).is_equal("critic_quiet")
	assert_str(sim.events.guard_reason("fire", 26, _ctx(sim, 26))).is_equal("")
	assert_str(sim.events.guard_reason("pests", 24, _ctx(sim, 24))).is_equal("")


func test_ineligible_target_skips_the_roll() -> void:
	var sim: Simulation = _sim(func(_s: Simulation, _d: int) -> Array[int]: return [] as Array[int])
	EventTestKit.certain_rolls(sim)
	sim.events._daily_roll(sim, DAY_OK, DAY_OK * 1440 + 360)
	assert_int(sim.events.active().size()).is_equal(0)
	assert_str(str(sim.events.last_skip["reason"])).is_equal("no_target")
	assert_int(sim.events.skipped_rolls).is_greater(0)


func test_target_picked_by_hash_from_sorted_list() -> void:
	var sim: Simulation = _sim(func(_s: Simulation, _d: int) -> Array[int]: return [9, 3, 7] as Array[int])
	EventTestKit.certain_rolls(sim)
	sim.events._daily_roll(sim, DAY_OK, DAY_OK * 1440 + 360)
	var rec: EventRecord = sim.events.active()[0]
	var idx: int = SimHash.hash_range(sim.config.rng_seed, 0, DAY_OK, 12, 3)
	assert_int(rec.target_uid).is_equal([3, 7, 9][idx])
	assert_int(sim.events.active().size()).is_equal(1)  # first in type order wins; others blocked by one major


func test_blocked_roll_is_skipped_not_deferred() -> void:
	var sim: Simulation = _sim()
	EventTestKit.certain_rolls(sim)
	sim.events._daily_roll(sim, 5, 5 * 1440 + 360)  # grace
	assert_int(sim.events.active().size()).is_equal(0)
	assert_int(sim.events.skipped_rolls).is_equal(3)
	sim.events.natural_rolls = false
	sim.events.tick(sim, 6 * 1440 + 360)
	assert_int(sim.events.active().size()).is_equal(0)  # nothing is caught up later


func test_no_kind_registered_does_nothing() -> void:
	var sim: Simulation = EventTestKit.make_sim()
	EventTestKit.certain_rolls(sim)
	for t: String in ["fire", "security_scare", "power_cut"]:  # these kinds register by default; the rest still have none
		(sim.event_config.events[t] as Dictionary)["rate_q"] = 0.0
	sim.events.tick(sim, DAY_OK * 1440 + 360)
	assert_int(sim.events.active().size()).is_equal(0)
	assert_int(sim.events.skipped_rolls).is_equal(0)
	assert_int(sim.event_log.size()).is_equal(0)


func test_scale_zero_turns_natural_rolls_off() -> void:
	var sim: Simulation = _sim()
	EventTestKit.certain_rolls(sim)
	sim.event_config.event_rate_scale = 0.0
	sim.events.tick(sim, DAY_OK * 1440 + 360)
	assert_int(sim.events.active().size()).is_equal(0)


func test_funds_floor_charges_headroom_and_logs_full() -> void:
	var sim: Simulation = EventTestKit.make_sim(-40000)
	EventTestKit.register_all(sim)
	var rec: EventRecord = sim.events.force(sim, "fire")
	assert_int(sim.events.charged_amount(20000, -40000)).is_equal(10000)
	assert_int(sim.events.charged_amount(20000, -60000)).is_equal(0)
	var charged: int = sim.events.charge(sim, rec, 20000, false)
	assert_int(charged).is_equal(10000)
	assert_int(sim.model.funds).is_equal(-50000)
	var row: Dictionary = sim.event_log.row(rec.uid)
	assert_int(row["cost_full"]).is_equal(20000)
	assert_int(row["cost_charged"]).is_equal(10000)
	assert_int(sim.settlement.current.event_costs).is_equal(10000)


func test_lifecycle_signals_feed_log_and_order() -> void:
	var sim: Simulation = _sim()
	var seen: Array[String] = []
	sim.event_started.connect(func(r: EventRecord) -> void: seen.append("start:" + r.type))
	sim.event_ended.connect(func(r: EventRecord) -> void: seen.append("end:" + r.outcome))
	var feed_changes: Array[int] = [0]
	sim.problem_feed_changed.connect(func() -> void: feed_changes[0] += 1)
	var rec: EventRecord = sim.events.force(sim, "fire", -1, 500)
	assert_bool(sim.problem_feed.has_key(rec.feed_key())).is_true()
	assert_int(sim.problem_feed.ranked(500).size()).is_equal(1)
	assert_int(sim.event_log.row(rec.uid)["started_min"]).is_equal(500)
	assert_bool(sim.events.order(sim, rec.uid, "no", 510)).is_false()
	assert_bool(sim.events.order(sim, rec.uid, "ok", 510)).is_true()
	assert_int(rec.orders.size()).is_equal(1)
	sim.events.end_event(sim, rec, EventRecord.LOST, 600)
	sim.events.end_event(sim, rec, EventRecord.HANDLED, 700)  # ignored
	assert_str(rec.outcome).is_equal("lost")
	assert_bool(sim.problem_feed.has_key(rec.feed_key())).is_false()
	assert_str(sim.event_log.row(rec.uid)["outcome"]).is_equal("lost")
	assert_array(seen).is_equal(["start:fire", "end:lost"])
	assert_int(feed_changes[0]).is_greater(1)


func test_major_start_auto_slows_to_three() -> void:
	var sim: Simulation = _sim()
	sim.set_speed(10)
	sim.events.force(sim, "pests")
	assert_int(sim.speed()).is_equal(10)  # minor: no slow
	sim.events.force(sim, "fire")
	assert_int(sim.speed()).is_equal(3)
