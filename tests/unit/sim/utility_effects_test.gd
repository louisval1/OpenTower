class_name UtilityEffectsTest
extends GdUnitTestSuite
## ADR-0001 P3b consumers of the solved utility states, with utilities.enforce injected true through the
## UtilityConfig on the Simulation (assets/data/utilities.json stays off). Story type: Logic (BLOCKING).

const P: String = "power"
const W: String = "water"
const B: String = LineNetwork.BRANCH
const SX: int = UtilityStateTest.SX
const OFFICE1: Vector2i = Vector2i(SX + 2, 1)  ## served by make_model
const OFFICE2: Vector2i = Vector2i(SX + 2, 2)  ## power branch stops short: no conduit under it


static func _cfg(enforce: bool = true, starter_core: bool = false, over: Dictionary = {}) -> UtilityConfig:
	var c: UtilityConfig = UtilityConfig.load_from_file(UtilityConfig.DEFAULT_PATH)  # fresh object, not the cached default
	c.enforce = enforce
	c.starter_core = starter_core
	for k: String in over:
		c.set(k, over[k])
	return c


## Real catalog tower of UtilityStateTest plus stairs from the street to floors 1 and 2 (rooms must be reachable).
func _sim(enforce: bool = true) -> Simulation:
	var m: TowerModel = UtilityStateTest.make_model()
	assert_int(m.place("stairs", Vector2i(34, 0))).is_equal(TowerModel.Result.OK)
	assert_int(m.place("stairs", Vector2i(40, 1))).is_equal(TowerModel.Result.OK)
	var sim: Simulation = SimFixtures.make_sim(m)
	sim.utilities.cfg = _cfg(enforce)
	return sim


func _uid(sim: Simulation, cell: Vector2i) -> int:
	return sim.model.placement_at(cell).uid


func _wire_office2(sim: Simulation) -> void:
	sim.model.add_line_cells(P, B, UtilityStateTest._row(SX + 1, SX + 3, 2))
	sim.model.add_line_cells(W, B, UtilityStateTest._row(SX, SX + 3, 2))


func test_vacant_unserved_room_gets_no_utility_and_no_move_in() -> void:
	var sim: Simulation = _sim()
	var u1: int = _uid(sim, OFFICE1)
	var u2: int = _uid(sim, OFFICE2)
	SimFixtures.run(sim, 120)  # past move_in_max_minutes
	assert_bool(sim.facility_state(u1).occupied).is_true()  # served control room moved in
	var fs2: FacilityState = sim.facility_state(u2)
	assert_bool(fs2.occupied).is_false()
	assert_int(fs2.vacancy).is_equal(FacilityState.Vacancy.NO_UTILITY)
	assert_str(fs2.vacant_missing).is_equal(P)


func test_wiring_a_blocked_room_clears_no_utility_and_it_moves_in() -> void:
	var sim: Simulation = _sim()
	var u2: int = _uid(sim, OFFICE2)
	SimFixtures.run(sim, 120)
	assert_int(sim.facility_state(u2).vacancy).is_equal(FacilityState.Vacancy.NO_UTILITY)
	_wire_office2(sim)
	SimFixtures.run(sim, 120)
	var fs2: FacilityState = sim.facility_state(u2)
	assert_int(fs2.vacancy).is_not_equal(FacilityState.Vacancy.NO_UTILITY)
	assert_str(fs2.vacant_missing).is_equal("")
	assert_bool(fs2.occupied).is_true()


func test_enforce_off_ignores_missing_lines() -> void:
	var sim: Simulation = _sim(false)
	SimFixtures.run(sim, 120)
	var fs2: FacilityState = sim.facility_state(_uid(sim, OFFICE2))
	assert_bool(fs2.occupied).is_true()
	assert_bool(sim.utility_down(_uid(sim, OFFICE2), P)).is_false()


func test_occupied_room_mostly_down_for_a_day_accrues_no_rent_day() -> void:
	var sim: Simulation = _sim()
	var u1: int = _uid(sim, OFFICE1)
	SimFixtures.run(sim, 120)
	var fs: FacilityState = sim.facility_state(u1)
	assert_bool(fs.occupied).is_true()
	# Control: a served day adds an occupied day.
	SimFixtures.run_to(sim, 1, 5)
	var base: int = fs.occupied_days
	SimFixtures.run_to(sim, 2, 5)
	assert_int(fs.occupied_days).is_equal(base + 1)
	# Cut the power branch under the office: the next full day is down.
	sim.model.remove_line_cells(P, B, UtilityStateTest._row(SX, SX + 3, 1))
	SimFixtures.run_to(sim, 2, 20)  # solve picks it up
	assert_bool(sim.utility_down(u1, P)).is_true()
	var before: int = fs.occupied_days
	SimFixtures.run_to(sim, 3, 5)  # the day boundary at 3:00 closes a (nearly) fully down day
	assert_int(fs.occupied_days).is_equal(before)
	assert_int(fs.util_down_today).is_less(config_minutes(sim) / 2 + 1)  # reset at midnight


