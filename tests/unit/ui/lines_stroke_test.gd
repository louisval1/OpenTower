extends GdUnitTestSuite
## LinesStroke: axis lock, snapped cells, validity reasons and cost tag. Story type: Logic (BLOCKING).

const P := "power"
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


func test_axis_is_none_under_lock_distance() -> void:
	assert_int(LinesStroke.axis_of(Vector2(10, 8))).is_equal(LinesStroke.Axis.NONE)


func test_dominant_axis_decides_and_ties_go_horizontal() -> void:
	assert_int(LinesStroke.axis_of(Vector2(3, -40))).is_equal(LinesStroke.Axis.VERTICAL)
	assert_int(LinesStroke.axis_of(Vector2(-50, 20))).is_equal(LinesStroke.Axis.HORIZONTAL)
	assert_int(LinesStroke.axis_of(Vector2(30, 30))).is_equal(LinesStroke.Axis.HORIZONTAL)


func test_stroke_redecides_when_crossing_back() -> void:
	var s := LinesStroke.new()
	s.begin(P, Vector2i(5, 2), Vector2(100, 100))
	s.update(Vector2i(5, 5), Vector2(100, 160))
	assert_int(s.axis).is_equal(LinesStroke.Axis.VERTICAL)
	assert_str(s.layer()).is_equal(RS)
	s.update(Vector2i(9, 2), Vector2(180, 104))
	assert_int(s.axis).is_equal(LinesStroke.Axis.HORIZONTAL)
	assert_str(s.layer()).is_equal(B)


func test_cells_are_snapped_and_inclusive_in_either_direction() -> void:
	var v: Array[Vector2i] = LinesStroke.cells_of(Vector2i(4, 1), Vector2i(7, 3), LinesStroke.Axis.VERTICAL)
	assert_array(v).is_equal([Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 3)])
	var h: Array[Vector2i] = LinesStroke.cells_of(Vector2i(4, 1), Vector2i(2, 3), LinesStroke.Axis.HORIZONTAL)
	assert_array(h).is_equal([Vector2i(4, 1), Vector2i(3, 1), Vector2i(2, 1)])
	var n: Array[Vector2i] = LinesStroke.cells_of(Vector2i(4, 1), Vector2i(9, 9), LinesStroke.Axis.NONE)
	assert_array(n).is_equal([Vector2i(4, 1)])


func test_cost_text_and_money() -> void:
	assert_str(LinesStroke.cost_text("power", RS, 4, 800)).is_equal("Power riser, 4 floors, $800")
	assert_str(LinesStroke.cost_text("water", B, 1, 30)).is_equal("Water branch, 1 cell, $30")
	assert_str(LinesStroke.money(1250000)).is_equal("$1,250,000")


func test_patterns_differ_and_colours_differ() -> void:
	assert_bool(LinesStroke.is_dashed("water")).is_true()
	assert_bool(LinesStroke.is_dashed("power")).is_false()
	assert_int(LinesStroke.segments(true).size()).is_equal(2)
	assert_int(LinesStroke.segments(false).size()).is_equal(1)
	assert_bool(LinesStroke.color_of("power") == LinesStroke.color_of("water")).is_false()


func test_evaluate_branch_on_floor_uses_real_cost() -> void:
	var m := _model()
	var cells: Array[Vector2i] = LinesStroke.cells_of(Vector2i(_lx, 2), Vector2i(_lx + 5, 2), LinesStroke.Axis.HORIZONTAL)
	var ev: Dictionary = LinesStroke.evaluate(m, P, B, cells)
	assert_bool(ev["valid"]).is_true()
	assert_int(int(ev["cost"])).is_equal(6 * m.lines.cost_of(P, B))
	assert_str(ev["reason"]).is_equal("")
	assert_str(ev["text"]).is_equal("Power branch, 6 cells, $%d" % (6 * m.lines.cost_of(P, B)))


func test_evaluate_no_floor_reason() -> void:
	var m := _model()
	var cells: Array[Vector2i] = [Vector2i(_lx, 9)]
	var ev: Dictionary = LinesStroke.evaluate(m, P, B, cells)
	assert_bool(ev["valid"]).is_false()
	assert_str(ev["reason"]).is_equal("No floor here")
	assert_bool((ev["bad"] as Dictionary).has(Vector2i(_lx, 9))).is_true()


func test_evaluate_riser_outside_shaft_is_wrong_place() -> void:
	var m := _model()
	var cells: Array[Vector2i] = [Vector2i(_lx, 1), Vector2i(_lx, 2)]
	var ev: Dictionary = LinesStroke.evaluate(m, P, RS, cells)
	assert_bool(ev["valid"]).is_false()
	assert_str(ev["reason"]).is_equal("Risers only go in a utility shaft column")


func test_evaluate_funds_are_cumulative_and_report_shortfall() -> void:
	var m := _model()
	var price: int = m.lines.cost_of(P, B)
	m.funds = price * 2 + 5
	var cells: Array[Vector2i] = LinesStroke.cells_of(Vector2i(_lx, 2), Vector2i(_lx + 3, 2), LinesStroke.Axis.HORIZONTAL)
	var ev: Dictionary = LinesStroke.evaluate(m, P, B, cells)
	assert_int((ev["ok"] as Array).size()).is_equal(2)
	assert_str(ev["reason"]).is_equal("Not enough funds: need %s more" % LinesStroke.money(price * 4 - m.funds))
	m.funds = 0
	var none: Dictionary = LinesStroke.evaluate(m, P, B, cells)
	assert_bool(none["valid"]).is_false()


func test_existing_cells_are_skipped_free() -> void:
	var m := _model()
	var one: Array[Vector2i] = [Vector2i(_lx, 2)]
	m.add_line_cells(P, B, one)
	var cells: Array[Vector2i] = LinesStroke.cells_of(Vector2i(_lx, 2), Vector2i(_lx + 2, 2), LinesStroke.Axis.HORIZONTAL)
	var ev: Dictionary = LinesStroke.evaluate(m, P, B, cells)
	assert_int((ev["ok"] as Array).size()).is_equal(2)
	assert_str(ev["reason"]).is_equal("")


func test_offset_pos_floats_the_stroke_point_above_the_finger() -> void:
	assert_vector(LinesStroke.offset_pos(Vector2(300, 400), 64.0)).is_equal(Vector2(300, 336))


func test_pending_info_valid_carries_cost_and_count_without_reason() -> void:
	var m := _model()
	var cells: Array[Vector2i] = LinesStroke.cells_of(Vector2i(_lx, 2), Vector2i(_lx + 3, 2), LinesStroke.Axis.HORIZONTAL)
	var info: Dictionary = LinesStroke.pending_info_of(LinesStroke.evaluate(m, P, B, cells))
	assert_bool(info["valid"]).is_true()
	assert_int(info["count"]).is_equal(4)
	assert_int(info["cost"]).is_equal(4 * m.lines.cost_of(P, B))
	assert_str(info["reason"]).is_equal("")


func test_pending_info_invalid_gives_reason_text() -> void:
	var m := _model()
	var cells: Array[Vector2i] = LinesStroke.cells_of(Vector2i(_lx, 9), Vector2i(_lx + 2, 9), LinesStroke.Axis.HORIZONTAL)
	var info: Dictionary = LinesStroke.pending_info_of(LinesStroke.evaluate(m, P, B, cells))
	assert_bool(info["valid"]).is_false()
	assert_int(info["count"]).is_equal(0)
	assert_str(info["reason"]).is_equal("No floor here")
