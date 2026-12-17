extends GdUnitTestSuite
## TutorialHintLadder: levels from stuck_s times multipliers (tutorial-ux-spec section 8, data supersedes seconds).

var _cfg: TutorialConfig


func before_test() -> void:
	_cfg = TutorialConfig.load_from_file()


func test_levels_follow_stuck_s_times_multipliers() -> void:
	var l := TutorialHintLadder.new(_cfg)
	l.reset("t02")
	var s: float = float(_cfg.step("t02")["stuck_s"])
	l.note_idle(s - 0.5)
	assert_int(l.level).is_equal(0)
	l.note_idle(0.6)
	assert_int(l.level).is_equal(1)
	l.note_idle(s)
	assert_int(l.level).is_equal(2)
	l.note_idle(s)
	assert_int(l.level).is_equal(3)
	l.note_idle(10000.0)
	assert_int(l.level).is_equal(3)


func test_relevant_input_restarts_idle_but_level_is_latched() -> void:
	var l := TutorialHintLadder.new(_cfg)
	l.reset("t02")
	l.note_idle(float(_cfg.step("t02")["stuck_s"]) + 1.0)
	assert_int(l.level).is_equal(1)
	l.note_input(true)
	assert_float(l.idle_s).is_equal(0.0)
	assert_int(l.level).is_equal(1)


func test_three_off_target_clicks_reach_level_two_without_resetting_idle() -> void:
	var l := TutorialHintLadder.new(_cfg)
	l.reset("t03")
	l.note_idle(1.0)
	for i: int in 3:
		l.note_input(false)
	assert_int(l.level).is_equal(2)
	assert_float(l.idle_s).is_equal(1.0)


func test_reset_clears_everything_and_level_changed_fires_once_per_rise() -> void:
	var l := TutorialHintLadder.new(_cfg)
	var seen: Array[int] = []
	l.level_changed.connect(func(v: int) -> void: seen.append(v))
	l.reset("t02")
	l.note_idle(100000.0)
	assert_array(seen).contains_exactly([3])
	l.reset("t03")
	assert_int(l.level).is_equal(0)
	assert_float(l.idle_s).is_equal(0.0)


func test_no_counting_before_reset_and_zero_stuck_never_escalates() -> void:
	var l := TutorialHintLadder.new(_cfg)
	l.note_idle(1000.0)
	assert_int(l.level).is_equal(0)
	var c := TutorialConfig.from_dict({"hint_ladder_multipliers": [1, 2, 3], "steps": {"x": {"stuck_s": 0}}})
	var l2 := TutorialHintLadder.new(c)
	l2.reset("x")
	l2.note_idle(1000.0)
	assert_int(l2.level).is_equal(0)
