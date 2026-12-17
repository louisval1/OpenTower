extends GdUnitTestSuite
## Planner transfers between shafts at sky lobbies (spec 3.3, FP1). Story type: Logic (BLOCKING).

const R := TowerModel.Result


func _office(m: TowerModel, f: int) -> TowerModel.Placement:
	assert_int(m.place("office", Vector2i(30, f))).is_equal(R.OK)
	return m.placement_at(Vector2i(30, f))


func _lifts(r: RoutePlanner.Route) -> Array[RoutePlanner.Leg]:
	var out: Array[RoutePlanner.Leg] = []
	for leg: RoutePlanner.Leg in r.legs:
		if leg.kind == RoutePlanner.Leg.Kind.LIFT:
			out.append(leg)
	return out


func _two_zone(sky: bool) -> Dictionary:
	var m: TowerModel = SkyFixtures.tower(30)
	if sky:
		SkyFixtures.add_sky_lobbies(m, 15)
	SkyFixtures.add_zone_shaft(m, 0)
	SkyFixtures.add_zone_shaft(m, 1)
	return {"m": m, "office": _office(m, 25)}


func test_two_zone_route_has_two_legs_and_bias_in_plan_cost() -> void:
	var w: Dictionary = _two_zone(true)
	var m: TowerModel = w["m"] as TowerModel
	var r: RoutePlanner.Route = RoutePlanner.new(m, SkyFixtures.config(3, 0.5)).plan_from_street(w["office"] as TowerModel.Placement)
	assert_bool(r.ok).is_true()
	assert_int(r.lift_legs).is_equal(2)
	assert_float(r.plan_cost).is_equal_approx(r.minutes + 0.5, 0.0001)


func test_transfer_on_sky_lobby_uses_the_faster_walk() -> void:
	var fast: RoutePlanner.Route = RoutePlanner.new((_two_zone(true)["m"]) as TowerModel, SkyFixtures.config()).plan(
			0, 14.0, 25, 32.0)
	var w: Dictionary = _two_zone(false)
	var slow: RoutePlanner.Route = RoutePlanner.new(w["m"] as TowerModel, SkyFixtures.config()).plan(0, 14.0, 25, 32.0)
	assert_bool(fast.ok and slow.ok).is_true()
	# transfer walk 14 -> 22 on floor 15: 8 cells
	var walk_fast: float = 0.0
	var walk_slow: float = 0.0
	for leg: RoutePlanner.Leg in fast.legs:
		if leg.kind == RoutePlanner.Leg.Kind.WALK and leg.floor_index == 15:
			walk_fast += leg.minutes
	for leg2: RoutePlanner.Leg in slow.legs:
		if leg2.kind == RoutePlanner.Leg.Kind.WALK and leg2.floor_index == 15:
			walk_slow += leg2.minutes
	assert_float(walk_fast).is_equal_approx(8.0 / 3.0, 0.0001)
	assert_float(walk_slow).is_equal_approx(8.0, 0.0001)


func test_max_lift_legs_1_is_unreachable_and_2_or_3_reach() -> void:
	var w: Dictionary = _two_zone(true)
	var m: TowerModel = w["m"] as TowerModel
	var o: TowerModel.Placement = w["office"] as TowerModel.Placement
	assert_bool(RoutePlanner.new(m, SkyFixtures.config(1)).plan_from_street(o).ok).is_false()
	assert_bool(RoutePlanner.new(m, SkyFixtures.config(2)).plan_from_street(o).ok).is_true()
	assert_bool(RoutePlanner.new(m, SkyFixtures.config(3)).plan_from_street(o).ok).is_true()


func test_three_legs_allowed_and_four_legs_unreachable() -> void:
	var m: TowerModel = SkyFixtures.tower(60)
	for f: int in [15, 30, 45]:  # runs wide enough (x 12..39) to hold all four zone shafts
		assert_int(m.place_sky_run("sky_lobby", SkyFixtures.run_cells(f, 12, 28))).is_equal(R.OK)
	for z: int in range(4):
		SkyFixtures.add_zone_shaft(m, z)
	assert_int(m.place("office", Vector2i(12, 40))).is_equal(R.OK)
	assert_int(m.place("office", Vector2i(12, 55))).is_equal(R.OK)
	var three: RoutePlanner.Route = RoutePlanner.new(m, SkyFixtures.config(3)).plan_from_street(m.placement_at(Vector2i(12, 40)))
	assert_bool(three.ok).is_true()
	assert_int(three.lift_legs).is_equal(3)
	var planner := RoutePlanner.new(m, SkyFixtures.config(3))
	assert_bool(planner.plan_from_street(m.placement_at(Vector2i(12, 55))).ok).is_false()
	assert_bool(RoutePlanner.new(m, SkyFixtures.config(4)).plan_from_street(m.placement_at(Vector2i(12, 55))).ok).is_true()


func test_fewer_legs_win_with_a_large_bias() -> void:
	var w: Dictionary = _two_zone(true)
	var m: TowerModel = w["m"] as TowerModel
	assert_int(m.place_shaft("lift", Vector2i(36, 0), 26)).is_equal(R.OK)  # direct shaft 0..25
	var o: TowerModel.Placement = w["office"] as TowerModel.Placement
	var r: RoutePlanner.Route = RoutePlanner.new(m, SkyFixtures.config(3, 100.0)).plan_from_street(o)
	assert_int(r.lift_legs).is_equal(1)


func test_cache_is_cleared_when_the_tower_version_changes() -> void:
	var w: Dictionary = _two_zone(true)
	var m: TowerModel = w["m"] as TowerModel
	var planner := RoutePlanner.new(m, SkyFixtures.config())
	planner.plan_from_street(w["office"] as TowerModel.Placement)
	assert_int(planner.cache_size()).is_greater(0)
	assert_int(m.place("kiosk", Vector2i(20, 5))).is_equal(R.OK)
	planner.plan(0, 14.0, 1, 14.0)
	assert_int(planner.cache_size()).is_equal(1)
