extends GdUnitTestSuite
## The street-tree / heap RoutePlanner returns the same routes and costs as the original linear-scan planner
## (kept as `LegacyRoutePlanner` in this folder). Story type: Logic (BLOCKING).

const R := TowerModel.Result
const EPS: float = 0.000001


func _same(new_r: RoutePlanner.Route, old_r: LegacyRoutePlanner.Route, label: String) -> void:
	assert_bool(new_r.ok).override_failure_message(label + " ok").is_equal(old_r.ok)
	if not old_r.ok:
		return
	assert_float(new_r.plan_cost).override_failure_message(label + " cost").is_equal_approx(old_r.plan_cost, EPS)
	assert_float(new_r.minutes).override_failure_message(label + " minutes").is_equal_approx(old_r.minutes, EPS)
	assert_int(new_r.legs.size()).override_failure_message(label + " legs").is_equal(old_r.legs.size())
	assert_int(new_r.stair_floors).is_equal(old_r.stair_floors)
	assert_int(new_r.lift_legs).is_equal(old_r.lift_legs)
	assert_float(new_r.end_x).is_equal_approx(old_r.end_x, EPS)
	assert_float(new_r.start_x).is_equal_approx(old_r.start_x, EPS)
	for i: int in range(mini(new_r.legs.size(), old_r.legs.size())):
		var a: RoutePlanner.Leg = new_r.legs[i]
		var b: LegacyRoutePlanner.Leg = old_r.legs[i]
		assert_int(int(a.kind)).override_failure_message(label + " leg kind").is_equal(int(b.kind))
		assert_float(a.x0).is_equal_approx(b.x0, EPS)
		assert_float(a.x1).is_equal_approx(b.x1, EPS)
		assert_int(a.floor_index).is_equal(b.floor_index)
		assert_int(a.floor_to).is_equal(b.floor_to)


func _compare(m: TowerModel, config: SimConfig, floors: Array[int], xs: Array[float]) -> int:
	var lifts_new := LiftSystem.new(m, config)
	var lifts_old := LiftSystem.new(m, config)
	var fresh := RoutePlanner.new(m, config, lifts_new)
	var legacy := LegacyRoutePlanner.new(m, config, lifts_old)
	var trips: int = 0
	for staff: bool in [false, true]:
		for f: int in floors:
			for x: float in xs:
				_same(fresh.plan(RoutePlanner.STREET, 0.0, f, x, staff), legacy.plan(LegacyRoutePlanner.STREET, 0.0, f, x, staff), "street->%d@%s" % [f, x])
				_same(fresh.plan(f, x, RoutePlanner.STREET, 0.0, staff), legacy.plan(f, x, LegacyRoutePlanner.STREET, 0.0, staff), "%d@%s->street" % [f, x])
				_same(fresh.plan(floors[0], 20.5, f, x, staff), legacy.plan(floors[0], 20.5, f, x, staff), "f0->%d@%s" % [f, x])
				trips += 3
	return trips


func test_express_tower_matches_legacy_planner() -> void:
	var m: TowerModel = SkyFixtures.tower(60)
	SkyFixtures.add_sky_lobbies(m, 60)
	assert_int(m.place_shaft("express_lift", Vector2i(12, 0), 61)).is_equal(R.OK)
	var floors: Array[int] = [0, 1, 7, 14, 15, 16, 29, 30, 44, 45, 52, 60]
	var xs: Array[float] = [3.5, 12.5, 15.0, 31.5, 44.0]
	var trips: int = _compare(m, SkyFixtures.config(), floors, xs)
	assert_int(trips).is_greater(100)


func test_stairs_tower_matches_legacy_planner() -> void:
	var m: TowerModel = SimFixtures.make_tower(8, SimFixtures.START_FUNDS, false)  # legacy planner knows only 2-floor stairs
	SimFixtures.add_stairs_chain(m, 5)
	var floors: Array[int] = [0, 1, 2, 3, 4, 5, 6, 8]
	var xs: Array[float] = [1.5, 10.0, 13.5, 30.5, 32.0, 50.5]
	var trips: int = _compare(m, SimFixtures.make_config(), floors, xs)
	assert_int(trips).is_greater(100)
