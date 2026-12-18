extends GdUnitTestSuite
## Tier IV/V build-gate rooms (design/quick-specs/tier-iv-v-rooms.md). Story type: Logic (BLOCKING).

const X: int = 40


func _catalog() -> FacilityCatalog:
	return FacilityCatalog.load_from_file("res://assets/data/facilities.json")


func _tower() -> TowerModel:
	var m := TowerModel.new(_catalog())
	for f: int in range(1, 5):
		m.place_many("floor", TowerFixtures.row(m.catalog.start_lobby_x, f, m.catalog.start_lobby_width))
	m.funds = 10000000
	return m


func test_penthouse_critic_loads_with_spec_values() -> void:
	var d: FacilityDef = _catalog().get_def("penthouse_critic")
	assert_object(d).is_not_null()
	assert_str(d.name).is_equal("Critic Suite")
	assert_int(d.tier).is_equal(3)
	assert_int(d.width).is_equal(12)
	assert_int(d.cost).is_equal(60000)
	assert_str(d.floors).is_equal("above")
	assert_str(d.tab).is_equal("hotel")
	assert_bool(d.color.is_equal_approx(Color("#D4AF37"))).is_true()
	assert_str(String(d.sim["role"])).is_equal("guest")
	assert_int(int(d.sim["occupants"])).is_equal(2)
	assert_int(int(d.sim["price_per_night"])).is_equal(4500)
	assert_int(int(d.sim["clean_minutes"])).is_equal(60)
	assert_int(int(d.sim["upkeep_per_quarter"])).is_equal(900)


func test_transit_hub_loads_with_spec_values() -> void:
	var d: FacilityDef = _catalog().get_def("transit_hub")
	assert_object(d).is_not_null()
	assert_str(d.name).is_equal("Transit Hub")
	assert_int(d.tier).is_equal(4)
	assert_int(d.width).is_equal(30)
	assert_int(d.floors_tall).is_equal(3)
	assert_int(d.cost).is_equal(250000)
	assert_str(d.floors).is_equal("below")
	assert_str(d.tab).is_equal("visitors")
	assert_str(String(d.sim["group"])).is_equal("transit_hub")
	assert_int(int(d.sim["spaces"])).is_equal(25)
	assert_int(int(d.sim["fee_per_visit"])).is_equal(16)
	assert_int(int(d.sim["upkeep_per_quarter"])).is_equal(6000)


func test_penthouse_critic_locked_below_tier_three() -> void:
	var m: TowerModel = _tower()
	for t: int in [1, 2]:
		m.tier = t
		assert_int(m.check_place("penthouse_critic", Vector2i(X, 2))).is_equal(TowerModel.Result.LOCKED)
	m.tier = 3
	assert_int(m.check_place("penthouse_critic", Vector2i(X, 2))).is_equal(TowerModel.Result.OK)


func test_transit_hub_locked_below_tier_four() -> void:
	var m: TowerModel = _tower()
	for t: int in [1, 2, 3]:
		m.tier = t
		assert_int(m.check_place("transit_hub", Vector2i(X, 1))).is_equal(TowerModel.Result.LOCKED)
	m.tier = 4
	assert_int(m.check_place("transit_hub", Vector2i(X, 1))).is_not_equal(TowerModel.Result.LOCKED)


func test_every_prestige_build_id_exists_in_catalog() -> void:
	var cat: FacilityCatalog = _catalog()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/prestige_tiers.json")) as Dictionary
	var named: Array[String] = []
	for row: Dictionary in d["tiers"]:
		for id: String in row["build"]:
			named.append(id)
			assert_object(cat.get_def(id)).is_not_null()
	assert_bool(named.has("penthouse_critic")).is_true()
	assert_bool(named.has("transit_hub")).is_true()
