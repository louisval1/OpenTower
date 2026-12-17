extends GdUnitTestSuite
## Shaft placement rules and per-shaft config setters in TowerModel. Story type: Logic (BLOCKING).

const R := TowerModel.Result


func _uid(m: TowerModel, x: int = 12) -> int:
	return m.placement_at(Vector2i(x, 0)).uid


func _seg(m: TowerModel, x: int, floor_index: int) -> int:
	return m.place("lift", Vector2i(x, floor_index))


func test_one_segment_is_fixed_4x1_and_lone_segment_is_unusable() -> void:
	var m: TowerModel = SimFixtures.make_tower(5)
	assert_int(_seg(m, 12, 2)).is_equal(R.OK)
	var p: TowerModel.Placement = m.placement_at(Vector2i(15, 2))
	assert_int(p.width).is_equal(4)
	assert_int(p.floors_tall).is_equal(1)
	assert_object(m.placement_at(Vector2i(16, 2))).is_null()
	var sys := LiftSystem.new(m, SimConfig.from_dict(SimFixtures.config_dict()))
	assert_object(sys.shaft(p.uid)).is_null()
	assert_int(_seg(m, 12, 3)).is_equal(R.OK)
	sys.sync()
	assert_object(sys.shaft_at(Vector2i(13, 2))).is_not_null()
	assert_object(sys.shaft_at(Vector2i(13, 3))).is_same(sys.shaft_at(Vector2i(13, 2)))


func test_adjacent_segments_merge_in_either_order_and_other_columns_do_not() -> void:
	var m: TowerModel = SimFixtures.make_tower(6)
	_seg(m, 12, 2)
	_seg(m, 12, 4)
	assert_int(m.placements().size()).is_equal(2)
	assert_int(_seg(m, 12, 3)).is_equal(R.OK)
	assert_int(m.placements().size()).is_equal(1)
	var p: TowerModel.Placement = m.shaft_at(Vector2i(12, 3))
	assert_int(p.cell.y).is_equal(2)
	assert_int(p.floors_tall).is_equal(3)
	assert_array(p.config["stops"] as Array).is_equal([2, 3, 4])
	assert_int(int(p.config["cars"])).is_equal(2)  # two lone shafts merged: both cars kept
	_seg(m, 16, 2)  # next column over: separate shaft
	_seg(m, 13, 3)  # shifted by one cell: also separate (and overlaps, so rejected)
	assert_int(m.placements().size()).is_equal(2)


func test_two_and_thirty_floors_accepted_thirty_one_rejected() -> void:
	var m: TowerModel = SimFixtures.make_tower(31)
	assert_int(m.place_shaft("lift", Vector2i(12, 0), 30)).is_equal(R.OK)
	assert_int(m.check_place("lift", Vector2i(12, 30))).is_equal(R.TOO_TALL)
	assert_int(m.check_place("lift", Vector2i(16, 30))).is_equal(R.OK)
	# merging two shafts past 30 floors is refused too
	assert_int(m.place_shaft("lift", Vector2i(20, 0), 15)).is_equal(R.OK)
	assert_int(m.place_shaft("lift", Vector2i(20, 16), 15)).is_equal(R.OK)
	assert_int(m.check_place("lift", Vector2i(20, 15))).is_equal(R.TOO_TALL)
	assert_int(m.placement_at(Vector2i(21, 29)).floors_tall).is_equal(15)


func test_every_segment_floor_needs_support() -> void:
	var m: TowerModel = SimFixtures.make_tower(5)
	assert_int(m.place_shaft("lift", Vector2i(12, 0), 6)).is_equal(R.OK)
	assert_int(m.place_shaft("lift", Vector2i(20, 0), 7)).is_equal(R.NO_FLOOR)
	assert_object(m.placement_at(Vector2i(20, 0))).is_null()  # all or nothing
	var m2: TowerModel = SimFixtures.make_model()
	m2.place_many("floor", [Vector2i(12, 1), Vector2i(13, 1), Vector2i(14, 1), Vector2i(15, 1)])
	assert_int(m2.check_place("lift", Vector2i(12, 2))).is_equal(R.NO_FLOOR)
	assert_int(m2.check_place("lift", Vector2i(12, 1))).is_equal(R.OK)


