extends GdUnitTestSuite
## Utility line geometry on TowerModel (ADR-0001 P1): validity, cost, undo, refund, save round trip, versions.
## Story type: Logic (BLOCKING). Uses the shipping catalog and utilities.json.

const R := TowerModel.Result
const P := "power"
const W := "water"
const B := LineNetwork.BRANCH
const RS := LineNetwork.RISER

var _lx: int = 0


func _model() -> TowerModel:
	var cat: FacilityCatalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var m := TowerModel.new(cat)
	m.funds = 1000000
	_lx = cat.start_lobby_x
	for f: int in range(1, 4):
		var row: Array[Vector2i] = []
		for x: int in range(_lx, _lx + 14):
			row.append(Vector2i(x, f))
		m.place_many("floor", row)
	return m


func _cells(utility_cells: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in utility_cells:
		out.append(c)
	return out


func test_config_defaults_from_json() -> void:
	var c: UtilityConfig = UtilityConfig.load_default()
	assert_int(c.branch_cost_per_cell).is_equal(20)
	assert_int(int(c.riser_cost_per_floor[P])).is_equal(140)
	assert_int(int(c.plant_cap[P])).is_equal(1000)
	assert_int(int(c.plant_cap[W])).is_equal(625)
	assert_int(int(c.cap_riser[P])).is_equal(1600)
	assert_int(int(c.cap_riser[W])).is_equal(1100)
	assert_int(c.grandfather_days).is_equal(6)
	assert_int(c.load_of("office", P)).is_equal(4)
	assert_int(c.load_of("car_park", W)).is_equal(0)


func test_branch_needs_slab_or_room() -> void:
	var m: TowerModel = _model()
	assert_int(m.check_line(P, B, Vector2i(_lx, 2))).is_equal(R.OK)
	assert_int(m.check_line(P, B, Vector2i(_lx + 20, 2))).is_equal(R.NO_FLOOR)
	assert_int(m.check_line(P, B, Vector2i(_lx, 9))).is_equal(R.NO_FLOOR)
	assert_int(m.check_line("gas", B, Vector2i(_lx, 2))).is_equal(R.UNKNOWN_ITEM)
	assert_int(m.check_line(P, "pipe", Vector2i(_lx, 2))).is_equal(R.UNKNOWN_ITEM)


func test_branch_under_a_room_is_valid() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("office", Vector2i(_lx, 1))).is_equal(R.OK)
	assert_int(m.check_line(W, B, Vector2i(_lx + 1, 1))).is_equal(R.OK)


func test_riser_only_in_utility_shaft_channel_column() -> void:
	var m: TowerModel = _model()
	assert_int(m.check_line(P, RS, Vector2i(_lx, 1))).is_equal(R.WRONG_FLOOR)
	assert_int(m.place("utility_shaft", Vector2i(_lx, 1))).is_equal(R.OK)
	assert_int(m.check_line(P, RS, Vector2i(_lx, 1))).is_equal(R.OK)
	assert_int(m.check_line(P, RS, Vector2i(_lx + 1, 1))).is_equal(R.WRONG_FLOOR)  # right column
	assert_int(m.check_line(P, RS, Vector2i(_lx, 2))).is_equal(R.WRONG_FLOOR)  # no shaft on floor 2
	m.place("office", Vector2i(_lx + 2, 2))
	assert_int(m.check_line(P, RS, Vector2i(_lx + 2, 2))).is_equal(R.WRONG_FLOOR)  # room, not a shaft


func test_cost_per_cell_and_duplicates() -> void:
	var m: TowerModel = _model()
	var before: int = m.funds
	var n: int = m.add_line_cells(P, B, _cells([Vector2i(_lx, 1), Vector2i(_lx + 1, 1), Vector2i(_lx, 1)]))
	assert_int(n).is_equal(2)
	assert_int(m.funds).is_equal(before - 40)
	m.place("utility_shaft", Vector2i(_lx, 1))
	before = m.funds
	assert_int(m.add_line_cells(P, RS, _cells([Vector2i(_lx, 1)]))).is_equal(1)
	assert_int(m.funds).is_equal(before - 140)
	before = m.funds
	assert_int(m.add_line_cells(W, RS, _cells([Vector2i(_lx, 1)]))).is_equal(1)
	assert_int(m.funds).is_equal(before - 110)
	assert_int(m.add_line_cells(W, RS, _cells([Vector2i(_lx, 1)]))).is_equal(0)  # already drawn


func test_unaffordable_cells_are_skipped() -> void:
	var m: TowerModel = _model()
	m.funds = 30
	assert_int(m.add_line_cells(P, B, _cells([Vector2i(_lx, 1), Vector2i(_lx + 1, 1)]))).is_equal(1)
	assert_int(m.funds).is_equal(10)
	assert_int(m.check_line(P, B, Vector2i(_lx + 2, 1))).is_equal(R.NO_FUNDS)


