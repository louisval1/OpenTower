extends GdUnitTestSuite
## Sky lobby / express lift / upper lift stack rules of the balance bot (spec 2.0) and the condo share rule.


func _session() -> BalanceSession:
	var s: BalanceSession = BalanceSession.create(20261217, BalanceRunner.load_config())
	s.model.tier = 3  # fixture only: unlocks express_lift and sky_lobby without playing to tier III
	s.model.funds = 20000000
	return s


func test_concourse_floors_are_multiples_of_every() -> void:
	assert_bool(BalanceRules.is_concourse(30, 30, true)).is_true()
	assert_bool(BalanceRules.is_concourse(60, 30, true)).is_true()
	assert_bool(BalanceRules.is_concourse(29, 30, true)).is_false()
	assert_bool(BalanceRules.is_concourse(30, 30, false)).is_false()


func test_stack_stops_start_at_the_sky_base() -> void:
	assert_array(BalanceRules.stack_stops(0, 2, 30, 59)).is_equal([30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44])
	assert_int(BalanceRules.stack_stops(1, 2, 30, 59)[1]).is_equal(45)


func test_condo_share_rule_keeps_residents_under_the_cap() -> void:
	assert_bool(BalanceRules.condo_fits(0, 60, 8, 0.56)).is_true()
	assert_bool(BalanceRules.condo_fits(100, 60, 8, 0.56)).is_false()


func test_sky_lobby_and_express_reach_floor_30_and_stack_opens_above() -> void:
	var s: BalanceSession = _session()
	assert_int(s.h_max()).is_equal(99)
	var guard: int = 0
	while s.working_floor < 32 and guard < 400:
		guard += 1
		s.begin_day()
		s.advance_floor()
	assert_int(s.working_floor).is_equal(32)
	assert_str(s.sky_note).is_equal("")
	assert_int(s.express_top).is_equal(30)
	assert_bool(s.stacks.has(1)).is_true()
	assert_int(int((s.stacks[1] as Dictionary)["top"])).is_greater_equal(32)
	assert_bool(s.is_concourse(30)).is_true()
	assert_int(s.find_slot("office", 30)).is_equal(-1)


func test_h_max_stays_29_before_tier_iii() -> void:
	var s: BalanceSession = BalanceSession.create(20261217, BalanceRunner.load_config())
	assert_int(s.h_max()).is_equal(29)


func test_occupied_stack_column_closes_the_stack_without_holding_the_climb() -> void:
	var s: BalanceSession = _session()
	var guard: int = 0
	while s.working_floor < 32 and guard < 400:
		guard += 1
		s.begin_day()
		s.advance_floor()
	var st: Dictionary = s.stacks[1] as Dictionary
	var x: int = int((s.cfg["shaft_xs"] as Array)[1]) + s._stack_dx(1)
	for f: int in range(30, 36):
		s.ensure_slab(f, x, 4)
	assert_int(s.model.place_shaft("service_lift", Vector2i(x, 33), 2)).is_equal(TowerModel.Result.OK)
	assert_bool(s._stack_open_shaft(st, x, int(st["top"]))).is_false()
	assert_bool(bool(st.get("closed", false))).is_true()
	assert_str(s.sky_note).contains("refused (8)")
