class_name AutoBranchTest
extends GdUnitTestSuite
## Tier I auto-branch (design/utilities/01-systems.md s12, ADR-0001 s5). Story type: Logic (BLOCKING).

const P: String = "power"
const W: String = "water"
const B: String = LineNetwork.BRANCH
const SX: int = 50


## Plants floor -1, Utility Shaft x50 floors -1..3 with power and water risers floors -1..2 (floor 3 has none).
func _model(cfg_over: Dictionary = {"enforce": true}, tier: int = 1) -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	var d: Dictionary = {"enforce": false}
	d.merge(cfg_over, true)
	m.lines.config = UtilityConfig.from_dict(d)
	m.lines.config.loads = UtilityConfig.load_default().loads
	m.tier = tier
	m.funds = 100000000
	m.place_many("lobby", TowerFixtures.row(30, 0, 60))
	for f: int in range(1, 5):
		m.place_many("floor", TowerFixtures.row(30, f, 60))
	m.place_many("floor", TowerFixtures.row(30, -1, 60))
	assert(m.place("power_station", Vector2i(30, -1)) == TowerModel.Result.OK)
	assert(m.place("water_pumphouse", Vector2i(54, -1)) == TowerModel.Result.OK)
	assert(m.place_shaft("utility_shaft", Vector2i(SX, -1), 5) == TowerModel.Result.OK)
	var rs: Array[Vector2i] = []
	for f: int in range(-1, 3):
		rs.append(Vector2i(SX, f))
	m.add_line_cells(P, LineNetwork.RISER, rs)
	m.add_line_cells(W, LineNetwork.RISER, rs)
	var pb: Array[Vector2i] = []
	for x: int in range(40, SX + 1):
		pb.append(Vector2i(x, -1))
	m.add_line_cells(P, B, pb)
	var wb: Array[Vector2i] = []
	for x: int in range(SX, 60):
		wb.append(Vector2i(x, -1))
	m.add_line_cells(W, B, wb)
	m.clear_undo_history()
	return m


func test_office_gets_branches_and_is_served_with_cost() -> void:
	var m := _model()
	var f0: int = m.funds
	var cost: int = m.catalog.get_def("office").cost
	assert_int(m.place("office", Vector2i(SX + 4, 1))).is_equal(TowerModel.Result.OK)
	# Port rule (12 s2): route from the riser (x50) to the nearest port, the cell just outside the room's left end
	# (x53), so x50..x53 = 4 cells per utility; the room's own edge cell (x54) is not drawn.
	var cells_per_utility: int = (SX + 4 - 1) - SX + 1
	var utilities: int = 2
	assert_int(f0 - m.funds).is_equal(cost + utilities * cells_per_utility * m.lines.config.branch_cost_per_cell)
	assert_bool(m.lines.has_cell(P, B, Vector2i(SX + 3, 1))).is_true()
	assert_bool(m.lines.has_cell(P, B, Vector2i(SX + 4, 1))).is_false()
	assert_bool(m.lines.has_cell(W, B, Vector2i(SX, 1))).is_true()
	var svc := UtilityService.new(m, m.lines.config)
	svc.update(1)
	assert_bool(svc.is_served(m.placement_at(Vector2i(SX + 4, 1)).uid)).is_true()


func test_undo_is_one_step_with_full_refund() -> void:
	var m := _model()
	var f0: int = m.funds
	var cells0: int = m.lines.cell_count(P, B) + m.lines.cell_count(W, B)
	m.place("office", Vector2i(SX + 4, 1))
	assert_bool(m.undo()).is_true()
	assert_int(m.funds).is_equal(f0)
	assert_int(m.lines.cell_count(P, B) + m.lines.cell_count(W, B)).is_equal(cells0)
	assert_object(m.placement_at(Vector2i(SX + 4, 1))).is_null()
	assert_bool(m.can_undo()).is_false()


func test_signal_once_and_place_many_one_step() -> void:
	var m := _model()
	var seen: Array = []
	m.auto_connected.connect(func(r: int, c: int) -> void: seen.append([r, c]))
	var cells: Array[Vector2i] = [Vector2i(SX + 4, 1), Vector2i(SX + 4, 2)]
	assert_int(m.place_many("office", cells)).is_equal(2)
	assert_int(seen.size()).is_equal(1)
	assert_int(seen[0][0]).is_equal(2)
	assert_bool(m.undo()).is_true()
	assert_bool(m.can_undo()).is_false()


func test_no_tap_in_reach_or_above_riser_draws_nothing() -> void:
	var m := _model()
	var f0: int = m.funds
	var cost: int = m.catalog.get_def("office").cost
	assert_int(m.place("office", Vector2i(SX + 20, 1))).is_equal(TowerModel.Result.OK)  # 19 cells away
	assert_int(m.place("office", Vector2i(SX + 4, 3))).is_equal(TowerModel.Result.OK)  # floor 3 has no riser
	assert_int(f0 - m.funds).is_equal(2 * cost)
	assert_int(m.lines.cell_count(P, B)).is_equal(11)


func test_unaffordable_branch_skipped_room_still_placed() -> void:
	var m := _model()
	var cost: int = m.catalog.get_def("office").cost
	m.funds = cost + 100  # branch needs 300
	assert_int(m.place("office", Vector2i(SX + 4, 1))).is_equal(TowerModel.Result.OK)
	assert_int(m.funds).is_equal(100)
	assert_bool(m.lines.has_cell(P, B, Vector2i(SX + 4, 1))).is_false()


func test_tier_two_enforce_off_and_flag_off_draw_nothing() -> void:
	for m: TowerModel in [_model({"enforce": true}, 2), _model({"enforce": false}), _model({"enforce": true, "auto_branch": false})]:
		var f0: int = m.funds
		m.place("office", Vector2i(SX + 4, 1))
		assert_int(f0 - m.funds).is_equal(m.catalog.get_def("office").cost)
		assert_bool(m.lines.has_cell(P, B, Vector2i(SX + 4, 1))).is_false()
