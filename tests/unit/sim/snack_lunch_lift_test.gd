extends GdUnitTestSuite
## BUG-2 (playtest5): in a lift-served tower the snack bar got no lunch diners because the planner's lift wait
## estimate (pace-scaled: ~8.6 game min per stop) exceeded lunch_trip_max_minutes (40). The limit is rescaled in
## assets/data/simulation.json; this pins that a lift-only trip reaches the bar and the shipped limit covers a tall tower.
## Story: QA-PLAYTEST5. Story type: Logic (BLOCKING).

const SIM_PATH := "res://assets/data/simulation.json"


func test_two_floor_lift_tower_fills_the_snack_bar_at_lunch() -> void:
	var real: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var m: TowerModel = SimFixtures.make_tower(2)
	assert(m.place_shaft("lift", Vector2i(30, 0), 3) == TowerModel.Result.OK)
	m.place("snack_bar", Vector2i(20, 1))
	for x: int in [36, 44, 52, 60]:
		m.place("office", Vector2i(x, 2))
	var sim: Simulation = SimFixtures.make_sim(m, {"schedules": {"lunch_trip_max_minutes": real.lunch_trip_max_minutes}})
	sim.sync_with_model()
	var bar: TowerModel.Placement = m.placement_at(Vector2i(20, 1))
	var best: int = 0
	var rows := PackedFloat32Array()
	for _i in sim.config.minutes_per_day:
		sim.step_minute()
		var mod: int = sim.clock.minute_of_day()
		if mod < 11 * 60 + 30 or mod > 14 * 60:
			continue
		var n: int = sim.people_view_rows(Rect2(0, -2, 200, 12), rows)
		var inside: int = 0
		for i in n:
			var ro: int = i * Simulation.VIEW_ROW_STRIDE
			if int(rows[ro + 4]) == Person.State.USING and roundi(rows[ro + 1]) == bar.cell.y \
					and rows[ro] >= bar.cell.x and rows[ro] < bar.cell.x + bar.width:
				inside += 1
		best = maxi(best, inside)
	assert_int(best).is_greater(0)


func test_shipped_lunch_limit_covers_a_tall_lift_tower_trip() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var m: TowerModel = SimFixtures.make_tower(12)
	assert(m.place_shaft("lift", Vector2i(30, 0), 13) == TowerModel.Result.OK)
	var sim := Simulation.new(m, cfg)
	var r: RoutePlanner.Route = sim.planner.plan(3, 12.0, 1, 22.0)
	assert_bool(r.ok).is_true()
	assert_float(r.minutes).is_less(cfg.lunch_trip_max_minutes)
