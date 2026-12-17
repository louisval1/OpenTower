extends GdUnitTestSuite
## Verdict banding of the balance simulator (design/quick-specs/balance-simulator.md section 4).

var _bands: BalanceBands


func before_test() -> void:
	_bands = BalanceBands.from_config(BalanceRunner.load_config()["bands"] as Dictionary)


func test_award_before_band_is_too_fast() -> void:
	assert_str(_bands.verdict(2, 2, 10)).is_equal("too_fast")


func test_award_on_band_edges_is_on_target() -> void:
	assert_str(_bands.verdict(2, 3, 10)).is_equal("on_target")
	assert_str(_bands.verdict(2, 5, 10)).is_equal("on_target")
	assert_str(_bands.verdict(3, 9, 20)).is_equal("on_target")
	assert_str(_bands.verdict(3, 13, 20)).is_equal("on_target")


func test_award_after_band_is_too_slow() -> void:
	assert_str(_bands.verdict(2, 6, 10)).is_equal("too_slow")
	assert_str(_bands.verdict(2, 7, 10)).is_equal("too_slow")
	assert_str(_bands.verdict(3, 16, 20)).is_equal("too_slow")


func test_not_awarded_past_stuck_quarter_is_stuck() -> void:
	assert_str(_bands.verdict(2, BalanceBands.NOT_AWARDED, 12)).is_equal("stuck")


func test_not_awarded_before_stuck_quarter_is_incomplete() -> void:
	assert_str(_bands.verdict(2, BalanceBands.NOT_AWARDED, 11)).is_equal("incomplete")


func test_unimplemented_tier_is_not_implemented() -> void:
	assert_str(_bands.verdict(4, 25, 30, false)).is_equal("not_implemented")
	assert_str(_bands.verdict(99, 1, 1)).is_equal("not_implemented")
