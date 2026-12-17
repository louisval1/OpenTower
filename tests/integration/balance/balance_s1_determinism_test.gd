extends GdUnitTestSuite
## S1 for 4 quarters twice with the same seed gives byte-identical quarters.csv and lift state hash.
## Story type: Integration. Writes only under user://balance_test.

const OUT: String = "user://balance_test"
const SEED: int = 20261217


func _run() -> Dictionary:
	var runner := BalanceRunner.new()
	var summary: Dictionary = runner.run(BalanceStrategy.create("S1"), SEED, 4, OUT)
	summary["csv"] = FileAccess.get_file_as_string(str(summary["run_dir"]).path_join("quarters.csv"))
	return summary


func test_s1_four_quarters_twice_is_identical() -> void:
	var a: Dictionary = _run()
	var b: Dictionary = _run()
	assert_int(int(a["quarters_run"])).is_equal(4)
	assert_str(str(a["csv"])).is_equal(str(b["csv"]))
	assert_int(int(a["lifts_state_hash"])).is_equal(int(b["lifts_state_hash"]))
	assert_int(str(a["csv"]).split("\n", false).size()).is_equal(5)
	assert_int(int(a["peak_population"])).is_greater(0)


func after() -> void:
	_remove_recursive(OUT)


func _remove_recursive(path: String) -> void:
	for f: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d: String in DirAccess.get_directories_at(path):
		_remove_recursive(path.path_join(d))
	DirAccess.remove_absolute(path)


func test_unimplemented_strategy_reports_not_implemented() -> void:
	# Arrange: S0 is still a stub strategy
	var strategy: BalanceStrategy = StrategyStub.new("S0")
	# Act
	var s: Dictionary = BalanceRunner.new().run(strategy, SEED, 4, "")
	# Assert
	assert_str(str(s["end_reason"])).is_equal("not_implemented")
