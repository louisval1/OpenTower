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


func test_files_exist_after_first_quarter_and_final_matches_old_format() -> void:
	# Arrange
	var runner := BalanceRunner.new()
	var snap: Dictionary = {}
	runner.on_quarter_flushed = func(n: int) -> void:
		if n != 1:
			return
		var dir: String = OUT.path_join("S1_partial_probe")
		for d: String in DirAccess.get_directories_at(OUT):
			if d.begins_with("S1_s%d_" % SEED):
				dir = OUT.path_join(d)
		for f: String in ["quarters.csv", "diag.csv", "summary.json", "verdict.csv"]:
			snap[f] = FileAccess.get_file_as_string(dir.path_join(f))
	# Act
	var summary: Dictionary = runner.run(BalanceStrategy.create("S1"), SEED, 2, OUT)
	var dir: String = str(summary["run_dir"])
	# Assert: after quarter 1 header + 1 row, partial summary says running
	assert_int(str(snap["quarters.csv"]).split("\n", false).size()).is_equal(2)
	assert_int(str(snap["diag.csv"]).split("\n", false).size()).is_greater(1)
	var partial: Dictionary = JSON.parse_string(str(snap["summary.json"])) as Dictionary
	assert_str(str(partial["end_reason"])).is_equal("running")
	assert_int(int(partial["quarters_run"])).is_equal(1)
	assert_str(str(snap["verdict.csv"])).starts_with(BalanceRunner.VERDICT_HEADER)
	# Final files equal the old single-write format
	var cols: Array[String] = runner._columns(BalanceSession.create(SEED, runner.cfg))
	assert_str(FileAccess.get_file_as_string(dir.path_join("quarters.csv"))).is_equal(runner.csv_text(cols))
	assert_str(FileAccess.get_file_as_string(dir.path_join("diag.csv"))).is_equal("\n".join(runner.diag_lines) + "\n")
	var final: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("summary.json"))) as Dictionary
	assert_str(str(final["end_reason"])).is_not_equal("running")
	assert_int(int(final["quarters_run"])).is_equal(2)
	assert_str(FileAccess.get_file_as_string(dir.path_join("verdict.csv"))).is_equal(runner.verdict_text(summary))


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
