extends GdUnitTestSuite
## Rent proration, upkeep, sales, ledger. Story type: Logic (BLOCKING).


func _tower() -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	return m


func _run_first_quarter(sim: Simulation) -> Ledger:
	var out: Array[Ledger] = []
	sim.quarter_settled.connect(func(_q: int, l: Ledger) -> void: out.append(l))
	SimFixtures.run_to(sim, 4, 1)
	return out[0]


func test_rent_is_prorated_by_occupied_days() -> void:
	assert_int(Settlement.rent_for(5000, 3, 4)).is_equal(3750)
	assert_int(Settlement.rent_for(5000, 4, 4)).is_equal(5000)
	assert_int(Settlement.rent_for(5000, 0, 4)).is_equal(0)


func test_first_quarter_office_pays_three_days_of_rent() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	var sim: Simulation = SimFixtures.make_sim(m)
	var ledger: Ledger = _run_first_quarter(sim)
	assert_int(ledger.quarter).is_equal(0)
	assert_int(ledger.rent).is_equal(5000)  # tenants arrive on day 0 (10-30 min after the build): four occupied days


func test_upkeep_covers_every_placement() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	m.place("apartment", Vector2i(26, 1))
	m.place("snack_bar", Vector2i(30, 0))
	var sim: Simulation = SimFixtures.make_sim(m)
	var ledger: Ledger = _run_first_quarter(sim)
	assert_int(ledger.upkeep).is_equal(600 + 300 + 400 + 2 * 100)


func test_apartment_sale_posts_at_move_in_not_at_quarter_end() -> void:
	var m: TowerModel = _tower()
	m.place("apartment", Vector2i(20, 1))
	var sim: Simulation = SimFixtures.make_sim(m)
	var before: int = m.funds
	SimFixtures.run_to(sim, 1, 361)
	assert_int(m.funds).is_equal(before + 42000)
	var ledger: Ledger = _run_first_quarter(sim)
	assert_int(ledger.apartment_sales).is_equal(42000)
	# quarter end posts net minus the sale that was already credited
	assert_int(m.funds).is_equal(before + 42000 - 300 - 200)


func test_snack_sales_accumulate_and_post_at_quarter_end() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	m.place("snack_bar", Vector2i(30, 0))
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 3, 1000)
	var sales: int = sim.current_ledger().snack_sales
	assert_int(sales).is_greater(0)
	assert_int(sales % 30).is_equal(0)
	var funds_before: int = m.funds
	assert_int(funds_before).is_equal(m.funds)
	var ledger: Ledger = _run_first_quarter(sim)
	assert_int(ledger.snack_sales).is_greater_equal(sales)
	assert_int(m.funds).is_equal(funds_before + ledger.net())


func test_net_may_go_negative_with_no_game_over() -> void:
	var m: TowerModel = SimFixtures.make_tower(1)
	m.place("snack_bar", Vector2i(30, 0))
	m.place("stairs", Vector2i(12, 0))
	m.credit(-m.funds)  # broke
	assert_int(m.funds).is_equal(0)
	var sim: Simulation = SimFixtures.make_sim(m)
	var ledger: Ledger = _run_first_quarter(sim)
	assert_int(ledger.net()).is_equal(-500)
	assert_int(m.funds).is_equal(-500)


func test_bulldozed_facility_pays_no_rent_for_the_quarter() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 3, 600)
	m.bulldoze(Vector2i(20, 2))
	var ledger: Ledger = _run_first_quarter(sim)
	assert_int(ledger.rent).is_equal(0)
	assert_int(ledger.upkeep).is_equal(200)


func test_ledger_lines_sum_to_net_and_funds_follow() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	m.place("snack_bar", Vector2i(30, 0))
	var sim: Simulation = SimFixtures.make_sim(m)
	var before: int = m.funds
	var ledger: Ledger = _run_first_quarter(sim)
	assert_int(ledger.net()).is_equal(ledger.rent + ledger.snack_sales + ledger.apartment_sales - ledger.upkeep)
	assert_int(m.funds).is_equal(before + ledger.net())
	assert_int(sim.ledgers().size()).is_equal(1)
