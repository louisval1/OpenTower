extends GdUnitTestSuite
## Scripted 10-floor tower on the shipping data, simulated headless for three quarters.
## Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const THREE_QUARTERS_MIN: int = 12 * 1440 + 1  ## just past the third settlement (day 12, 00:01)
const FLOOR4_OFFICE_X: int = 65


## Floors 1..9 over the 60-cell lobby, a zigzag stairs chain to floor 4, 8 offices on floors 1-4,
## 4 apartments, and `bars` snack bars on the lobby floor.
func _tower(bars: int = 1) -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	for f: int in range(1, 10):
		m.place_many("floor", TowerFixtures.row(30, f, 60))
	for y: int in range(4):
		assert_int(m.place("stairs", Vector2i(40 if y % 2 == 0 else 47, y))).is_equal(TowerModel.Result.OK)
	for f: int in range(1, 5):
		assert_int(m.place("office", Vector2i(55, f))).is_equal(TowerModel.Result.OK)
		assert_int(m.place("office", Vector2i(FLOOR4_OFFICE_X, f))).is_equal(TowerModel.Result.OK)
		assert_int(m.place("apartment", Vector2i(75, f))).is_equal(TowerModel.Result.OK)
	assert_int(m.place("snack_bar", Vector2i(55, 0))).is_equal(TowerModel.Result.OK)
	if bars > 1:
		assert_int(m.place("snack_bar", Vector2i(70, 0))).is_equal(TowerModel.Result.OK)
	return m


func _sim(m: TowerModel) -> Simulation:
	return Simulation.new(m, SimConfig.load_from_file(SIM_PATH))


func _ledger_text(sim: Simulation) -> String:
	var parts: Array[String] = []
	for l: Ledger in sim.ledgers():
		parts.append("q%d:%d/%d/%d/%d" % [l.quarter, l.rent, l.snack_sales, l.apartment_sales, l.upkeep])
	return "%s|funds=%d|pop=%d" % [";".join(parts), sim.model.funds, sim.population()]


func _run_minutes(sim: Simulation, minutes: int) -> void:
	for i: int in range(minutes):
		sim.step_minute()


func test_shipping_simulation_json_validates() -> void:
	assert_array(SimConfig.load_from_file(SIM_PATH).validate()).is_empty()


func test_same_ledger_twice() -> void:
	var a: Simulation = _sim(_tower())
	var b: Simulation = _sim(_tower())
	_run_minutes(a, THREE_QUARTERS_MIN - 360)
	_run_minutes(b, THREE_QUARTERS_MIN - 360)
	assert_int(a.ledgers().size()).is_equal(3)
	assert_str(_ledger_text(a)).is_equal(_ledger_text(b))
	assert_int(a.population()).is_equal(8 * 6 + 4 * 2)


func test_same_ledger_at_different_step_slicing() -> void:
	var slow: Simulation = _sim(_tower())
	var fast: Simulation = _sim(_tower())
	fast.set_speed(10)
	while slow.clock.minute < THREE_QUARTERS_MIN:
		slow.advance(0.083)  # about 1 game minute per frame at 1x
	while fast.clock.minute < THREE_QUARTERS_MIN:
		fast.advance(0.1)  # about 12 game minutes per frame at 10x
	while slow.clock.minute < fast.clock.minute:
		slow.step_minute()
	while fast.clock.minute < slow.clock.minute:
		fast.step_minute()
	assert_str(_ledger_text(fast)).is_equal(_ledger_text(slow))


func test_removing_the_stairs_turns_floor_4_offices_red_then_vacant() -> void:
	var m: TowerModel = _tower()
	var sim: Simulation = _sim(m)
	var f4_uid: int = m.placement_at(Vector2i(FLOOR4_OFFICE_X, 4)).uid
	var f1_uid: int = m.placement_at(Vector2i(FLOOR4_OFFICE_X, 1)).uid
	var grades: Array[int] = []
	sim.quarter_settled.connect(func(_q: int, _l: Ledger) -> void:
		grades.append(sim.facility_state(f4_uid).grade))
	_run_minutes(sim, 4 * 1440 - 360 + 1)  # quarter 0 settles
	assert_int(grades.size()).is_equal(1)
	assert_bool(sim.facility_state(f4_uid).occupied).is_true()
	assert_int(m.bulldoze(Vector2i(47, 3))).is_equal(TowerModel.Result.OK)  # the stairs linking floors 3-4
	_run_minutes(sim, 4 * 1440)
	assert_int(grades.size()).is_equal(2)
	assert_int(grades[1]).is_equal(FacilityState.Grade.RED)
	assert_bool(sim.facility_state(f4_uid).occupied).is_true()
	assert_int(sim.facility_state(f4_uid).red_streak).is_equal(1)
	assert_int(sim.facility_state(f4_uid).failed_trips).is_equal(0)  # counters reset at settlement
	assert_int(sim.facility_state(f4_uid).last_causes["failed_trips"]).is_greater(0)
	_run_minutes(sim, 4 * 1440)
	assert_int(grades.size()).is_equal(3)
	assert_bool(sim.facility_state(f4_uid).occupied).is_false()
	assert_str(sim.facility_state(f4_uid).status_text()).is_not_empty()
	assert_bool(sim.facility_state(f1_uid).occupied).is_true()
	assert_int(sim.population()).is_equal(6 * 6 + 3 * 2)  # floor-4 offices and apartment all vacate


func test_a_second_snack_bar_improves_the_first_bars_served_ratio() -> void:
	var one: TowerModel = _tower(1)
	var two: TowerModel = _tower(2)
	var sim_one: Simulation = _sim(one)
	var sim_two: Simulation = _sim(two)
	var bar_one: int = one.placement_at(Vector2i(55, 0)).uid
	var bar_two: int = two.placement_at(Vector2i(55, 0)).uid
	var ratio: Array[float] = [0.0, 0.0]
	var turned: Array[int] = [0, 0]
	sim_one.quarter_settled.connect(func(q: int, _l: Ledger) -> void:
		if q == 1:
			ratio[0] = sim_one.facility_state(bar_one).last_service)
	sim_two.quarter_settled.connect(func(q: int, _l: Ledger) -> void:
		if q == 1:
			ratio[1] = sim_two.facility_state(bar_two).last_service)
	_run_minutes(sim_one, 8 * 1440 - 360 + 1)
	_run_minutes(sim_two, 8 * 1440 - 360 + 1)
	assert_float(ratio[0]).is_less(1.0)
	assert_float(ratio[1]).is_greater(ratio[0])
