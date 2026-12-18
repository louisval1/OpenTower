extends GdUnitTestSuite
## Moving a placed facility (TowerModel.check_move / move_placement / move_block_reason).
## Rules: a move is free, keeps uid/variant, is one undo step, lifts and structures never move, the Sky
## Garden slides along its own floor only. Story type: Logic (BLOCKING).

const R := TowerModel.Result
const X0: int = TowerFixtures.LOBBY_X


func _tower() -> TowerModel:
	var m: TowerModel = TowerFixtures.make_tower(3)
	m.tier = 5
	return m


func _uid(m: TowerModel, def_id: String, cell: Vector2i) -> int:
	assert_int(m.place(def_id, cell)).is_equal(R.OK)
	return m.placement_at(cell).uid


func test_move_changes_cell_for_free_and_keeps_uid() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	var funds: int = m.funds
	var v: int = m.version
	assert_int(m.move_placement(uid, Vector2i(X0 + 6, 2))).is_equal(R.OK)
	assert_int(m.funds).is_equal(funds)
	assert_int(m.version).is_equal(v + 1)
	assert_object(m.placement(uid)).is_not_null()
	assert_object(m.placement(uid).cell).is_equal(Vector2i(X0 + 6, 2))
	assert_object(m.placement_at(Vector2i(X0, 1))).is_null()
	assert_int(m.placement_at(Vector2i(X0 + 6 + 3, 2)).uid).is_equal(uid)


func test_move_works_with_zero_funds() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	m.funds = 0
	assert_int(m.check_move(uid, Vector2i(X0 + 5, 1))).is_equal(R.OK)


func test_move_onto_own_footprint_is_allowed() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	assert_int(m.check_move(uid, Vector2i(X0 + 2, 1))).is_equal(R.OK)
	assert_int(m.move_placement(uid, Vector2i(X0 + 2, 1))).is_equal(R.OK)
	assert_object(m.placement(uid).cell).is_equal(Vector2i(X0 + 2, 1))
	assert_object(m.placement_at(Vector2i(X0, 1))).is_null()


func test_move_to_same_cell_is_a_no_op() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	var v: int = m.version
	assert_int(m.move_placement(uid, Vector2i(X0, 1))).is_equal(R.OK)
	assert_int(m.version).is_equal(v)


func test_move_onto_other_facility_is_occupied_and_changes_nothing() -> void:
	var m := _tower()
	var a := _uid(m, "office", Vector2i(X0, 1))
	_uid(m, "office", Vector2i(X0 + 4, 1))
	var v: int = m.version
	assert_int(m.move_placement(a, Vector2i(X0 + 2, 1))).is_equal(R.OCCUPIED)
	assert_object(m.placement(a).cell).is_equal(Vector2i(X0, 1))
	assert_int(m.version).is_equal(v)


func test_move_without_floor_is_no_floor() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	assert_int(m.check_move(uid, Vector2i(X0, 4))).is_equal(R.NO_FLOOR)
	assert_int(m.check_move(uid, Vector2i(X0 + TowerFixtures.LOBBY_WIDTH - 1, 1))).is_equal(R.NO_FLOOR)


func test_move_off_lot_and_wrong_floor() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	assert_int(m.check_move(uid, Vector2i(-1, 1))).is_equal(R.OUT_OF_LOT)
	assert_int(m.check_move(uid, Vector2i(X0, 0))).is_equal(R.WRONG_FLOOR)  # office is "above" only


func test_two_floor_facility_moves_up_and_checks_both_floors() -> void:
	var m := _tower()
	var uid := _uid(m, "stairs", Vector2i(X0, 1))
	assert_int(m.check_move(uid, Vector2i(X0, 2))).is_equal(R.OK)  # floors 2-3 are built
	assert_int(m.check_move(uid, Vector2i(X0, 3))).is_equal(R.NO_FLOOR)  # floor 4 is not
	assert_int(m.move_placement(uid, Vector2i(X0, 2))).is_equal(R.OK)
	assert_int(m.placement_at(Vector2i(X0, 3)).uid).is_equal(uid)
	assert_object(m.placement_at(Vector2i(X0, 1))).is_null()


func test_locked_tier_does_not_block_moving_an_owned_facility() -> void:
	var m := _tower()
	var uid := _uid(m, "vault", Vector2i(X0, 1))
	m.tier = 1
	assert_int(m.check_move(uid, Vector2i(X0 + 3, 1))).is_equal(R.OK)


func test_unknown_uid_is_nothing_there() -> void:
	var m := _tower()
	assert_int(m.move_block_reason(999)).is_equal(R.NOTHING_THERE)
	assert_int(m.check_move(999, Vector2i(X0, 1))).is_equal(R.NOTHING_THERE)
	assert_int(m.move_placement(999, Vector2i(X0, 1))).is_equal(R.NOTHING_THERE)


func test_undo_restores_cell_and_owner_and_funds() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	var funds: int = m.funds
	assert_int(m.move_placement(uid, Vector2i(X0 + 6, 2))).is_equal(R.OK)
	assert_bool(m.undo()).is_true()
	assert_object(m.placement(uid).cell).is_equal(Vector2i(X0, 1))
	assert_int(m.placement_at(Vector2i(X0, 1)).uid).is_equal(uid)
	assert_object(m.placement_at(Vector2i(X0 + 6, 2))).is_null()
	assert_int(m.funds).is_equal(funds)
	# The placement itself is still undoable afterwards.
	assert_bool(m.undo()).is_true()
	assert_object(m.placement(uid)).is_null()


