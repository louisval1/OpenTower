extends GdUnitTestSuite
## Landmark observation columns and the mixed bot's Sky Garden step (bot-only; the sim is read, never written).


func _session() -> BalanceSession:
	var s: BalanceSession = BalanceSession.create(20261217, BalanceRunner.load_config())
	s.model.tier = 5  # fixture only: unlocks the Sky Garden and the express lift without playing to tier V
	s.model.funds = 50000000
	return s


func test_landmark_state_reads_the_sim_at_start() -> void:
	var s: BalanceSession = _session()
	var lm: Dictionary = s.landmark_state()
	assert_int(int(lm["landmark_count"])).is_equal(0)
	assert_bool(bool(lm["landmark_achieved"])).is_false()
	assert_int(int(lm["sky_lobby_count"])).is_equal(0)
	assert_bool(bool(lm["garden_ok"])).is_false()


func test_garden_needs_the_express_column_first() -> void:
	var s: BalanceSession = _session()
	assert_bool(s.place_garden()).is_false()
	assert_int(s.count("sky_garden")).is_equal(0)


func test_garden_goes_above_floor_50_with_an_express_stop() -> void:
	var s: BalanceSession = _session()
	var guard: int = 0
	while s.working_floor < 62 and guard < 1500:
		guard += 1
		s.begin_day()
		s.advance_floor()
	assert_int(s.working_floor).is_greater_equal(62)
	s.begin_day()
	var placed: bool = s.place_garden()
	assert_bool(placed).override_failure_message("place_garden refused: %s" % s.sky_note).is_true()
	assert_int(s.count("sky_garden")).is_equal(1)
	for pl: TowerModel.Placement in s.model.placements():
		if pl.def_id == "sky_garden":
			assert_int(pl.cell.y).is_greater_equal(50)
			assert_bool(s.model.garden_has_express_stop(pl)).is_true()
	assert_bool(s.place_garden()).is_false()  # one garden only


func test_extending_the_express_column_keeps_the_garden_stop() -> void:
	var s: BalanceSession = _session()
	var guard: int = 0
	while s.working_floor < 62 and guard < 1500:
		guard += 1
		s.begin_day()
		s.advance_floor()
	var ok0: bool = s.place_garden()
	assert_bool(ok0).override_failure_message("place_garden refused: %s" % s.sky_note).is_true()
	while s.working_floor < 92 and guard < 3000:
		guard += 1
		s.begin_day()
		s.advance_floor()
	var top: int = s.express_top
	assert_int(top).override_failure_message("express column should have grown past the garden floor").is_greater(60)
	for pl: TowerModel.Placement in s.model.placements():
		if pl.def_id == "sky_garden":
			assert_bool(s.model.garden_has_express_stop(pl)).is_true()
