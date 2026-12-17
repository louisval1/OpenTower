extends GdUnitTestSuite
## Sky Garden data, floor 50+ rule, express extra stop, visit slot, neighbour row and reach (spec m7-endgame 3.3, A3).
## Story type: Logic (BLOCKING).

const R := TowerModel.Result
const EXPRESS_X: int = 70
const GARDEN_X: int = 32
const TOP: int = 60


## Real catalog, tier 5, floors 0..TOP slabbed under the lobby width, rich.
func _model(tier: int = 5) -> TowerModel:
	var cat: FacilityCatalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var m := TowerModel.new(cat)
	m.tier = tier
	m.funds = 100000000
	for f: int in range(1, TOP + 1):
		m.place_many("floor", TowerFixtures.row(30, f, 60))
	return m


func test_catalog_entry_matches_spec() -> void:
	var d: FacilityDef = FacilityCatalog.load_from_file("res://assets/data/facilities.json").get_def("sky_garden")
	assert_int(d.width).is_equal(28)
	assert_int(d.floors_tall).is_equal(4)
	assert_int(d.tier).is_equal(5)
	assert_int(d.min_floor).is_equal(50)
	assert_str(d.floors).is_equal("above")
	assert_str(d.tab).is_equal("visitors")


func test_min_floor_50_rejects_49() -> void:
	var m: TowerModel = _model()
	assert_int(m.check_place("sky_garden", Vector2i(GARDEN_X, 49))).is_equal(R.WRONG_FLOOR)
	assert_int(m.check_place("sky_garden", Vector2i(GARDEN_X, 50))).is_equal(R.OK)


func test_locked_below_tier_five() -> void:
	assert_int(_model(4).check_place("sky_garden", Vector2i(GARDEN_X, 50))).is_equal(R.LOCKED)


func test_four_floors_tall_and_top_at_most_100() -> void:
	var m: TowerModel = _model()
	for f: int in range(TOP + 1, 101):
		m.place_many("floor", TowerFixtures.row(30, f, 60))
	assert_int(m.check_place("sky_garden", Vector2i(GARDEN_X, 97))).is_equal(R.OK)  # 97..100
	assert_int(m.check_place("sky_garden", Vector2i(GARDEN_X, 98))).is_equal(R.OUT_OF_LOT)
	assert_int(m.place("sky_garden", Vector2i(GARDEN_X, 50))).is_equal(R.OK)
	assert_int(m.placement_at(Vector2i(GARDEN_X, 53)).floors_tall).is_equal(4)



func _build_express(m: TowerModel) -> int:
	# Sky lobbies on 45 and 60 give the shaft valid end stops.
	for f: int in [45, 60]:
		assert_int(m.place_sky_run("sky_lobby", TowerFixtures.row(60, f, 20))).is_equal(R.OK)
	assert_int(m.place_shaft("express_lift", Vector2i(EXPRESS_X, 45), 16)).is_equal(R.OK)  # floors 45..60
	for p: TowerModel.Placement in m.placements():
		if p.def_id == "express_lift":
			return p.uid
	return -1


func test_express_extra_stop_on_off_and_version_bump() -> void:
	var m: TowerModel = _model()
	var uid: int = _build_express(m)
	var sh: TowerModel.Placement = m.shaft(uid)
	assert_bool(m.stop_floor_valid(sh, 52)).is_false()  # no garden yet: only lobby / sky lobby floors
	assert_int(m.place("sky_garden", Vector2i(GARDEN_X, 52))).is_equal(R.OK)
	assert_bool(m.stop_floor_valid(sh, 52)).is_true()
	assert_bool(m.stop_floor_valid(sh, 53)).is_false()  # only the base floor, not the upper garden floors
	var garden: TowerModel.Placement = m.garden_base_at(52)
	assert_bool(m.garden_has_express_stop(garden)).is_true()  # on by default
	var v: int = m.version
	assert_int(m.set_shaft_stops(uid, [45, 60] as Array[int])).is_equal(R.OK)  # toggled off
	assert_bool(m.garden_has_express_stop(garden)).is_false()
	assert_int(m.version).is_equal(v + 1)
	assert_int(m.set_shaft_stops(uid, [45, 52, 60] as Array[int])).is_equal(R.OK)
	assert_bool(m.garden_has_express_stop(garden)).is_true()
	assert_int(m.version).is_equal(v + 2)


