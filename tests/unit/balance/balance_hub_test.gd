extends GdUnitTestSuite
## Underground Transit Hub of the mixed bot (tier IV build gate) and the gate_wait_s observation column.


func _session() -> BalanceSession:
	var s: BalanceSession = BalanceSession.create(20261217, BalanceRunner.load_config())
	s.model.tier = 4  # fixture only: unlocks transit_hub without playing to tier IV
	s.model.funds = 20000000
	assert_bool(s.ensure_slab(0, 0, BalanceSession.LOT)).is_true()
	return s


func test_place_hub_builds_slabs_stairs_and_a_reachable_hub() -> void:
	var s: BalanceSession = _session()
	assert_bool(s.place_hub()).is_true()
	assert_int(s.count("transit_hub")).is_equal(1)
	assert_int(s.sim.reached_hubs().size()).is_equal(1)


func test_place_hub_is_refused_a_second_time() -> void:
	var s: BalanceSession = _session()
	assert_bool(s.place_hub()).is_true()
	assert_bool(s.place_hub()).is_false()
	assert_int(s.count("transit_hub")).is_equal(1)


func test_place_hub_is_refused_while_locked() -> void:
	var s: BalanceSession = _session()
	s.model.tier = 3
	assert_bool(s.place_hub()).is_false()


func test_mixed_bot_places_the_hub_through_the_build_list() -> void:
	var s: BalanceSession = _session()
	var m := StrategyMixed.new()
	assert_bool(m._place_build_id(s, "transit_hub")).is_true()
	assert_int(s.count("transit_hub")).is_equal(1)


func test_gate_wait_is_the_targeted_rows_wait_gate_or_minus_one() -> void:
	var s: BalanceSession = _session()
	assert_float(s._gate_wait_s({})).is_equal(-1.0)
	var row: PrestigeConfig.Row = s.sim.prestige.row_for(5)
	assert_float(s._gate_wait_s({"target_tier": 5})).is_equal(row.wait)
	assert_float(s._gate_wait_s({"target_tier": 2})).is_equal(-1.0)  # tier II has no wait gate
