extends GdUnitTestSuite
## TowerModel placement, cost/refund, undo, bulldoze. Story type: Logic (BLOCKING).

const R := TowerModel.Result
const LX := TowerFixtures.LOBBY_X
const LW := TowerFixtures.LOBBY_WIDTH


# --- start state -------------------------------------------------------------------------

func test_new_model_builds_free_start_lobby() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.funds).is_equal(TowerFixtures.START_FUNDS)
	assert_int(m.structure_cells().size()).is_equal(LW)
	assert_str(m.structure_at(Vector2i(LX, 0))).is_equal("lobby")
	assert_str(m.structure_at(Vector2i(LX + LW - 1, 0))).is_equal("lobby")
	assert_str(m.structure_at(Vector2i(LX - 1, 0))).is_equal("")
	assert_str(m.structure_at(Vector2i(LX + LW, 0))).is_equal("")
	assert_bool(m.can_undo()).is_false()
	assert_int(m.population()).is_equal(0)


func test_top_floor_zero_with_only_lobby() -> void:
	assert_int(TowerFixtures.make_model().top_floor()).is_equal(0)


func test_top_floor_tracks_highest_structure() -> void:
	var top: int = 3
	assert_int(TowerFixtures.make_tower(top).top_floor()).is_equal(top)


func test_result_text_nonempty_for_every_result() -> void:
	for r: int in R.values():
		assert_str(TowerModel.result_text(r as R)).is_not_empty()


# --- structure rules ---------------------------------------------------------------------

func test_floor_above_lobby_ok() -> void:
	assert_int(TowerFixtures.make_model().check_place("floor", Vector2i(LX, 1))).is_equal(R.OK)


func test_floor_without_support_below_is_no_support() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.check_place("floor", Vector2i(LX, 2))).is_equal(R.NO_SUPPORT)
	assert_int(m.check_place("floor", Vector2i(LX - 1, 1))).is_equal(R.NO_SUPPORT)


func test_floor_on_ground_is_wrong_floor() -> void:
	assert_int(TowerFixtures.make_model().check_place("floor", Vector2i(LX - 1, 0))).is_equal(R.WRONG_FLOOR)


func test_lobby_above_ground_is_wrong_floor() -> void:
	assert_int(TowerFixtures.make_model().check_place("lobby", Vector2i(LX, 1))).is_equal(R.WRONG_FLOOR)


func test_lobby_extends_ground_row_and_rejects_duplicate() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.check_place("lobby", Vector2i(LX - 1, 0))).is_equal(R.OK)
	assert_int(m.check_place("lobby", Vector2i(LX, 0))).is_equal(R.ALREADY_BUILT)


func test_floor_already_built() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	assert_int(m.check_place("floor", Vector2i(LX, 1))).is_equal(R.ALREADY_BUILT)


func test_unknown_item() -> void:
	assert_int(TowerFixtures.make_model().check_place("nope", Vector2i(LX, 1))).is_equal(R.UNKNOWN_ITEM)


# --- lot bounds --------------------------------------------------------------------------

func test_out_of_lot_columns_for_structure() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.check_place("lobby", Vector2i(-1, 0))).is_equal(R.OUT_OF_LOT)
	assert_int(m.check_place("lobby", Vector2i(TowerGrid.LOT_CELLS, 0))).is_equal(R.OUT_OF_LOT)
	assert_int(m.check_place("lobby", Vector2i(TowerGrid.LOT_CELLS - 1, 0))).is_equal(R.OK)


func test_out_of_lot_facility_right_edge_uses_width() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	var last_fit: int = TowerGrid.LOT_CELLS - TowerFixtures.OFFICE_W
	assert_int(m.check_place("office", Vector2i(last_fit + 1, 1))).is_equal(R.OUT_OF_LOT)
	# One column left of the edge is within the lot, so it fails later (no floor), not OUT_OF_LOT.
	assert_int(m.check_place("office", Vector2i(last_fit, 1))).is_equal(R.NO_FLOOR)


func test_out_of_lot_floor_limits() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.check_place("floor", Vector2i(LX, TowerGrid.MAX_FLOOR + 1))).is_equal(R.OUT_OF_LOT)
	assert_int(m.check_place("kiosk", Vector2i(LX, -11))).is_equal(R.OUT_OF_LOT)


func test_tall_facility_top_must_fit_below_max_floor() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.check_place("stairs", Vector2i(LX, TowerGrid.MAX_FLOOR))).is_equal(R.OUT_OF_LOT)


# --- facility rules ----------------------------------------------------------------------

func test_facility_above_requires_floor_level() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.check_place("office", Vector2i(LX, 0))).is_equal(R.WRONG_FLOOR)


