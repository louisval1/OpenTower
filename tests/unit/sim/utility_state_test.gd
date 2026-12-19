class_name UtilityStateTest
extends GdUnitTestSuite
## UtilityService (ADR-0001 P3a): states, dirty-flag timing, enforce/compute gating. Story type: Logic (BLOCKING).

const P: String = "power"
const W: String = "water"
const B: String = LineNetwork.BRANCH
const RS: String = LineNetwork.RISER
const SX: int = 50


static func _cells(a: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Variant in a:
		out.append(c as Vector2i)
	return out


static func _row(x0: int, x1: int, f: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in range(x0, x1 + 1):
		out.append(Vector2i(x, f))
	return out


## Plants at floor -1 (power x30..49, water x54..69), Utility Shaft x40 floors -1..2, office floor 1, office floor 2.
## Returns the model; `wire_water` false leaves the water side unwired.
static func make_model(wire_water: bool = true) -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	m.funds = 100000000
	m.place_many("lobby", TowerFixtures.row(30, 0, 60))
	for f: int in range(1, 4):
		m.place_many("floor", TowerFixtures.row(30, f, 60))
	m.place_many("floor", TowerFixtures.row(30, -1, 60))  # basement slab for the plants and the shaft base
	assert(m.place("power_station", Vector2i(30, -1)) == TowerModel.Result.OK)
	assert(m.place("water_pumphouse", Vector2i(54, -1)) == TowerModel.Result.OK)
	assert(m.place_shaft("utility_shaft", Vector2i(SX, -1), 4) == TowerModel.Result.OK)
	assert(m.place("office", Vector2i(SX + 2, 1)) == TowerModel.Result.OK)
	assert(m.place("office", Vector2i(SX + 2, 2)) == TowerModel.Result.OK)
	m.add_line_cells(P, B, _row(40, SX + 1, -1))
	m.add_line_cells(P, RS, _cells([Vector2i(SX, -1), Vector2i(SX, 0), Vector2i(SX, 1), Vector2i(SX, 2)]))
	m.add_line_cells(P, B, _row(SX, SX + 3, 1))
	m.add_line_cells(P, B, _row(SX, SX, 2))  # floor 2 branch stops at the riser; the office port (SX+1) has no line
	if wire_water:
		m.add_line_cells(W, B, _row(SX, 60, -1))
		m.add_line_cells(W, RS, _cells([Vector2i(SX, -1), Vector2i(SX, 0), Vector2i(SX, 1), Vector2i(SX, 2)]))
		m.add_line_cells(W, B, _row(SX, SX + 3, 1))
	return m


func _uid(m: TowerModel, cell: Vector2i) -> int:
	return m.placement_at(cell).uid


func test_states_small_tower() -> void:
	var m: TowerModel = make_model()
	var svc := UtilityService.new(m)
	assert_bool(svc.update(1)).is_true()
	var o1: int = _uid(m, Vector2i(SX + 2, 1))
	var o2: int = _uid(m, Vector2i(SX + 2, 2))
	assert_int(svc.state(o1, P)).is_equal(UtilityService.OK)
	assert_int(svc.state(o1, W)).is_equal(UtilityService.OK)
	assert_bool(svc.is_served(o1)).is_true()
	# Office 2: floor 2 branch stops at the riser cell; no line on its ports (SX+1, SX+2): NONE.
	assert_int(svc.state(o2, P)).is_equal(UtilityService.NONE)
	assert_bool(svc.is_served(o2)).is_false()
	assert_bool(svc.is_served(99999)).is_false()


func test_dead_when_conduit_without_path_and_water_missing() -> void:
	var m: TowerModel = make_model(false)
	var svc := UtilityService.new(m)
	svc.update(1)
	var o1: int = _uid(m, Vector2i(SX + 2, 1))
	assert_int(svc.state(o1, P)).is_equal(UtilityService.OK)
	assert_int(svc.state(o1, W)).is_equal(UtilityService.NONE)  # no water conduit at all
	assert_bool(svc.is_served(o1)).is_false()  # both utilities required
	# Conduit under the office on floor 2 but cut from the tree: DEAD.
	m.add_line_cells(P, B, _row(SX + 1, SX + 3, 2))
	svc.update(1)
	var o2: int = _uid(m, Vector2i(SX + 2, 2))
	assert_int(svc.state(o2, P)).is_equal(UtilityService.OK)  # joined via x41 on floor 2
	m.remove_line_cells(P, B, _cells([Vector2i(SX + 1, 2)]))
	svc.update(1)
	assert_int(svc.state(o2, P)).is_equal(UtilityService.DEAD)


func test_dirty_flag_one_solve_per_change_at_next_update() -> void:
	var m: TowerModel = make_model()
	var svc := UtilityService.new(m)
	svc.update(1)
	assert_int(svc.solve_count).is_equal(1)
	for i: int in range(5):  # clean minutes: no solve
		svc.update(1)
	assert_int(svc.solve_count).is_equal(1)
	# Several edits inside one minute: nothing solves until the next update, then exactly once.
	m.add_line_cells(P, B, _row(SX + 2, SX + 3, 2))
	m.add_line_cells(W, B, _row(SX + 4, SX + 5, 1))
	assert_int(svc.solve_count).is_equal(1)
	svc.update(1)
	assert_int(svc.solve_count).is_equal(2)
	svc.update(1)
	assert_int(svc.solve_count).is_equal(2)
	svc.update(2)  # tier change dirties
	assert_int(svc.solve_count).is_equal(3)
	assert_int(m.place("office", Vector2i(SX + 12, 1))).is_equal(TowerModel.Result.OK)  # placement change dirties
	svc.update(2)
	assert_int(svc.solve_count).is_equal(4)


func test_simulation_solves_only_at_minute_start() -> void:
	var m: TowerModel = make_model()
	var sim: Simulation = SimFixtures.make_sim(m)
	sim.step_minute()
	var n: int = sim.utilities.solve_count
	assert_int(n).is_equal(1)
	m.add_line_cells(P, B, _row(SX + 2, SX + 3, 2))
	m.add_line_cells(W, B, _row(SX + 2, SX + 3, 2))
	assert_int(sim.utilities.solve_count).is_equal(n)
	sim.step_minute()
	assert_int(sim.utilities.solve_count).is_equal(n + 1)
	sim.step_minute()
	assert_int(sim.utilities.solve_count).is_equal(n + 1)


func test_no_plants_and_enforce_off_skips_solve() -> void:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	m.place_many("floor", TowerFixtures.row(30, 1, 20))
	m.place("office", Vector2i(32, 1))
	var svc := UtilityService.new(m, UtilityConfig.from_dict({"enforce": false}))
	assert_bool(svc.update(1)).is_false()
	assert_int(svc.solve_count).is_equal(0)
	# The shipped data turns enforce on (stage D), so the default config no longer takes the skip path.
	assert_bool(UtilityConfig.load_default().enforce).is_true()
	var off := UtilityService.new(m, UtilityConfig.from_dict({"compute": false}))
	off.update(1)
	assert_int(off.solve_count).is_equal(0)
