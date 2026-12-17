extends GdUnitTestSuite
## Underground (`below`) placement rules, footprint anchoring, support, cost slope and the capsule hook
## (spec m7-endgame 3.1, A1). Story type: Logic (BLOCKING).

const R := TowerModel.Result
const X: int = SimFixtures.LOBBY_X


## Model whose slab is buildable on any floor and with a 3-floor `bunker` that is `below` only.
func _model(funds: int = 100000000) -> TowerModel:
	var d: Dictionary = SimFixtures.catalog_dict(funds)
	for f: Variant in d["facilities"] as Array:
		if (f as Dictionary)["id"] == "floor":
			(f as Dictionary)["floors"] = "any"
	(d["facilities"] as Array).append({"id": "bunker", "kind": "facility", "tab": "structure", "width": 4,
			"floors_tall": 3, "cost": 1000, "floors": "below"})
	(d["facilities"] as Array).append({"id": "vault1", "kind": "facility", "tab": "structure", "width": 4,
			"floors_tall": 1, "cost": 1000, "floors": "below"})
	return TowerModel.new(FacilityCatalog.from_dict(d))


func _dig(m: TowerModel, depth: int) -> void:
	for f: int in range(-1, -depth - 1, -1):
		assert_int(m.place_many("floor", TowerFixtures.row(X, f, 10))).is_equal(10)


func test_below_is_allowed_only_on_floors_minus_one_to_minus_ten() -> void:
	var m: TowerModel = _model()
	_dig(m, 10)
	assert_int(m.check_place("vault1", Vector2i(X, -1))).is_equal(R.OK)
	assert_int(m.check_place("vault1", Vector2i(X, -10))).is_equal(R.OK)
	assert_int(m.check_place("vault1", Vector2i(X, 0))).is_equal(R.WRONG_FLOOR)
	assert_int(m.check_place("vault1", Vector2i(X, 1))).is_equal(R.WRONG_FLOOR)
	assert_int(m.check_place("vault1", Vector2i(X, -11))).is_equal(R.OUT_OF_LOT)


func test_above_is_rejected_below_ground_and_any_is_buildable() -> void:
	var m: TowerModel = _model()
	_dig(m, 2)
	assert_int(m.check_place("office", Vector2i(X, -1))).is_equal(R.WRONG_FLOOR)
	assert_int(m.check_place("snack_bar", Vector2i(X, -1))).is_equal(R.OK)
	assert_int(m.check_place("stairs", Vector2i(X, -2))).is_equal(R.OK)
	assert_int(m.check_place("floor", Vector2i(X, -11))).is_equal(R.OUT_OF_LOT)


func test_footprint_is_anchored_at_the_top_floor_and_needs_floor_minus_ten() -> void:
	var m: TowerModel = _model()
	_dig(m, 10)
	assert_int(m.place("bunker", Vector2i(X, -2))).is_equal(R.OK)  # occupies -2, -3, -4
	var p: TowerModel.Placement = m.placement_at(Vector2i(X, -4))
	assert_object(p).is_not_null()
	assert_int(p.cell.y).is_equal(-4)
	assert_bool(p.covers(Vector2i(X, -2))).is_true()
	assert_object(m.placement_at(Vector2i(X, -1))).is_null()
	assert_int(m.check_place("bunker", Vector2i(X + 4, -8))).is_equal(R.OK)  # -8, -9, -10
	assert_int(m.check_place("bunker", Vector2i(X + 4, -9))).is_equal(R.OUT_OF_LOT)


func test_a_basement_slab_needs_the_slab_above_and_ground_needs_the_lobby() -> void:
	var m: TowerModel = _model()
	assert_int(m.check_place("floor", Vector2i(X, -1))).is_equal(R.OK)  # lobby at ground above
	assert_int(m.check_place("floor", Vector2i(X, -2))).is_equal(R.NO_SUPPORT)
	assert_int(m.check_place("floor", Vector2i(X + 30, -1))).is_equal(R.NO_SUPPORT)  # no lobby there
	assert_int(m.check_place("floor", Vector2i(X, 0))).is_equal(R.WRONG_FLOOR)