func test_any_floor_facility_allowed_on_ground() -> void:
	assert_int(TowerFixtures.make_model().check_place("kiosk", Vector2i(LX, 0))).is_equal(R.OK)


func test_facility_without_floor_is_no_floor() -> void:
	assert_int(TowerFixtures.make_model().check_place("office", Vector2i(LX, 1))).is_equal(R.NO_FLOOR)


func test_facility_on_built_floor_ok() -> void:
	assert_int(TowerFixtures.make_tower(1).check_place("office", Vector2i(LX, 1))).is_equal(R.OK)


func test_overlap_is_occupied() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	assert_int(m.place("office", Vector2i(LX, 1))).is_equal(R.OK)
	assert_int(m.check_place("office", Vector2i(LX, 1))).is_equal(R.OCCUPIED)
	assert_int(m.check_place("office", Vector2i(LX + TowerFixtures.OFFICE_W - 1, 1))).is_equal(R.OCCUPIED)
	assert_int(m.check_place("office", Vector2i(LX - TowerFixtures.OFFICE_W + 1, 1))).is_equal(R.NO_FLOOR)


func test_adjacent_facilities_allowed() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	assert_int(m.place("office", Vector2i(LX, 1))).is_equal(R.OK)
	assert_int(m.place("office", Vector2i(LX + TowerFixtures.OFFICE_W, 1))).is_equal(R.OK)
	assert_int(m.placements().size()).is_equal(2)


func test_straddling_unbuilt_gap_is_no_floor() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	var gap: int = LX + 5
	m.place_many("floor", TowerFixtures.row(LX, 1, 5))
	m.place_many("floor", TowerFixtures.row(gap + 1, 1, 5))
	assert_str(m.structure_at(Vector2i(gap, 1))).is_equal("")
	var start: int = gap - 2
	assert_int(m.check_place("office", Vector2i(start, 1))).is_equal(R.NO_FLOOR)


func test_stairs_span_two_floors_when_both_built() -> void:
	var m: TowerModel = TowerFixtures.make_tower(2)
	assert_int(m.check_place("stairs", Vector2i(LX, 1))).is_equal(R.OK)
	assert_int(m.check_place("stairs", Vector2i(LX, 0))).is_equal(R.OK)


func test_stairs_need_floor_on_upper_floor() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	assert_int(m.check_place("stairs", Vector2i(LX, 1))).is_equal(R.NO_FLOOR)


func test_stairs_cover_both_floors_for_occupancy() -> void:
	var m: TowerModel = TowerFixtures.make_tower(2)
	assert_int(m.place("stairs", Vector2i(LX, 0))).is_equal(R.OK)
	var p: TowerModel.Placement = m.placement_at(Vector2i(LX, 1))
	assert_object(p).is_not_null()
	assert_bool(p.covers(Vector2i(LX, 0))).is_true()
	assert_bool(p.covers(Vector2i(LX, 2))).is_false()
	assert_int(m.check_place("office", Vector2i(LX, 1))).is_equal(R.OCCUPIED)


func test_locked_tier_blocks_until_tier_raised() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	assert_int(m.check_place("vault", Vector2i(LX, 1))).is_equal(R.LOCKED)
	m.tier = 2
	assert_int(m.check_place("vault", Vector2i(LX, 1))).is_equal(R.OK)


func test_no_funds_boundary_for_facility() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	m.funds = TowerFixtures.OFFICE_COST - 1
	assert_int(m.check_place("office", Vector2i(LX, 1))).is_equal(R.NO_FUNDS)
	m.funds = TowerFixtures.OFFICE_COST
	assert_int(m.check_place("office", Vector2i(LX, 1))).is_equal(R.OK)


func test_no_funds_for_structure() -> void:
	var m: TowerModel = TowerFixtures.make_model(TowerFixtures.FLOOR_COST - 1)
	assert_int(m.check_place("floor", Vector2i(LX, 1))).is_equal(R.NO_FUNDS)


func test_check_place_does_not_mutate() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	m.check_place("floor", Vector2i(LX, 1))
	assert_int(m.funds).is_equal(TowerFixtures.START_FUNDS)
	assert_str(m.structure_at(Vector2i(LX, 1))).is_equal("")
	assert_bool(m.can_undo()).is_false()


# --- cost, place_many, undo --------------------------------------------------------------

func test_place_floor_deducts_cost_and_records_structure() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.place("floor", Vector2i(LX, 1))).is_equal(R.OK)
	assert_int(m.funds).is_equal(TowerFixtures.START_FUNDS - TowerFixtures.FLOOR_COST)
	assert_str(m.structure_at(Vector2i(LX, 1))).is_equal("floor")


