extends GdUnitTestSuite
## FacilityCatalog / FacilityDef parsing. Story type: Logic (BLOCKING).

const REAL_PATH := "res://assets/data/facilities.json"


func test_from_dict_reads_rules() -> void:
	var cat: FacilityCatalog = TowerFixtures.make_catalog(1234)
	assert_int(cat.start_funds).is_equal(1234)
	assert_float(cat.refund_ratio).is_equal(0.5)
	assert_int(cat.start_lobby_x).is_equal(TowerFixtures.LOBBY_X)
	assert_int(cat.start_lobby_width).is_equal(TowerFixtures.LOBBY_WIDTH)


func test_get_def_known_and_unknown() -> void:
	var cat: FacilityCatalog = TowerFixtures.make_catalog()
	var office: FacilityDef = cat.get_def("office")
	assert_object(office).is_not_null()
	assert_int(office.width).is_equal(TowerFixtures.OFFICE_W)
	assert_int(office.cost).is_equal(TowerFixtures.OFFICE_COST)
	assert_object(cat.get_def("nope")).is_null()


func test_all_defs_keeps_file_order() -> void:
	var ids: Array[String] = []
	for def: FacilityDef in TowerFixtures.make_catalog().all_defs():
		ids.append(def.id)
	assert_array(ids).contains_exactly(["lobby", "floor", "office", "kiosk", "stairs", "vault"])


func test_defs_in_tab_filters_by_tab() -> void:
	var cat: FacilityCatalog = TowerFixtures.make_catalog()
	assert_int(cat.defs_in_tab("structure").size()).is_equal(2)
	assert_int(cat.defs_in_tab("missing").size()).is_equal(0)


func test_refund_for_floors_odd_costs() -> void:
	var cat: FacilityCatalog = TowerFixtures.make_catalog()
	assert_int(cat.refund_for(cat.get_def("office"))).is_equal(TowerFixtures.OFFICE_COST / 2)
	assert_int(cat.refund_for(cat.get_def("floor"))).is_equal(TowerFixtures.FLOOR_COST / 2)


func test_def_is_structure_and_color() -> void:
	var cat: FacilityCatalog = TowerFixtures.make_catalog()
	assert_bool(cat.get_def("floor").is_structure()).is_true()
	assert_bool(cat.get_def("office").is_structure()).is_false()
	assert_bool(cat.get_def("floor").color.is_equal_approx(Color("#3B4250"))).is_true()


func test_def_defaults_when_keys_missing() -> void:
	var def: FacilityDef = FacilityDef.from_dict({"id": "bare"})
	assert_str(def.name).is_equal("bare")
	assert_int(def.tier).is_equal(1)
	assert_int(def.width).is_equal(1)
	assert_str(def.floors).is_equal("any")


func test_from_dict_empty_gives_empty_catalog() -> void:
	var cat: FacilityCatalog = FacilityCatalog.from_dict({})
	assert_int(cat.all_defs().size()).is_equal(0)
	assert_int(cat.start_funds).is_equal(0)


func test_real_data_file_loads_twenty_eight_items() -> void:
	var cat: FacilityCatalog = FacilityCatalog.load_from_file(REAL_PATH)
	assert_int(cat.all_defs().size()).is_equal(28)
	for id: String in ["lobby", "floor", "office", "apartment", "condo", "snack_bar", "stairs", "lift", "express_lift", "escalator",
			"hotel_single", "hotel_double", "hotel_penthouse", "cleaning_crew", "service_lift", "security_post", "plant_room", "sky_lobby",
			"bistro", "boutique", "event_hall", "cinema", "clinic", "car_park", "recycling_plant", "penthouse_critic", "transit_hub", "sky_garden"]:
		assert_object(cat.get_def(id)).is_not_null()
	assert_int(cat.tabs.size()).is_equal(8)
	assert_int(cat.get_def("stairs").floors_tall).is_equal(2)
	assert_int(cat.start_funds).is_greater(0)