func test_no_express_stop_without_a_shaft() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("sky_garden", Vector2i(GARDEN_X, 52))).is_equal(R.OK)
	assert_bool(m.garden_has_express_stop(m.garden_base_at(52))).is_false()


func test_visit_hash_slot_is_17_and_data_driven() -> void:
	assert_int(EndgameConfig.load_default().garden_hash_slot).is_equal(17)
	assert_int(EndgameConfig.from_dict({"garden": {"hash_slot": 5}}).garden_hash_slot).is_equal(5)
	assert_int(EndgameConfig.load_default().garden_max_counted).is_equal(1)


func test_garden_is_a_visit_facility_with_evening_windows() -> void:
	var fs: FacilitySim = FacilitySim.from_def(FacilityCatalog.load_from_file("res://assets/data/facilities.json").get_def("sky_garden"))
	assert_bool(fs.is_visit_facility()).is_true()
	assert_int(fs.spaces).is_equal(200)
	assert_int(fs.fee_per_visit).is_equal(15)
	assert_int(fs.group.length()).is_greater(0)


func test_neighbour_row_likes_and_dislikes() -> void:
	var n: NeighbourModel = NeighbourModel.load_default()
	for g: String in ["bistro", "boutique", "cinema"]:
		assert_int(n.strength("sky_garden", g)).is_greater(0)
	for g2: String in ["recycling_plant", "car_park", "clinic"]:
		assert_int(n.strength("sky_garden", g2)).is_less(0)


func test_not_reached_without_stop_even_if_walkable() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("sky_garden", Vector2i(GARDEN_X, 52))).is_equal(R.OK)
	var sim: Simulation = SimFixtures.make_sim(m)
	assert_int(sim.reached_gardens().size()).is_equal(0)  # control: no express stop, no street route


func _shaft_uid(m: TowerModel) -> int:
	for p: TowerModel.Placement in m.placements():
		if p.def_id == "express_lift":
			return p.uid
	return -1


func test_stop_on_when_garden_built_before_express() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("sky_garden", Vector2i(GARDEN_X, 52))).is_equal(R.OK)
	_build_express(m)
	assert_bool(m.garden_has_express_stop(m.garden_base_at(52))).is_true()
	assert_bool((m.shaft(_shaft_uid(m)).config["stops"] as Array).has(52)).is_true()


func test_stop_on_when_garden_built_after_express() -> void:
	var m: TowerModel = _model()
	_build_express(m)
	assert_int(m.place("sky_garden", Vector2i(GARDEN_X, 52))).is_equal(R.OK)
	assert_bool(m.garden_has_express_stop(m.garden_base_at(52))).is_true()


## Real catalog; express 0..60 from the street lobby with sky lobbies; garden at floor 52 beside the shaft.
func _reached_world(garden_first: bool) -> TowerModel:
	var m: TowerModel = _model()
	for f: int in [15, 30, 45, 60]:
		assert_int(m.place_sky_run("sky_lobby", TowerFixtures.row(60, f, 20))).is_equal(R.OK)
	if garden_first:
		assert_int(m.place("sky_garden", Vector2i(GARDEN_X, 52))).is_equal(R.OK)
	assert_int(m.place_shaft("express_lift", Vector2i(EXPRESS_X, 0), 61)).is_equal(R.OK)
	if not garden_first:
		assert_int(m.place("sky_garden", Vector2i(GARDEN_X, 52))).is_equal(R.OK)
	return m


func test_garden_reached_with_stop_and_street_route_both_build_orders() -> void:
	for garden_first: bool in [true, false]:
		var m: TowerModel = _reached_world(garden_first)
		assert_bool(m.garden_has_express_stop(m.garden_base_at(52))).is_true()
		var sim := Simulation.new(m, SkyFixtures.config())
		assert_int(sim.reached_gardens().size()).is_equal(1)


func test_garden_not_reached_when_stop_toggled_off() -> void:
	var m: TowerModel = _reached_world(false)
	var uid: int = m.placement_at(Vector2i(EXPRESS_X, 0)).uid
	assert_int(m.set_shaft_stops(uid, [0, 15, 30, 45, 60] as Array[int])).is_equal(R.OK)
	var sim := Simulation.new(m, SkyFixtures.config())
	assert_int(sim.reached_gardens().size()).is_equal(0)
