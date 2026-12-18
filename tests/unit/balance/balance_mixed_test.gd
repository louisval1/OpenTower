extends GdUnitTestSuite
## S4 mixed strategy: registry and resident-share target.


func test_registry_returns_mixed_strategy_for_id_and_name() -> void:
	assert_str(BalanceStrategy.create("s4").id()).is_equal("S4")
	assert_str(BalanceStrategy.create("mixed").id()).is_equal("S4")
	assert_bool(BalanceStrategy.create("S4").is_implemented()).is_true()


func test_want_resident_under_target() -> void:
	assert_bool(BalanceRules.want_resident(0, 60, 0.45)).is_true()
	assert_bool(BalanceRules.want_resident(40, 60, 0.45)).is_true()
	assert_bool(BalanceRules.want_resident(45, 55, 0.45)).is_false()
	assert_bool(BalanceRules.want_resident(60, 40, 0.45)).is_false()


func test_offices_only_before_condos_unlock() -> void:
	var s: BalanceSession = BalanceSession.create(20261217, BalanceRunner.load_config())
	var m := StrategyMixed.new()
	assert_str(m.pick_room(s)).is_equal("office")
	s.model.tier = 3
	assert_str(m.pick_room(s)).is_equal("office")  # empty tower: no share to correct yet
	assert_float(m.resident_target(s)).is_equal(0.45)


const V: Dictionary = {"office_share_max": 0.46, "resident_share_max": 0.46, "guest_share_target": 0.06, "hotel_max_rooms": 120}


func test_tier_v_pick_builds_hotels_then_condos_and_never_offices_over_the_cap() -> void:
	assert_str(BalanceRules.tier_v_pick(590, 482, 2, 0, V)).is_equal("hotel")  # guests under 6%
	assert_str(BalanceRules.tier_v_pick(590, 482, 2, 120, V)).is_equal("condo")  # hotel cap reached: residents 45% < 46%
	assert_str(BalanceRules.tier_v_pick(400, 300, 70, 10, V)).is_equal("condo")  # residents under 46%
	assert_str(BalanceRules.tier_v_pick(400, 450, 80, 10, V)).is_equal("office")  # workers under 46%, residents over
	assert_str(BalanceRules.tier_v_pick(500, 500, 80, 10, V)).is_equal("hotel")  # both over: hotels


func test_office_over_trigger() -> void:
	assert_bool(BalanceRules.office_over(590, 482, 2, 0.48)).is_true()
	assert_bool(BalanceRules.office_over(450, 482, 70, 0.48)).is_false()
	assert_bool(BalanceRules.office_over(0, 0, 0, 0.48)).is_false()


func test_tier_v_mode_starts_at_tier_four_and_picks_hotels_first() -> void:
	var s: BalanceSession = BalanceSession.create(20261217, BalanceRunner.load_config())
	var m := StrategyMixed.new()
	assert_bool(m.tier_v_mode(s)).is_false()
	s.model.tier = 4
	s.sim.tier_state.current = 4
	assert_bool(m.tier_v_mode(s)).is_true()
	assert_str(m.pick_room(s)).is_equal("hotel_double")  # empty tower: guests 0 < 6% of the total, so a hotel first