func test_a_slab_that_carries_cells_below_cannot_be_bulldozed() -> void:
	var m: TowerModel = _model()
	_dig(m, 2)
	assert_int(m.bulldoze(Vector2i(X, -1))).is_equal(R.SUPPORTS_BUILDING)
	assert_int(m.bulldoze(Vector2i(X, 0))).is_equal(R.SUPPORTS_BUILDING)  # ground slab carries -1
	assert_int(m.bulldoze(Vector2i(X, -2))).is_equal(R.OK)
	assert_int(m.bulldoze(Vector2i(X, -1))).is_equal(R.OK)
	m.place("snack_bar", Vector2i(X, 0))
	assert_int(m.bulldoze(Vector2i(X + 11, 0))).is_equal(R.OK)  # lobby cell under nothing
	assert_int(m.bulldoze(Vector2i(X, 0))).is_equal(R.OK)


func test_cost_mult_matches_the_formula_from_data() -> void:
	var c: EndgameConfig = EndgameConfig.load_default()
	assert_float(c.cost_mult(0)).is_equal_approx(1.0, 0.00001)
	assert_float(c.cost_mult(1)).is_equal_approx(1.004, 0.00001)
	assert_float(c.cost_mult(-10)).is_equal_approx(1.04, 0.00001)
	assert_float(c.cost_mult(100)).is_equal_approx(1.4, 0.00001)


func test_basement_prices_use_the_slope_and_undo_refunds_exactly() -> void:
	var m: TowerModel = _model()
	_dig(m, 10)
	var funds: int = m.funds
	assert_int(m.place("snack_bar", Vector2i(X, -10))).is_equal(R.OK)
	assert_int(funds - m.funds).is_equal(roundi(12000 * 1.04))
	assert_bool(m.undo()).is_true()
	assert_int(m.funds).is_equal(funds)
	var f1: int = m.funds
	m.place("snack_bar", Vector2i(X, -1))
	assert_int(f1 - m.funds).is_equal(roundi(12000 * 1.004))
	assert_int(m.catalog.get_def("floor").cost).is_equal(150)  # base data untouched


func test_ground_and_upper_prices_are_unchanged() -> void:
	var m: TowerModel = SimFixtures.make_tower(2)
	var funds: int = m.funds
	m.place("office", Vector2i(X, 2))
	assert_int(funds - m.funds).is_equal(18000)


func test_old_save_without_basements_loads_and_allows_digging() -> void:
	var m: TowerModel = _model()
	var d: Dictionary = m.to_dict()
	d.erase("min_build_floor")
	var m2: TowerModel = _model()
	assert_bool(m2.load_dict(d)).is_true()
	assert_int(m2.min_build_floor).is_equal(0)
	assert_int(m2.lowest_build_floor()).is_equal(-10)
	assert_int(m2.place("floor", Vector2i(X, -1))).is_equal(R.OK)


func test_below_facility_placement_survives_a_save_round_trip() -> void:
	var m: TowerModel = _model()
	_dig(m, 3)
	m.place("bunker", Vector2i(X, -1))
	var m2: TowerModel = _model()
	assert_bool(m2.load_dict(m.to_dict())).is_true()
	assert_int(m2.placement_at(Vector2i(X, -3)).cell.y).is_equal(-3)
	assert_int(m2.check_place("bunker", Vector2i(X, -1))).is_equal(R.OCCUPIED)


func test_capsule_hook_fires_once_per_new_basement_floor() -> void:
	var m: TowerModel = _model()
	var sim: Simulation = SimFixtures.make_sim(m)
	sim.event_config.events["time_capsule"]["p"] = 1.0
	m.place_many("floor", TowerFixtures.row(X, -1, 10))
	assert_array(sim.events.basements_built).contains_exactly([-1])
	assert_int(sim.events.capsules_found).is_equal(1)
	m.place_many("floor", TowerFixtures.row(X, -1, 5))  # same floor again: nothing new
	m.place("snack_bar", Vector2i(X, -1))
	assert_int(sim.events.capsules_found).is_equal(1)
	assert_array(sim.events.basements_built).contains_exactly([-1])