func test_occupied_cell_rejected() -> void:
	var m: TowerModel = SimFixtures.make_tower(5)
	assert_int(m.place("kiosk", Vector2i(13, 3))).is_equal(R.OK)
	assert_int(m.place_shaft("lift", Vector2i(12, 0), 5)).is_equal(R.OCCUPIED)
	assert_int(m.place_shaft("lift", Vector2i(12, 0), 3)).is_equal(R.OK)


func test_cost_is_per_segment_plus_one_car_per_new_shaft_and_undo_restores() -> void:
	var m: TowerModel = SimFixtures.make_tower(9)
	var before: int = m.funds
	assert_int(m.place_shaft("lift", Vector2i(12, 0), 10)).is_equal(R.OK)
	assert_int(before - m.funds).is_equal(10 * 2500 + 8000)
	assert_bool(m.undo()).is_true()
	assert_int(m.funds).is_equal(before)
	assert_int(m.placements().size()).is_equal(0)
	var broke: TowerModel = SimFixtures.make_model(10000)
	broke.place_many("floor", TowerFixtures.row(10, 1, 30))
	assert_int(broke.place_shaft("lift", Vector2i(12, 0), 2)).is_equal(R.NO_FUNDS)


func test_undo_of_merge_restores_both_shafts_and_cars() -> void:
	var m: TowerModel = SimFixtures.make_tower(6)
	_seg(m, 12, 1)
	_seg(m, 12, 2)
	_seg(m, 12, 4)
	_seg(m, 12, 5)
	var upper: int = m.shaft_at(Vector2i(12, 4)).uid
	m.set_shaft_cars(upper, 3)
	var funds: int = m.funds
	assert_int(_seg(m, 12, 3)).is_equal(R.OK)
	var merged: TowerModel.Placement = m.shaft_at(Vector2i(12, 3))
	assert_int(merged.floors_tall).is_equal(5)
	assert_int(int(merged.config["cars"])).is_equal(4)
	assert_int(funds - m.funds).is_equal(2500)  # a joining segment costs no car
	assert_bool(m.undo()).is_true()
	assert_int(m.funds).is_equal(funds)
	assert_int(m.shaft_at(Vector2i(12, 2)).floors_tall).is_equal(2)
	assert_int(m.shaft_at(Vector2i(12, 4)).floors_tall).is_equal(2)
	assert_int(m.shaft_at(Vector2i(12, 4)).uid).is_equal(upper)
	assert_int(int(m.shaft_at(Vector2i(12, 4)).config["cars"])).is_equal(3)
	assert_object(m.shaft_at(Vector2i(12, 3))).is_null()


func test_bulldoze_middle_segment_splits_and_top_or_bottom_shrinks() -> void:
	var m: TowerModel = SimFixtures.make_tower(8)
	m.place_shaft("lift", Vector2i(12, 0), 7)
	var uid: int = m.shaft_at(Vector2i(12, 0)).uid
	m.set_shaft_cars(uid, 4)
	var stops: Array[int] = [0, 1, 3, 4, 6]
	m.set_shaft_stops(uid, stops)
	var funds: int = m.funds
	assert_int(m.bulldoze(Vector2i(13, 3))).is_equal(R.OK)
	assert_int(m.funds - funds).is_equal(floori(2500 * 0.5))
	var low: TowerModel.Placement = m.shaft_at(Vector2i(12, 0))
	var up: TowerModel.Placement = m.shaft_at(Vector2i(12, 4))
	assert_int(low.uid).is_equal(uid)
	assert_int(up.uid).is_not_equal(uid)
	assert_int(low.floors_tall).is_equal(3)
	assert_int(up.floors_tall).is_equal(3)
	assert_array(low.config["stops"] as Array).is_equal([0, 1, 2])  # ends always stop
	assert_array(up.config["stops"] as Array).is_equal([4, 6])
	assert_int(int(low.config["cars"]) + int(up.config["cars"])).is_equal(4)
	assert_object(m.shaft_at(Vector2i(12, 3))).is_null()
	assert_int(m.bulldoze(Vector2i(12, 6))).is_equal(R.OK)
	assert_int(m.shaft_at(Vector2i(12, 4)).floors_tall).is_equal(2)
	assert_int(m.bulldoze(Vector2i(12, 4))).is_equal(R.OK)
	assert_int(m.shaft_at(Vector2i(12, 5)).cell.y).is_equal(5)


