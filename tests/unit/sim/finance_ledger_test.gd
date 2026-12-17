extends GdUnitTestSuite
## Construction and refund lines, closing-funds chain, history trim, trend. Story type: Logic (BLOCKING).


func _tower() -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	m.place("office", Vector2i(20, 2))
	return m


func test_construction_line_matches_money_spent() -> void:
	var m: TowerModel = _tower()
	var spent: int = SimFixtures.START_FUNDS - m.funds
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 4, 1)
	var l: Ledger = sim.ledgers()[0]
	assert_int(l.construction_spent).is_equal(spent)
	assert_int(l.construction_refunded).is_equal(0)
	assert_int(l.costs_total()).is_equal(spent + l.upkeep)
	assert_int(l.total_net()).is_equal(l.income_total() - spent - l.upkeep)
	assert_int(l.closing_funds).is_equal(m.funds)


func test_refund_line_and_chain() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 4, 1)
	var l0: Ledger = sim.ledgers()[0]
	m.place("office", Vector2i(24, 2))
	m.bulldoze(Vector2i(24, 2))
	SimFixtures.run_to(sim, 8, 1)
	var l1: Ledger = sim.ledgers()[1]
	assert_int(l1.construction_spent).is_equal(18000)
	assert_int(l1.construction_refunded).is_equal(9000)
	assert_int(l1.construction_net()).is_equal(9000)
	assert_int(l1.closing_funds).is_equal(l0.closing_funds + l1.total_net() + l1.grants)
	assert_int(l1.closing_funds).is_equal(m.funds)


func test_categories_sum_to_net() -> void:
	var l := Ledger.new()
	l.rent = 195000
	l.snack_sales = 24000
	l.apartment_sales = 41000
	l.construction_spent = 310000
	l.upkeep = 38000
	assert_int(l.total_net()).is_equal(260000 - 348000)


func test_history_trims_oldest() -> void:
	var s := Settlement.new()
	s.max_history = 12
	for q: int in range(14):
		s.close_quarter(q, 0, 0)
	assert_int(s.history.size()).is_equal(12)
	assert_int(s.history[0].quarter).is_equal(2)


func test_trend_arrow_band() -> void:
	assert_int(Settlement.trend(1019, 1000, 0.02)).is_equal(0)
	assert_int(Settlement.trend(1020, 1000, 0.02)).is_equal(0)
	assert_int(Settlement.trend(1021, 1000, 0.02)).is_equal(1)
	assert_int(Settlement.trend(979, 1000, 0.02)).is_equal(-1)
	assert_int(Settlement.trend(-100, -50, 0.02)).is_equal(-1)