func test_move_keeps_variant() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	var variant: int = m.placement(uid).variant
	m.move_placement(uid, Vector2i(X0 + 6, 2))
	assert_int(m.placement(uid).variant).is_equal(variant)


func test_bulldoze_after_move_removes_at_new_cell() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	m.move_placement(uid, Vector2i(X0 + 6, 2))
	assert_int(m.bulldoze(Vector2i(X0 + 6, 2))).is_equal(R.OK)
	assert_object(m.placement(uid)).is_null()


func test_check_place_ignore_uid_defaults_to_not_ignoring() -> void:
	var m := _tower()
	var uid := _uid(m, "office", Vector2i(X0, 1))
	assert_int(m.check_place("office", Vector2i(X0 + 1, 1))).is_equal(R.OCCUPIED)
	assert_int(m.check_place("office", Vector2i(X0 + 1, 1), uid)).is_equal(R.OK)


func test_not_movable_result_has_text() -> void:
	assert_str(TowerModel.result_text(R.NOT_MOVABLE)).is_not_empty()


# --- shipped data ---------------------------------------------------------------------

func _shipped() -> FacilityCatalog:
	return FacilityCatalog.load_from_file("res://assets/data/facilities.json")


func test_shipped_lifts_and_shafts_are_not_movable() -> void:
	var cat := _shipped()
	for id: String in ["lift", "express_lift", "service_lift"]:
		assert_bool(cat.get_def(id).is_movable()).is_false()


func test_shipped_structures_are_not_movable() -> void:
	var cat := _shipped()
	for id: String in ["lobby", "floor", "sky_lobby"]:
		assert_bool(cat.get_def(id).is_movable()).is_false()


func test_shipped_stairs_escalators_and_rooms_are_movable() -> void:
	var cat := _shipped()
	for id: String in ["stairs", "escalator", "office", "sky_garden", "transit_hub"]:
		assert_bool(cat.get_def(id).is_movable()).is_true()


func test_movable_field_defaults_true_and_can_be_switched_off() -> void:
	assert_bool(FacilityDef.from_dict({"id": "a"}).is_movable()).is_true()
	assert_bool(FacilityDef.from_dict({"id": "a", "movable": false}).is_movable()).is_false()


func test_lift_placement_reports_not_movable() -> void:
	var m := TowerModel.new(_shipped())
	m.place_many("floor", TowerFixtures.row(m.catalog.start_lobby_x, 1, 10))
	m.place_many("floor", TowerFixtures.row(m.catalog.start_lobby_x, 2, 10))
	assert_int(m.place_shaft("lift", Vector2i(m.catalog.start_lobby_x, 0), 3)).is_equal(R.OK)
	var uid: int = m.placement_at(Vector2i(m.catalog.start_lobby_x, 1)).uid
	assert_int(m.move_block_reason(uid)).is_equal(R.NOT_MOVABLE)
	assert_int(m.check_move(uid, Vector2i(m.catalog.start_lobby_x + 4, 0))).is_equal(R.NOT_MOVABLE)
	assert_int(m.move_placement(uid, Vector2i(m.catalog.start_lobby_x + 4, 0))).is_equal(R.NOT_MOVABLE)


func test_sky_garden_slides_on_its_own_floor_only() -> void:
	var m := TowerModel.new(_shipped())
	m.tier = 5
	m.funds = 100000000
	var x: int = m.catalog.start_lobby_x
	for f: int in range(1, 56):
		m.place_many("floor", TowerFixtures.row(x, f, 60))
	var cell := Vector2i(x, 50)
	assert_int(m.place("sky_garden", cell)).is_equal(R.OK)
	var uid: int = m.placement_at(cell).uid
	assert_int(m.check_move(uid, Vector2i(x + 10, 50))).is_equal(R.OK)
	assert_int(m.check_move(uid, Vector2i(x + 10, 51))).is_equal(R.WRONG_FLOOR)
	assert_int(m.check_move(uid, Vector2i(x + 10, 49))).is_equal(R.WRONG_FLOOR)
	assert_int(m.move_placement(uid, Vector2i(x + 10, 50))).is_equal(R.OK)
	assert_object(m.placement(uid).cell).is_equal(Vector2i(x + 10, 50))
	assert_object(m.garden_base_at(50)).is_not_null()


func test_transit_hub_moves_sideways_and_not_off_its_floor() -> void:
	var m := TowerModel.new(_shipped())
	m.tier = 5
	var x: int = m.catalog.start_lobby_x
	m.place_many("floor", TowerFixtures.row(x, -1, 50))
	m.place_many("floor", TowerFixtures.row(x, -2, 50))
	m.place_many("floor", TowerFixtures.row(x, -3, 50))
	assert_int(m.place("transit_hub", Vector2i(x, -1))).is_equal(R.OK)
	var uid: int = m.placement_at(Vector2i(x, -1)).uid
	assert_int(m.check_move(uid, Vector2i(x + 5, -1))).is_equal(R.OK)  # not TOO_MANY against itself
	assert_int(m.check_move(uid, Vector2i(x + 5, -2))).is_equal(R.WRONG_FLOOR)