func test_lone_segment_bulldoze_refunds_car_too() -> void:
	var m: TowerModel = SimFixtures.make_tower(3)
	_seg(m, 12, 2)
	var funds: int = m.funds
	assert_int(m.bulldoze(Vector2i(12, 2))).is_equal(R.OK)
	assert_int(m.funds - funds).is_equal(floori((2500 + 8000) * 0.5))


func test_anchor_and_defaults() -> void:
	var w: Dictionary = LiftFixtures.world(6)
	var sh: LiftShaft = w["shaft"] as LiftShaft
	assert_float(sh.anchor_x).is_equal(14.0)
	assert_int(sh.cars.size()).is_equal(1)
	assert_int(sh.stops.size()).is_equal(6)
	assert_int(sh.depart_wait_s).is_equal(10)
	var cfg: Dictionary = (w["model"] as TowerModel).shaft_config(w["uid"] as int)
	assert_int(int(cfg["cars"])).is_equal(1)


func test_setters_validate_and_bump_version() -> void:
	var w: Dictionary = LiftFixtures.world(6)
	var m: TowerModel = w["model"] as TowerModel
	var uid: int = w["uid"] as int
	var v: int = m.version
	assert_int(m.set_shaft_cars(uid, 0)).is_equal(R.INVALID_VALUE)
	assert_int(m.set_shaft_cars(uid, 9)).is_equal(R.INVALID_VALUE)
	assert_int(m.version).is_equal(v)
	var funds: int = m.funds
	assert_int(m.set_shaft_cars(uid, 3)).is_equal(R.OK)
	assert_int(funds - m.funds).is_equal(16000)
	assert_int(m.version).is_greater(v)
	assert_int(m.set_shaft_cars(uid, 2)).is_equal(R.OK)
	assert_int(m.funds - (funds - 16000)).is_equal(4000)
	assert_int(m.set_shaft_depart_wait(uid, 7)).is_equal(R.INVALID_VALUE)
	assert_int(m.set_shaft_depart_wait(uid, 65)).is_equal(R.INVALID_VALUE)
	assert_int(m.set_shaft_depart_wait(uid, 60)).is_equal(R.OK)
	var bad: Array[int] = [1, 99]
	assert_int(m.set_shaft_stops(uid, bad)).is_equal(R.INVALID_VALUE)
	var none: Array[int] = []
	assert_int(m.set_shaft_stops(uid, none)).is_equal(R.INVALID_VALUE)
	var ok: Array[int] = [3, 2, 2]
	assert_int(m.set_shaft_stops(uid, ok)).is_equal(R.OK)
	assert_array(m.shaft_config(uid)["stops"] as Array).is_equal([0, 2, 3, 5])
	assert_int(m.set_shaft_mode(uid, "weekday_morning", "sideways")).is_equal(R.INVALID_VALUE)
	assert_int(m.set_shaft_mode(uid, "nope", "normal")).is_equal(R.INVALID_VALUE)
	assert_int(m.set_shaft_mode(uid, "weekday_morning", "normal")).is_equal(R.OK)
	assert_int(m.set_shaft_cars(9999, 2)).is_equal(R.NOTHING_THERE)


func test_bulldoze_refunds_floors_and_cars() -> void:
	var w: Dictionary = LiftFixtures.world(4, 2)
	var m: TowerModel = w["model"] as TowerModel
	var before: int = m.funds
	assert_int(m.bulldoze(Vector2i(13, 2))).is_equal(R.OK)
	# per-floor model: one segment goes (refund 50 percent of that segment only), the shaft splits
	assert_int(m.funds - before).is_equal(floori(2500 * 0.5))
	assert_object(m.shaft(w["uid"] as int)).is_not_null()
	assert_int(m.shaft(w["uid"] as int).floors_tall).is_equal(2)
	# cars are refunded with the last segment of a shaft
	var before2: int = m.funds
	assert_int(m.bulldoze(Vector2i(13, 1))).is_equal(R.OK)
	assert_int(m.bulldoze(Vector2i(13, 0))).is_equal(R.OK)
	assert_int(m.funds - before2).is_greater_equal(floori(2500 * 0.5) * 2)
