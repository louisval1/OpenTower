extends GdUnitTestSuite
## Condo room (option C, design/quick-specs/population-capacity-options.md): shipped data values,
## resident role, tier-3 gating, Landmark gate. Story type: Logic (BLOCKING).

const CONDO_X: int = 40


func _catalog() -> FacilityCatalog:
	return FacilityCatalog.load_from_file("res://assets/data/facilities.json")


func _tower() -> TowerModel:
	var m := TowerModel.new(_catalog())
	for f: int in range(1, 3):
		m.place_many("floor", TowerFixtures.row(m.catalog.start_lobby_x, f, m.catalog.start_lobby_width))
	return m


func test_condo_loads_with_expected_values() -> void:
	var def: FacilityDef = _catalog().get_def("condo")
	assert_object(def).is_not_null()
	assert_int(def.tier).is_equal(3)
	assert_str(def.tab).is_equal("living")
	assert_int(def.width).is_equal(8)
	assert_int(def.floors_tall).is_equal(1)
	assert_int(def.cost).is_equal(32000)
	assert_str(def.floors).is_equal("above")
	assert_bool(def.color.is_equal_approx(_catalog().get_def("apartment").color)).is_false()


func test_condo_sim_block_counts_as_resident() -> void:
	var fsim: FacilitySim = FacilitySim.from_def(_catalog().get_def("condo"))
	assert_str(fsim.role).is_equal("resident")
	assert_int(fsim.occupants).is_equal(3)
	assert_int(fsim.sale_price).is_equal(45000)
	assert_int(fsim.upkeep_per_quarter).is_equal(450)
	assert_bool(fsim.has_tenants()).is_true()


func test_condo_is_listed_in_living_tab() -> void:
	var ids: Array[String] = []
	for def: FacilityDef in _catalog().defs_in_tab("living"):
		ids.append(def.id)
	assert_array(ids).contains(["apartment", "condo"])


func test_condo_density_beats_apartment() -> void:
	var cat: FacilityCatalog = _catalog()
	var condo: FacilitySim = FacilitySim.from_def(cat.get_def("condo"))
	var apt: FacilitySim = FacilitySim.from_def(cat.get_def("apartment"))
	var condo_density: float = float(condo.occupants) / cat.get_def("condo").width
	var apt_density: float = float(apt.occupants) / cat.get_def("apartment").width
	assert_float(condo_density).is_equal_approx(3.0 / 8.0, 0.0001)
	assert_float(condo_density).is_greater(apt_density)


func test_condo_locked_until_tier_three() -> void:
	var m: TowerModel = _tower()
	for t: int in [1, 2]:
		m.tier = t
		assert_int(m.check_place("condo", Vector2i(CONDO_X, 1))).is_equal(TowerModel.Result.LOCKED)
	m.tier = 3
	assert_int(m.check_place("condo", Vector2i(CONDO_X, 1))).is_equal(TowerModel.Result.OK)


func test_landmark_population_gate_is_9500() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/prestige_tiers.json")) as Dictionary
	assert_int(int(d.get("landmark_population", 0))).is_equal(9500)
	assert_array(PrestigeConfig.load_from_file().validate()).is_empty()


func test_condo_is_a_content_type_for_the_content_gate() -> void:
	var cfg: PrestigeConfig = PrestigeConfig.load_from_file()
	assert_array(cfg.content_types).contains(["apartment", "condo"])
