extends GdUnitTestSuite
## Security Post tier regression: unlocks at tier II (facility data) and is the Build requirement for
## tier III (prestige data), per GDD section 4 and 5. Uses the shipped data files. Story type: Logic (BLOCKING).

const POST_X: int = 40


func _catalog() -> FacilityCatalog:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/facilities.json"))
	return FacilityCatalog.from_dict(parsed as Dictionary)


## Real catalog, floors 1..2 over the start lobby, stairs chain from the street, ample funds.
func _tower() -> TowerModel:
	var m := TowerModel.new(_catalog())
	for f: int in range(1, 3):
		m.place_many("floor", TowerFixtures.row(m.catalog.start_lobby_x, f, m.catalog.start_lobby_width))
	return m


func test_data_facility_tier_two_and_tier_three_build_row() -> void:
	assert_int(_catalog().get_def("security_post").tier).is_equal(2)
	var cfg: PrestigeConfig = PrestigeConfig.load_from_file()
	assert_array(cfg.row_for(3).build).contains(["security_post"])
	assert_array(cfg.row_for(2).build).is_empty()


func test_locked_at_tier_one_allowed_at_tier_two() -> void:
	var m: TowerModel = _tower()
	assert_int(m.tier).is_equal(1)
	assert_int(m.check_place("security_post", Vector2i(POST_X, 1))).is_equal(TowerModel.Result.LOCKED)
	m.tier = 2
	assert_int(m.check_place("security_post", Vector2i(POST_X, 1))).is_equal(TowerModel.Result.OK)


func test_tier_two_tower_builds_post_and_satisfies_tier_three_build_row() -> void:
	var m: TowerModel = _tower()
	m.tier = 2
	var sim := Simulation.new(m, SimFixtures.make_config(), PrestigeConfig.load_from_file())
	sim.tier_state.current = 2
	assert_str(_build_row(sim)["status"]).is_equal("red")
	assert_int(m.place("security_post", Vector2i(POST_X, 1))).is_equal(TowerModel.Result.OK)
	# Floor 1 is one flight above the street: add stairs so the post has a public route.
	assert_int(m.place("stairs", Vector2i(32, 0))).is_equal(TowerModel.Result.OK)
	assert_bool(sim.security_active()).is_true()
	var row: Dictionary = _build_row(sim)
	assert_str(row["status"]).is_equal("green")
	assert_bool(row["met"]).is_true()


func _build_row(sim: Simulation) -> Dictionary:
	assert_int(sim.tier_progress()["next_tier"]).is_equal(3)
	for r: Dictionary in sim.tier_progress()["rows"]:
		if r["id"] == "build:security_post":
			return r
	fail("no build:security_post row")
	return {}