func config_minutes(sim: Simulation) -> int:
	return sim.config.minutes_per_day


func test_stress_add_formula_and_cap() -> void:
	var sim: Simulation = _sim()
	var fs := FacilityState.new()
	var days: float = float(sim.config.days_per_quarter)
	fs.no_power_minutes = 60.0 * days  # 1 h/day -> 3 * 1
	fs.no_water_minutes = 30.0 * days  # 0.5 h/day -> 2 * 0.5
	assert_float(sim._utility_stress_add(fs)).is_equal_approx(4.0, 0.0001)
	fs.no_power_minutes = 60.0 * days * 100.0  # capped at 40
	fs.no_water_minutes = 60.0 * days * 100.0
	assert_float(sim._utility_stress_add(fs)).is_equal_approx(80.0, 0.0001)  # 40 + 40
	fs.no_power_minutes = 0.0
	fs.no_water_minutes = 0.0
	assert_float(sim._utility_stress_add(fs)).is_equal(0.0)


func test_down_minutes_accrue_per_utility_for_occupied_room() -> void:
	var sim: Simulation = _sim()
	var u1: int = _uid(sim, OFFICE1)
	SimFixtures.run(sim, 120)
	sim.model.remove_line_cells(W, B, UtilityStateTest._row(SX, SX + 3, 1))
	SimFixtures.run(sim, 10)
	var fs: FacilityState = sim.facility_state(u1)
	assert_float(fs.no_power_minutes).is_equal(0.0)
	assert_float(fs.no_water_minutes).is_greater(5.0)


func test_grandfather_window_serves_rooms_then_expires() -> void:
	var sim: Simulation = _sim()
	sim.utilities.cfg.grandfather_days = 1
	var u2: int = _uid(sim, OFFICE2)
	SimFixtures.run(sim, 5)
	assert_bool(sim.utility_down(u2, P)).is_true()
	sim.start_grandfather()
	assert_bool(sim.utility_down(u2, P)).is_false()
	assert_bool(sim.utility_blocked(u2)).is_false()
	SimFixtures.run_to(sim, 1, 1400)  # still day 1: inside the window (through day now + 1)
	assert_bool(sim.utility_down(u2, P)).is_false()
	SimFixtures.run_to(sim, 2, 5)
	assert_bool(sim.utility_down(u2, P)).is_true()


func test_plant_upkeep_waived_only_tier_one_with_starter_core() -> void:
	var sim: Simulation = _sim()
	sim.utilities.cfg = _cfg(true, true)
	sim.utilities.cfg.plant_upkeep_waived_through_tier = 1  # pins the key's default of 1 (data may differ)
	assert_bool(sim._plant_upkeep_waived("power_station")).is_true()
	assert_bool(sim._plant_upkeep_waived("water_pumphouse")).is_true()
	assert_bool(sim._plant_upkeep_waived("office")).is_false()  # not a plant
	sim.tier_state.current = 2
	assert_bool(sim._plant_upkeep_waived("power_station")).is_false()  # through tier I only
	sim.tier_state.current = 1
	sim.utilities.cfg = _cfg(true, false)
	assert_bool(sim._plant_upkeep_waived("power_station")).is_false()
	sim.utilities.cfg = _cfg(false, true)
	assert_bool(sim._plant_upkeep_waived("power_station")).is_false()


func test_plant_upkeep_waived_through_tier_two_when_configured() -> void:
	var sim: Simulation = _sim()
	sim.utilities.cfg = _cfg(true, true)
	sim.utilities.cfg.plant_upkeep_waived_through_tier = 2
	sim.tier_state.current = 2
	assert_bool(sim._plant_upkeep_waived("power_station")).is_true()
	sim.tier_state.current = 3
	assert_bool(sim._plant_upkeep_waived("power_station")).is_false()


static func _plant_upkeep(id: String) -> int:
	var rows: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/facilities.json")) as Dictionary).get("facilities", [])
	for r: Dictionary in rows:
		if r.get("id", "") == id:
			return int((r["sim"] as Dictionary)["upkeep_per_quarter"])
	return -1


func test_plant_upkeep_waiver_changes_quarter_upkeep() -> void:
	var waived: Simulation = _sim()
	waived.utilities.cfg = _cfg(true, true)
	var paid: Simulation = _sim()
	paid.utilities.cfg = _cfg(true, false)
	var q: int = waived.config.minutes_per_day * waived.config.days_per_quarter + 400
	var f0: int = waived.model.funds
	var f1: int = paid.model.funds
	SimFixtures.run(waived, q)
	SimFixtures.run(paid, q)
	# Same tower, same seed: funds differ by exactly the two plants' quarterly upkeep.
	assert_int((waived.model.funds - f0) - (paid.model.funds - f1)).is_equal(_plant_upkeep("power_station") + _plant_upkeep("water_pumphouse"))