func test_undo_removes_cells_and_refunds_in_full_without_bumping_version() -> void:
	var m: TowerModel = _model()
	var funds0: int = m.funds
	var v0: int = m.version
	var l0: int = m.lines.lines_version
	m.add_line_cells(P, B, _cells([Vector2i(_lx, 1), Vector2i(_lx + 1, 1), Vector2i(_lx + 2, 1)]))
	assert_int(m.version).is_equal(v0)
	assert_int(m.lines.lines_version).is_greater(l0)
	assert_bool(m.undo()).is_true()
	assert_int(m.funds).is_equal(funds0)
	assert_int(m.lines.cell_count(P, B)).is_equal(0)
	assert_int(m.version).is_equal(v0)  # undoing a lines edit does not replan routes


func test_undo_is_one_step_per_edit_and_interleaves_with_placement() -> void:
	var m: TowerModel = _model()
	m.add_line_cells(P, B, _cells([Vector2i(_lx, 1)]))
	m.place("office", Vector2i(_lx + 2, 1))
	var v: int = m.version
	assert_bool(m.undo()).is_true()  # the office
	assert_int(m.version).is_equal(v + 1)
	assert_int(m.lines.cell_count(P, B)).is_equal(1)
	assert_bool(m.undo()).is_true()  # the line
	assert_int(m.lines.cell_count(P, B)).is_equal(0)


func test_remove_refunds_half_floored_and_clears_undo() -> void:
	var m: TowerModel = _model()
	m.add_line_cells(P, B, _cells([Vector2i(_lx, 1), Vector2i(_lx + 1, 1)]))
	m.place("utility_shaft", Vector2i(_lx + 4, 1))
	m.add_line_cells(W, RS, _cells([Vector2i(_lx + 4, 1)]))
	var funds: int = m.funds
	var v: int = m.version
	assert_int(m.remove_line_cells(P, B, _cells([Vector2i(_lx, 1), Vector2i(_lx, 1), Vector2i(_lx + 3, 1)]))).is_equal(1)
	assert_int(m.funds).is_equal(funds + 10)
	assert_int(m.remove_line_cells(W, RS, _cells([Vector2i(_lx + 4, 1)]))).is_equal(1)
	assert_int(m.funds).is_equal(funds + 10 + 55)
	assert_bool(m.can_undo()).is_false()
	assert_int(m.version).is_equal(v)


func test_lines_edit_does_not_bump_model_version() -> void:
	var m: TowerModel = _model()
	var v: int = m.version
	m.add_line_cells(P, B, _cells([Vector2i(_lx, 1)]))
	m.remove_line_cells(P, B, _cells([Vector2i(_lx, 1)]))
	assert_int(m.version).is_equal(v)
	assert_int(m.lines.lines_version).is_greater(0)


func test_save_round_trip() -> void:
	var m: TowerModel = _model()
	m.place("utility_shaft", Vector2i(_lx, 1))
	m.add_line_cells(P, RS, _cells([Vector2i(_lx, 1)]))
	m.add_line_cells(W, B, _cells([Vector2i(_lx + 3, 2), Vector2i(_lx + 2, 2)]))
	var json: String = JSON.stringify(m.to_dict())
	var d: Dictionary = JSON.parse_string(json) as Dictionary
	assert_bool(d.has("lines")).is_true()
	var m2 := TowerModel.new(m.catalog)
	assert_bool(m2.load_dict(d)).is_true()
	assert_str(JSON.stringify(m2.to_dict())).is_equal(json)
	assert_bool(m2.lines.has_cell(P, RS, Vector2i(_lx, 1))).is_true()
	assert_bool(m2.lines.has_cell(W, B, Vector2i(_lx + 2, 2))).is_true()
	assert_int(m2.lines.cell_count(P, B)).is_equal(0)


func test_malformed_lines_refuse_load_and_leave_model_unchanged() -> void:
	var m: TowerModel = _model()
	m.add_line_cells(P, B, _cells([Vector2i(_lx, 1)]))
	var d: Dictionary = m.to_dict()
	var before: String = JSON.stringify(d)
	d["lines"] = {"gas": {"branch": []}}
	assert_bool(m.load_dict(d)).is_false()
	d["lines"] = {"power": {"branch": [[1]]}}
	assert_bool(m.load_dict(d)).is_false()
	assert_str(JSON.stringify(m.to_dict())).is_equal(before)


func test_old_state_without_lines_loads_empty() -> void:
	var m: TowerModel = _model()
	m.add_line_cells(P, B, _cells([Vector2i(_lx, 1)]))
	var d: Dictionary = m.to_dict()
	d.erase("lines")
	assert_bool(m.load_dict(d)).is_true()
	assert_int(m.lines.cell_count(P, B)).is_equal(0)


func test_save_v3_is_refused() -> void:
	var s := SaveSystem.new()
	assert_int(s.current_version).is_equal(4)
	assert_int(s.min_version).is_equal(4)
