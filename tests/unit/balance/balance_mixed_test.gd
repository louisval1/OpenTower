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
