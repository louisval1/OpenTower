class_name StarterCoreTest
extends GdUnitTestSuite
## StarterCore (ADR-0001 P4, design/utilities/01-systems.md s12). Story type: Logic (BLOCKING).

const P: String = "power"
const W: String = "water"


static func _cfg(enforce: bool = true, core: bool = true) -> UtilityConfig:
	var c := UtilityConfig.load_from_file(UtilityConfig.DEFAULT_PATH)  # loads per room def
	c.enforce = enforce
	c.starter_core = core
	return c


static func _new_model() -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	m.funds = 5000000
	return m


func test_funds_unchanged_and_plants_present() -> void:
	var m: TowerModel = _new_model()
	var before: int = m.funds
	assert_bool(StarterCore.apply(m, _cfg())).is_true()
	assert_int(m.funds).is_equal(before)
	assert_bool(m.can_undo()).is_false()
	var ids: Array[String] = []
	for pl: TowerModel.Placement in m.placements():
		ids.append(pl.def_id)
		if pl.def_id != "utility_shaft":
			assert_bool(pl.cell.y == -1 or pl.cell.y == -2).is_true()  # power floor -1, pumphouse stacked on -2
	assert_array(ids).contains(["power_station", "water_pumphouse", "utility_shaft"])


func test_riser_cells_valid_to_starter_floor_only() -> void:
	var m: TowerModel = _new_model()
	var n: int = _cfg().starter_riser_floors
	StarterCore.apply(m, _cfg())
	for u: String in [P, W]:
		var risers: Array[Vector2i] = m.lines.cells(u, LineNetwork.RISER)
		assert_int(risers.size()).is_equal(n + 3)  # floors -2..n
		for c: Vector2i in risers:
			assert_bool(m.is_riser_column(c)).is_true()
			assert_bool(c.y >= -2 and c.y <= n).is_true()
		assert_int(m.lines.cell_count(u, LineNetwork.BRANCH)).is_greater(0)


func test_starter_floors_served_next_floor_not() -> void:
	var m: TowerModel = _new_model()
	var n: int = _cfg().starter_riser_floors
	StarterCore.apply(m, _cfg())
	var sx: int = m.catalog.start_lobby_x + m.catalog.get_def("power_station").width
	for f: int in range(1, n + 2):
		m.place_many("floor", TowerFixtures.row(sx, f, 20))
		assert_int(m.place("office", Vector2i(sx + 2, f))).is_equal(TowerModel.Result.OK)
		for u: String in [P, W]:
			m.add_line_cells(u, LineNetwork.BRANCH, TowerFixtures.row(sx, f, 4))
	var svc := UtilityService.new(m, _cfg())
	svc.update(1)
	for f: int in range(1, n + 2):
		var uid: int = m.placement_at(Vector2i(sx + 2, f)).uid
		assert_bool(svc.is_served(uid)).is_equal(f <= n)


func test_noop_when_flags_off() -> void:
	for flags: Array in [[false, true], [true, false], [false, false]]:
		var m: TowerModel = _new_model()
		assert_bool(StarterCore.apply(m, _cfg(flags[0], flags[1]))).is_false()
		assert_int(m.placements().size()).is_equal(0)
		assert_int(m.lines.cell_count(P, LineNetwork.RISER)).is_equal(0)


func test_second_apply_is_noop() -> void:
	var m: TowerModel = _new_model()
	StarterCore.apply(m, _cfg())
	var n: int = m.placements().size()
	assert_bool(StarterCore.apply(m, _cfg())).is_false()
	assert_int(m.placements().size()).is_equal(n)
