extends GdUnitTestSuite
## Inspect panel data: names, tenancy length, happiness and complaints for any room type.
## Story type: Logic (BLOCKING).

var _cfg: InspectInfo
var _sc: SimConfig


func before_test() -> void:
	_cfg = InspectInfo.load_default()
	_sc = SimFixtures.make_config()


func _tower() -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(4)
	SimFixtures.add_stairs_chain(m, 4)
	return m


func _uid(m: TowerModel, x: int, y: int) -> int:
	return m.placement_at(Vector2i(x, y)).uid


func _settled_sim(m: TowerModel) -> Simulation:
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 1, 600)
	return sim


func test_data_covers_every_style_with_words() -> void:
	for id: String in _cfg.def_styles:
		var style: String = _cfg.style_of(id)
		if style != "":
			assert_bool(_cfg.styles.has(style)).is_true()
	for style: String in _cfg.styles:
		assert_array((_cfg.styles[style] as Dictionary)["firsts"] as Array).is_not_empty()
		assert_str(String((_cfg.styles[style] as Dictionary)["occupant_label"])).is_not_empty()


func test_names_are_deterministic_and_vary_by_uid_and_tenancy() -> void:
	var a: String = _cfg.name_for("business", 7, 12, 3)
	assert_str(a).is_not_empty()
	assert_str(_cfg.name_for("business", 7, 12, 3)).is_equal(a)
	var seen: Dictionary = {}
	for uid: int in range(1, 40):
		seen[_cfg.name_for("business", 7, uid, 3)] = true
	assert_int(seen.size()).is_greater(10)
	var tenancies: Dictionary = {}
	for day: int in range(0, 30):
		tenancies[_cfg.name_for("household", 7, 12, day)] = true
	assert_int(tenancies.size()).is_greater(3)
	assert_str(_cfg.name_for("no_such_style", 7, 1, 0)).is_empty()


func test_household_name_uses_the_data_format() -> void:
	assert_str(_cfg.name_for("household", 1, 5, 0)).starts_with("The ").ends_with(" household")


func test_name_consumes_no_rng_and_leaves_sim_state_unchanged() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	var sim: Simulation = _settled_sim(m)
	var before: String = JSON.stringify(sim.to_dict())
	var uid: int = _uid(m, 20, 2)
	sim.inspect_info(uid)
	sim.inspect_info(uid)
	assert_str(JSON.stringify(sim.to_dict())).is_equal(before)


func test_office_info_has_business_name_employees_and_tenancy() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	var sim: Simulation = _settled_sim(m)
	var uid: int = _uid(m, 20, 2)
	var info: Dictionary = sim.inspect_info(uid)
	assert_bool(bool(info["occupied"])).is_true()
	assert_str(String(info["occupant_label"])).is_equal("Business")
	assert_str(String(info["occupant_name"])).is_not_empty()
	assert_str(String(info["occupant_name"])).is_equal(String(sim.inspect_info(uid)["occupant_name"]))
	assert_int(int(info["count"])).is_equal(sim.facility_state(uid).tenants.size())
	assert_int(int(info["count"])).is_greater(0)
	assert_str(String(info["count_noun"])).is_equal("employees")
	assert_int(int(info["tenant_since_day"])).is_equal(sim.facility_state(uid).tenant_since_day)
	assert_int(int(info["tenancy_days"])).is_greater_equal(0)
	assert_str(String(info["tenancy_text"])).is_not_empty()


func test_apartment_is_a_household_with_residents() -> void:
	var m: TowerModel = _tower()
	m.place("apartment", Vector2i(20, 2))
	var sim: Simulation = _settled_sim(m)
	var info: Dictionary = sim.inspect_info(_uid(m, 20, 2))
	assert_str(String(info["occupant_name"])).starts_with("The ")
	assert_str(String(info["occupant_label"])).is_equal("Tenant")
	assert_str(String(info["count_noun"])).is_equal("residents")
	assert_str(String(info["facility_name"])).is_not_empty()


func test_tenancy_grows_with_days_and_quarters() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 0, 600)
	var uid: int = _uid(m, 20, 2)
	var day0: int = int(sim.inspect_info(uid)["tenant_since_day"])
	assert_int(day0).is_greater_equal(0)
	SimFixtures.run_to(sim, day0 + 1, 600)
	var info: Dictionary = sim.inspect_info(uid)
	if bool(info["occupied"]):  # tenants may have left after a settlement; then tenancy restarts
		assert_int(int(info["tenancy_days"])).is_equal(sim.clock.minute / sim.config.minutes_per_day - int(info["tenant_since_day"]))
		assert_int(int(info["tenancy_quarters"])).is_equal(int(info["tenancy_days"]) / sim.config.days_per_quarter)


