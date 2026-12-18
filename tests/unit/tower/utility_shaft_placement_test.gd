extends GdUnitTestSuite
## Utility Shaft placement (ADR-0001 P1b): per-floor pricing, segment merging, bulldoze/refund, and never a lift.
## Story type: Logic (BLOCKING).

const R := TowerModel.Result
const ID := "utility_shaft"
const X: int = 40
const LOBBY_X: int = 30
const LOBBY_W: int = 60


## Real shipping catalog (the Utility Shaft price comes from assets/data/facilities.json), floors 1..6 built.
func _model() -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	for f: int in range(1, 7):
		m.place_many("floor", TowerFixtures.row(LOBBY_X, f, LOBBY_W))
	return m


func _def(m: TowerModel) -> FacilityDef:
	return m.catalog.get_def(ID)


func test_placing_across_floors_prices_per_floor_and_merges() -> void:
	var m := _model()
	var cost: int = _def(m).cost
	assert_int(cost).is_equal(900)
	var f0: int = m.funds
	assert_int(m.place_shaft(ID, Vector2i(X, 1), 4)).is_equal(R.OK)
	assert_int(f0 - m.funds).is_equal(4 * cost)
	var p: TowerModel.Placement = m.placement_at(Vector2i(X, 1))
	assert_int(p.floors_tall).is_equal(4)
	assert_int(m.placement_at(Vector2i(X, 4)).uid).is_equal(p.uid)


func test_stacked_segments_merge_both_directions() -> void:
	var m := _model()
	assert_int(m.place(ID, Vector2i(X, 1))).is_equal(R.OK)
	assert_int(m.place(ID, Vector2i(X, 3))).is_equal(R.OK)
	assert_object(m.placement_at(Vector2i(X, 1))).is_not_same(m.placement_at(Vector2i(X, 3)))
	assert_int(m.place(ID, Vector2i(X, 2))).is_equal(R.OK)  # bridges the two
	var p: TowerModel.Placement = m.placement_at(Vector2i(X, 1))
	assert_int(p.floors_tall).is_equal(3)
	assert_int(p.uid).is_equal(m.placement_at(Vector2i(X, 3)).uid)
	assert_int(m.place(ID, Vector2i(X, 4))).is_equal(R.OK)  # extend upward
	assert_int(m.placement_at(Vector2i(X, 1)).floors_tall).is_equal(4)
	assert_int(m.place(ID, Vector2i(X, 0))).is_equal(R.OK)  # extend downward
	assert_int(m.placement_at(Vector2i(X, 0)).floors_tall).is_equal(5)
	assert_int(m.placement_at(Vector2i(X, 0)).cell.y).is_equal(0)


func test_height_limit_uses_floors_max() -> void:
	var m := _model()
	m.funds = 100000000
	var mx: int = _def(m).floors_max
	assert_int(mx).is_equal(60)
	assert_int(m.check_place(ID, Vector2i(X, 1))).is_equal(R.OK)


func test_undo_restores_funds_and_split() -> void:
	var m := _model()
	var f0: int = m.funds
	assert_int(m.place_shaft(ID, Vector2i(X, 1), 3)).is_equal(R.OK)
	assert_bool(m.undo()).is_true()
	assert_int(m.funds).is_equal(f0)
	assert_object(m.placement_at(Vector2i(X, 1))).is_null()
	m.place_shaft(ID, Vector2i(X, 1), 2)
	var f1: int = m.funds
	m.place(ID, Vector2i(X, 3))
	m.undo()
	assert_int(m.funds).is_equal(f1)
	assert_int(m.placement_at(Vector2i(X, 1)).floors_tall).is_equal(2)


func test_bulldoze_refunds_one_floor_and_splits() -> void:
	var m := _model()
	m.place_shaft(ID, Vector2i(X, 1), 5)
	var f: int = m.funds
	var one: int = floori(900 * m.catalog.refund_ratio)
	assert_int(m.bulldoze(Vector2i(X, 3))).is_equal(R.OK)
	assert_int(m.funds - f).is_equal(one)
	var low: TowerModel.Placement = m.placement_at(Vector2i(X, 1))
	var high: TowerModel.Placement = m.placement_at(Vector2i(X, 4))
	assert_int(low.floors_tall).is_equal(2)
	assert_int(high.floors_tall).is_equal(2)
	assert_int(high.cell.y).is_equal(4)
	assert_int(low.uid).is_not_equal(high.uid)
	assert_object(m.placement_at(Vector2i(X, 3))).is_null()
	f = m.funds
	m.bulldoze(Vector2i(X, 1))  # trim bottom
	assert_int(m.placement_at(Vector2i(X, 2)).floors_tall).is_equal(1)
	m.bulldoze(Vector2i(X, 2))  # last segment of that run
	assert_object(m.placement_at(Vector2i(X, 2))).is_null()
	assert_int(m.funds - f).is_equal(2 * one)


func test_refund_for_whole_placement_has_no_car_cost() -> void:
	var m := _model()
	m.place_shaft(ID, Vector2i(X, 1), 3)
	var p: TowerModel.Placement = m.placement_at(Vector2i(X, 1))
	assert_int(m.refund_for_placement(p)).is_equal(floori(3 * 900 * m.catalog.refund_ratio))


func test_fire_cannot_destroy_it() -> void:
	var m := _model()
	m.place(ID, Vector2i(X, 1))
	assert_bool(m.destroy_placement(m.placement_at(Vector2i(X, 1)).uid)).is_false()


func test_never_a_lift() -> void:
	var m := _model()
	m.place_shaft(ID, Vector2i(X, 0), 6)
	var p: TowerModel.Placement = m.placement_at(Vector2i(X, 2))
	assert_object(m.shaft(p.uid)).is_null()
	assert_object(m.shaft_at(Vector2i(X, 2))).is_null()
	assert_int(m.shaft_upkeep(p)).is_equal(0)
	assert_bool(_def(m).is_shaft()).is_false()
	assert_bool(_def(m).is_vertical_run()).is_true()
	var sys := LiftSystem.new(m, SimConfig.from_dict(SimFixtures.config_dict()))
	sys.sync()
	assert_int(sys.shaft_uids().size()).is_equal(0)
	assert_object(sys.shaft_at(Vector2i(X, 2))).is_null()
	assert_str(sys.unusable_reason(p)).is_equal("not_a_shaft")


func test_lift_set_unchanged_by_utility_shaft() -> void:
	var m := _model()
	var lift: int = LiftFixtures.place(m, 70, 6)
	var sys := LiftSystem.new(m, SimConfig.from_dict(SimFixtures.config_dict()))
	sys.sync()
	var before: Array[int] = sys.shaft_uids()
	m.place_shaft(ID, Vector2i(X, 0), 6)
	sys.sync()
	assert_array(sys.shaft_uids()).is_equal(before)
	assert_array(before).contains([lift])
	assert_int(before.size()).is_equal(1)