func test_place_facility_deducts_total_cost_not_per_cell() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	var before: int = m.funds
	m.place("office", Vector2i(LX, 1))
	assert_int(m.funds).is_equal(before - TowerFixtures.OFFICE_COST)


func test_failed_place_changes_nothing() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.place("office", Vector2i(LX, 1))).is_equal(R.NO_FLOOR)
	assert_int(m.funds).is_equal(TowerFixtures.START_FUNDS)
	assert_bool(m.can_undo()).is_false()


func test_place_many_returns_count_and_charges_each() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	var n: int = 5
	assert_int(m.place_many("floor", TowerFixtures.row(LX, 1, n))).is_equal(n)
	assert_int(m.funds).is_equal(TowerFixtures.START_FUNDS - n * TowerFixtures.FLOOR_COST)


func test_place_many_skips_failures_in_order() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	var cells: Array[Vector2i] = [Vector2i(LX, 1), Vector2i(LX - 1, 1), Vector2i(LX + 1, 1)]
	assert_int(m.place_many("floor", cells)).is_equal(2)
	assert_str(m.structure_at(Vector2i(LX - 1, 1))).is_equal("")


func test_place_many_later_cells_see_earlier_ones() -> void:
	# Stacking in one batch only works if each cell is checked after the previous is applied.
	var m: TowerModel = TowerFixtures.make_model()
	var cells: Array[Vector2i] = [Vector2i(LX, 1), Vector2i(LX, 2), Vector2i(LX, 3)]
	assert_int(m.place_many("floor", cells)).is_equal(3)


func test_place_many_with_no_success_records_no_undo() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.place_many("floor", TowerFixtures.row(LX - 5, 1, 2))).is_equal(0)
	assert_bool(m.can_undo()).is_false()


func test_place_many_is_one_undo_step() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	m.place_many("floor", TowerFixtures.row(LX, 1, 6))
	assert_bool(m.undo()).is_true()
	assert_int(m.funds).is_equal(TowerFixtures.START_FUNDS)
	assert_int(m.structure_cells().size()).is_equal(LW)
	assert_bool(m.can_undo()).is_false()


func test_undo_facility_refunds_full_cost_not_refund_ratio() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	var before: int = m.funds
	m.place("office", Vector2i(LX, 1))
	assert_bool(m.undo()).is_true()
	assert_int(m.funds).is_equal(before)
	assert_object(m.placement_at(Vector2i(LX, 1))).is_null()
	assert_int(m.check_place("office", Vector2i(LX, 1))).is_equal(R.OK)


func test_undo_reverses_only_last_entry() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	m.place("office", Vector2i(LX, 1))
	m.place("kiosk", Vector2i(LX + TowerFixtures.OFFICE_W, 1))
	m.undo()
	assert_int(m.placements().size()).is_equal(1)
	assert_str(m.placements()[0].def_id).is_equal("office")


func test_undo_with_empty_stack_returns_false() -> void:
	assert_bool(TowerFixtures.make_model().undo()).is_false()


func test_undo_mixed_batch_restores_funds_exactly() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	m.place_many("floor", TowerFixtures.row(LX, 1, 7))
	m.place("office", Vector2i(LX, 1))
	m.undo()
	m.undo()
	assert_int(m.funds).is_equal(TowerFixtures.START_FUNDS)


func test_signals_fire_on_place_and_undo() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	var counts: Dictionary = {"changed": 0, "funds": 0}
	m.changed.connect(func() -> void: counts["changed"] += 1)
	m.funds_changed.connect(func(_f: int) -> void: counts["funds"] += 1)
	m.place("floor", Vector2i(LX, 1))
	m.undo()
	assert_int(counts["changed"]).is_equal(2)
	assert_int(counts["funds"]).is_equal(2)


# --- bulldoze ----------------------------------------------------------------------------

func test_bulldoze_facility_removes_whole_and_refunds_floored_half() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	m.place("office", Vector2i(LX, 1))
	var before: int = m.funds
	var hit := Vector2i(LX + TowerFixtures.OFFICE_W - 1, 1)  # any covered cell
	assert_int(m.bulldoze(hit)).is_equal(R.OK)
	assert_int(m.funds).is_equal(before + TowerFixtures.OFFICE_COST / 2)
	assert_int(m.placements().size()).is_equal(0)
	assert_str(m.structure_at(Vector2i(LX, 1))).is_equal("floor")


func test_bulldoze_top_floor_cell_refunds_half_floor_cost() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	var before: int = m.funds
	assert_int(m.bulldoze(Vector2i(LX, 1))).is_equal(R.OK)
	assert_int(m.funds).is_equal(before + TowerFixtures.FLOOR_COST / 2)
	assert_str(m.structure_at(Vector2i(LX, 1))).is_equal("")