func test_vacant_facility_has_no_name_and_a_status() -> void:
	var m: TowerModel = SimFixtures.make_tower(4)
	m.place("office", Vector2i(20, 2))  # no stairs: unreachable
	var sim: Simulation = SimFixtures.make_sim(m)
	SimFixtures.run_to(sim, 0, 700)
	var info: Dictionary = sim.inspect_info(_uid(m, 20, 2))
	assert_bool(bool(info["occupied"])).is_false()
	assert_str(String(info["occupant_name"])).is_empty()
	assert_int(int(info["tenancy_days"])).is_equal(-1)
	assert_str(String(info["tenancy_text"])).is_empty()
	assert_int(int(info["count"])).is_equal(0)
	assert_str(String(info["status"])).is_not_empty()
	assert_str(String(info["grade"])).is_equal("grey")
	assert_int(int(info["happiness"])).is_equal(-1)


func test_snack_bar_has_an_owner_and_counts_people_inside() -> void:
	var m: TowerModel = _tower()
	m.place("snack_bar", Vector2i(20, 2))
	var sim: Simulation = _settled_sim(m)
	var info: Dictionary = sim.inspect_info(_uid(m, 20, 2))
	assert_str(String(info["occupant_label"])).is_equal("Owner")
	assert_str(String(info["occupant_name"])).is_not_empty()
	assert_str(String(info["count_noun"])).is_equal("customers inside")
	assert_int(int(info["tenant_since_day"])).is_greater_equal(0)


func test_unknown_uid_gives_empty_dictionary() -> void:
	var sim: Simulation = SimFixtures.make_sim(_tower())
	assert_dict(sim.inspect_info(987654)).is_empty()


func test_happiness_and_complaints_map_through_complaint_config() -> void:
	var fs := FacilityState.new()
	fs.tenants = [1, 2] as Array[int]
	fs.occupied = true
	fs.grade = FacilityState.Grade.RED
	fs.last_score = 41.6
	fs.tenant_since_day = 2
	var fsim: FacilitySim = FacilitySim.from_dict({"role": "office_worker", "occupants": 2})
	var cc: Complaints = Complaints.load_default()
	var kinds: Array[String] = ["long_waits", "crowding"]
	var info: Dictionary = _cfg.build(9, "office", "Office Suite", fsim, fs, kinds, cc, _sc, 6 * _sc.minutes_per_day, 0)
	assert_str(String(info["grade"])).is_equal("red")
	assert_str(String(info["happiness_label"])).is_equal("Unhappy")
	assert_int(int(info["happiness"])).is_equal(42)
	assert_int(int(info["tenancy_days"])).is_equal(4)
	var rows: Array = info["complaints"] as Array
	assert_int(rows.size()).is_equal(2)
	assert_str(String((rows[0] as Dictionary)["headline"])).is_equal("Long waits")
	assert_str(String((rows[0] as Dictionary)["want"])).is_equal(cc.want("long_waits"))


func test_hotel_lists_each_guest_by_name() -> void:
	var fs := FacilityState.new()
	fs.tenants = [4, 5] as Array[int]
	fs.tenant_since_day = 3
	var fsim: FacilitySim = FacilitySim.from_dict({"role": "guest", "occupants": 2, "price_per_night": 1000})
	var info: Dictionary = _cfg.build(8, "hotel_double", "Hotel Double", fsim, fs, [] as Array[String],
			Complaints.load_default(), _sc, 3 * _sc.minutes_per_day, 0)
	assert_bool(bool(info["occupied"])).is_true()
	assert_str(String(info["count_noun"])).is_equal("guests")
	assert_int((info["members"] as Array).size()).is_equal(2)
	assert_str(String(info["tenancy_text"])).is_equal(_cfg.text["tenancy_new"])


func test_tenant_since_day_round_trips_and_old_saves_default_to_unknown() -> void:
	var fs := FacilityState.new()
	fs.tenant_since_day = 17
	var d: Dictionary = fs.to_dict()
	var fs2 := FacilityState.new()
	assert_bool(fs2.load_dict(d)).is_true()
	assert_int(fs2.tenant_since_day).is_equal(17)
	d.erase("tenant_since_day")
	var fs3 := FacilityState.new()
	assert_bool(fs3.load_dict(d)).is_true()
	assert_int(fs3.tenant_since_day).is_equal(-1)
