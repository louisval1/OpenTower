extends GdUnitTestSuite
## CSV schema and quarter convention of the balance simulator (spec section 3).

const IDS: Array[String] = ["office", "apartment"]


func test_columns_start_with_spec_fields_and_end_with_bot_counters_then_critic_columns() -> void:
	var cols: Array[String] = BalanceMetrics.columns(IDS)
	assert_str(cols[0]).is_equal("q")
	assert_bool(cols.has("size_gate")).is_true()
	assert_bool(cols.has("lift_wait_max_s")).is_true()
	assert_str(cols[cols.size() - 1]).is_equal("util_expansions")
	assert_int(cols.find("util_expansions")).is_equal(cols.find("ev_destroyed") + 1)
	assert_int(cols.find("util_unserved")).is_equal(cols.find("garden_ok") + 1)
	assert_int(cols.find("ev_started")).is_equal(cols.find("util_unserved") + 1)
	assert_int(cols.find("gate_wait_s")).is_equal(cols.find("dirty_count") + 1)
	assert_int(cols.find("landmark_count")).is_equal(cols.find("gate_wait_s") + 1)
	assert_int(cols.find("sky_lobby_count")).is_equal(cols.find("landmark_achieved") + 1)
	assert_int(cols.find("critic_floor")).is_equal(cols.find("actions") + 1)


func test_facility_columns_are_sorted_after_fixed_fields() -> void:
	var cols: Array[String] = BalanceMetrics.columns(IDS)
	var i: int = cols.find("n_apartment")
	assert_int(i).is_equal(BalanceMetrics.FIXED_COLUMNS.size())
	assert_str(cols[i + 1]).is_equal("n_office")


func test_row_has_one_value_per_column_and_na_default() -> void:
	var cols: Array[String] = BalanceMetrics.columns(IDS)
	var line: String = BalanceMetrics.row_line(cols, {"q": 3, "content": 0.5})
	var parts: PackedStringArray = line.split(",")
	assert_int(parts.size()).is_equal(cols.size())
	assert_str(parts[0]).is_equal("3")
	assert_str(parts[cols.find("content")]).is_equal("0.500")
	assert_str(parts[cols.find("mix")]).is_equal("-1")
	assert_bool(line.contains("\"")).is_false()


func test_value_formatting_floats_and_bools() -> void:
	assert_str(BalanceMetrics.format_value(1.23456)).is_equal("1.235")
	assert_str(BalanceMetrics.format_value(true)).is_equal("1")
	assert_str(BalanceMetrics.format_value(false)).is_equal("0")


func test_first_settled_quarter_reports_as_zero() -> void:
	# Convention: the quarter_settled argument is used as is (0-indexed), as in tier3_session_test.gd.
	var s: BalanceSession = BalanceSession.create(1, BalanceRunner.load_config())
	var seen: Array[int] = []
	s.sim.quarter_settled.connect(func(q: int, _l: Ledger) -> void: seen.append(BalanceMetrics.report_quarter(q)))
	var qlen: int = s.sim.config.days_per_quarter * s.sim.config.minutes_per_day
	for i: int in range(qlen * 2):
		s.sim.step_minute()
	assert_array(seen).is_equal([0, 1] as Array[int])


func test_event_counters_follow_started_and_ended_signals() -> void:
	var s: BalanceSession = BalanceSession.create(1, BalanceRunner.load_config())
	var rec := EventRecord.new()
	rec.type = "fire"
	s.sim.events.event_started.emit(rec)
	rec.outcome = EventRecord.LOST
	rec.destroyed = 2
	s.sim.events.event_ended.emit(rec)
	assert_int(int(s.event_counts["ev_started"])).is_equal(1)
	assert_int(int(s.event_counts["ev_fire"])).is_equal(1)
	assert_int(int(s.event_counts["ev_ended"])).is_equal(1)
	assert_int(int(s.event_counts["ev_lost"])).is_equal(1)
	assert_int(int(s.event_counts["ev_destroyed"])).is_equal(2)