func test_bulldoze_floor_with_floor_above_is_supports_building() -> void:
	var m: TowerModel = TowerFixtures.make_tower(2)
	var before: int = m.funds
	assert_int(m.bulldoze(Vector2i(LX, 1))).is_equal(R.SUPPORTS_BUILDING)
	assert_int(m.funds).is_equal(before)
	assert_str(m.structure_at(Vector2i(LX, 1))).is_equal("floor")


func test_bulldoze_lobby_with_floor_above_is_supports_building() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	assert_int(m.bulldoze(Vector2i(LX, 0))).is_equal(R.SUPPORTS_BUILDING)


func test_bulldoze_bare_lobby_cell_refunds_lobby_half() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.bulldoze(Vector2i(LX, 0))).is_equal(R.OK)
	assert_int(m.funds).is_equal(TowerFixtures.START_FUNDS + TowerFixtures.LOBBY_COST / 2)


func test_bulldoze_empty_cell_is_nothing_there() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	assert_int(m.bulldoze(Vector2i(LX, 5))).is_equal(R.NOTHING_THERE)


func test_bulldoze_clears_undo_stack() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	m.place_many("floor", TowerFixtures.row(LX, 1, 3))
	assert_bool(m.can_undo()).is_true()
	m.bulldoze(Vector2i(LX, 1))
	assert_bool(m.can_undo()).is_false()
	assert_bool(m.undo()).is_false()


func test_failed_bulldoze_keeps_undo_stack() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	m.place("floor", Vector2i(LX, 1))
	m.bulldoze(Vector2i(LX, 9))
	assert_bool(m.can_undo()).is_true()


func test_bulldoze_many_counts_removed_and_clears_undo() -> void:
	var m: TowerModel = TowerFixtures.make_model()
	var n: int = 4
	m.place_many("floor", TowerFixtures.row(LX, 1, n))
	var cells: Array[Vector2i] = TowerFixtures.row(LX, 1, n)
	cells.append(Vector2i(LX, 9))  # nothing there: skipped
	assert_int(m.bulldoze_many(cells)).is_equal(n)
	assert_bool(m.can_undo()).is_false()
	assert_int(m.top_floor()).is_equal(0)


func test_top_floor_drops_after_bulldozing_top_row() -> void:
	var m: TowerModel = TowerFixtures.make_tower(2)
	m.bulldoze_many(TowerFixtures.row(LX, 2, LW))
	assert_int(m.top_floor()).is_equal(1)


# --- evidence tower feasibility ------------------------------------------------------------

func test_evidence_style_tower_layout_is_feasible() -> void:
	# Mirrors Main._build_evidence_tower with the real catalog: lobby, floors 1..10, a stairs chain.
	var cat: FacilityCatalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var m := TowerModel.new(cat)
	m.funds = cat.start_funds * 10
	var x_lo: int = cat.start_lobby_x
	var width: int = cat.start_lobby_width
	var top: int = 10
	for f: int in range(1, top + 1):
		assert_int(m.place_many("floor", TowerFixtures.row(x_lo, f, width))).is_equal(width)
	for f: int in range(0, top):
		var stairs_x: int = x_lo + 26 if f % 2 == 0 else x_lo + 32
		assert_int(m.place("stairs", Vector2i(stairs_x, f))).is_equal(R.OK)
	assert_int(m.top_floor()).is_equal(top)
	assert_int(m.check_place("floor", Vector2i(x_lo, top + 1))).is_equal(R.OK)


# --- placements cache ----------------------------------------------------------------------

func test_placements_cached_is_shared_until_model_changes_and_sorted() -> void:
	var m: TowerModel = TowerFixtures.make_tower(2)
	var cell := Vector2i(LX, 1)
	var a: Array[TowerModel.Placement] = m.placements_cached()
	assert_bool(m.placements_cached() == a).is_true()  # same cached array, no rebuild
	assert_int(m.place("office", cell)).is_equal(R.OK)
	var b: Array[TowerModel.Placement] = m.placements_cached()
	assert_int(b.size()).is_equal(a.size() + 1)  # invalidated by place
	for i in range(1, b.size()):
		assert_bool(b[i - 1].uid < b[i].uid).is_true()
	var copy: Array[TowerModel.Placement] = m.placements()
	copy.clear()  # callers of placements() own their copy
	assert_int(m.placements_cached().size()).is_equal(b.size())
	assert_int(m.bulldoze(cell)).is_equal(R.OK)
	assert_int(m.placements_cached().size()).is_equal(a.size())  # invalidated by removal
