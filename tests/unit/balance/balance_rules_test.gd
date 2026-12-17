extends GdUnitTestSuite
## Reserve-cash rule and zoning of the balance bot (spec 2.0).

var _cfg: Dictionary


func before_test() -> void:
	_cfg = BalanceRunner.load_config()


func test_reserve_without_ledger_is_minimum_only() -> void:
	assert_int(BalanceRules.reserve(500000, 100000, false, _cfg)).is_equal(40000)


func test_reserve_is_upkeep_plus_half_queue() -> void:
	assert_int(BalanceRules.reserve(100000, 20000, true, _cfg)).is_equal(110000)


func test_reserve_never_below_minimum() -> void:
	assert_int(BalanceRules.reserve(1000, 0, true, _cfg)).is_equal(40000)


func test_can_afford_requires_reserve_left_after_purchase() -> void:
	assert_bool(BalanceRules.can_afford(100000, 60000, 40000)).is_true()
	assert_bool(BalanceRules.can_afford(100000, 60001, 40000)).is_false()


func test_zone_stops_split_height_between_shafts() -> void:
	assert_array(BalanceRules.zone_stops(0, 2, 12)).is_equal([0, 1, 2, 3, 4, 5, 6] as Array[int])
	assert_array(BalanceRules.zone_stops(1, 2, 12)).is_equal([0, 7, 8, 9, 10, 11, 12] as Array[int])


func test_crews_wanted_none_without_critic_suite() -> void:
	assert_int(BalanceRules.crews_wanted(0, 50, 20)).is_equal(0)


func test_crews_wanted_one_for_first_critic_suite() -> void:
	assert_int(BalanceRules.crews_wanted(1, 0, 20)).is_equal(1)
	assert_int(BalanceRules.crews_wanted(1, 18, 20)).is_equal(1)


func test_crews_wanted_one_more_per_twenty_rooms() -> void:
	assert_int(BalanceRules.crews_wanted(1, 19, 20)).is_equal(2)
	assert_int(BalanceRules.crews_wanted(2, 38, 20)).is_equal(3)
