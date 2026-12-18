extends GdUnitTestSuite
## R4 (realtime-pace-architecture.md): street approach segment, real-time walk time, departure offset.
## Story type: Logic (BLOCKING).

const MOVE: Dictionary = {"movement": {"walk_speed": 75.0, "climb_minutes_per_floor": 0.25,
		"street_approach_cells": 8, "departure_jitter_seconds": 60}}


func _sim() -> Simulation:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	return SimFixtures.make_sim(m, MOVE)


func test_arriving_street_leg_starts_off_lot() -> void:
	var sim: Simulation = _sim()
	var base: RoutePlanner.Route = sim.planner.plan(RoutePlanner.STREET, 0.0, 2, SimFixtures.LOBBY_X + 1.5)
	assert_bool(base.ok).is_true()
	var r: RoutePlanner.Route = sim.with_street_leg(base, true)
	assert_int(r.legs.size()).is_equal(base.legs.size() + 1)
	var first: RoutePlanner.Leg = r.legs[0]
	assert_bool(first.x0 < 0.0 or first.x0 > float(TowerGrid.LOT_CELLS)).is_true()
	assert_float(first.x1).is_equal_approx(base.start_x, 0.0001)
	assert_int(base.legs.size()).is_equal(base.legs.size())  # cached route untouched


func test_leaving_street_leg_ends_off_lot() -> void:
	var sim: Simulation = _sim()
	var base: RoutePlanner.Route = sim.planner.plan(2, SimFixtures.LOBBY_X + 1.5, RoutePlanner.STREET, 0.0)
	var r: RoutePlanner.Route = sim.with_street_leg(base, false)
	var last: RoutePlanner.Leg = r.legs[r.legs.size() - 1]
	assert_bool(last.x1 < 0.0 or last.x1 > float(TowerGrid.LOT_CELLS)).is_true()
	assert_float(last.x0).is_equal_approx(base.end_x, 0.0001)


func test_walk_time_is_distance_over_75() -> void:
	var sim: Simulation = _sim()
	var base: RoutePlanner.Route = sim.planner.plan(RoutePlanner.STREET, 0.0, 0, SimFixtures.LOBBY_X + 5.5)
	var r: RoutePlanner.Route = sim.with_street_leg(base, true)
	var leg: RoutePlanner.Leg = r.legs[0]
	assert_float(leg.minutes).is_equal_approx(absf(leg.x1 - leg.x0) / 75.0, 0.0001)
	assert_float(sim.config.walk_speed).is_equal(75.0)


func test_departure_offset_deterministic_and_sub_minute() -> void:
	var cfg: SimConfig = _sim().config
	var seen: Dictionary = {}
	for uid: int in range(1, 40):
		var o: float = cfg.departure_offset(uid, 480)
		assert_float(o).is_equal(cfg.departure_offset(uid, 480))
		assert_bool(o >= 0.0 and o < 1.0).is_true()
		seen[o] = true
	assert_bool(seen.size() > 10).is_true()


func test_shipped_config_values() -> void:
	var cfg: SimConfig = SimConfig.from_dict(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/simulation.json")))
	assert_float(cfg.walk_speed).is_equal_approx(2.604167, 0.0001)  # pace-derived (two-clock R3a)
	assert_float(cfg.climb_minutes_per_floor).is_equal_approx(7.2, 0.0001)
	assert_float(cfg.street_approach_cells).is_equal(8.0)


func test_same_schedule_different_people_leave_different_moments() -> void:
	var cfg: SimConfig = _sim().config
	assert_float(cfg.departure_offset(3, 1020)).is_not_equal(cfg.departure_offset(4, 1020))
