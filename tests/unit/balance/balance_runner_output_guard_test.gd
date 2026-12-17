extends GdUnitTestSuite
## BalanceRunner output-path guard: res:// and the project tree are refused, user:// and /tmp are allowed.
## Story type: Logic. Pure path checks; nothing is written.


func test_empty_out_dir_is_allowed() -> void:
	# Arrange / Act
	var ok: bool = BalanceRunner.is_output_path_allowed("")
	# Assert
	assert_bool(ok).is_true()


func test_res_protected_dirs_are_refused() -> void:
	# Arrange
	var paths: Array[String] = ["res://assets/data", "res://design", "res://src/x", "res://", "res://tools/../assets"]
	# Act / Assert
	for p: String in paths:
		assert_bool(BalanceRunner.is_output_path_allowed(p)).override_failure_message(p).is_false()


func test_absolute_path_inside_project_is_refused() -> void:
	# Arrange
	var inside: String = ProjectSettings.globalize_path("res://assets/out")
	# Act / Assert
	assert_bool(BalanceRunner.is_output_path_allowed(inside)).is_false()


func test_user_and_tmp_paths_are_allowed() -> void:
	# Arrange / Act / Assert
	assert_bool(BalanceRunner.is_output_path_allowed("user://balance_test")).is_true()
	assert_bool(BalanceRunner.is_output_path_allowed("/tmp/bal")).is_true()


func test_run_with_refused_out_dir_returns_output_refused_and_writes_nothing() -> void:
	# Arrange
	var strategy: BalanceStrategy = StrategyStub.new("S0")
	var out: String = "res://assets/balance_guard_probe"
	# Act (error is expected: assert_error captures the pushed error)
	var summary: Dictionary = {}
	await assert_error(func() -> void: summary.merge(BalanceRunner.new().run(strategy, 1, 1, out))).is_push_error(
			"BalanceRunner: refusing output path inside the project: %s" % out)
	# Assert
	assert_str(str(summary.get("end_reason", ""))).is_equal("output_refused")
	assert_bool(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(out))).is_false()
