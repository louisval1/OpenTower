class_name SimFixtures
extends RefCounted
## Factory helpers for simulation tests: a small catalog with "sim" objects and the default
## simulation config as a dictionary (mirrors assets/data/simulation.json, no file I/O).

const LOBBY_X: int = 10
const LOBBY_W: int = 30
const START_FUNDS: int = 5000000
const OFFICE_W: int = 4
const APARTMENT_W: int = 4
const BAR_W: int = 6
const STAIRS_W: int = 3
const STAIRS_EVEN_X: int = 12  ## anchor 13.5
const STAIRS_ODD_X: int = 15  ## anchor 16.5


static func catalog_dict(funds: int = START_FUNDS, stackable_stairs: bool = true) -> Dictionary:
	return {
		"rules": {"start_funds": funds, "refund_ratio": 0.5,
				"start_lobby_x": LOBBY_X, "start_lobby_width": LOBBY_W},
		"tabs": [{"id": "structure", "name": "Structure"}],
		"facilities": [
			{"id": "lobby", "kind": "structure", "tab": "structure", "cost": 300, "floors": "ground"},
			{"id": "floor", "kind": "structure", "tab": "structure", "cost": 150, "floors": "any"},
			{"id": "sky_lobby", "kind": "structure", "tab": "structure", "tier": 3, "cost": 400, "floors": "sky",
					"sim": {"upkeep_per_cell_per_quarter": 2}},
			{"id": "office", "kind": "facility", "tab": "structure", "width": OFFICE_W, "cost": 18000,
					"floors": "above", "sim": {"role": "office_worker", "occupants": 6,
					"rent_per_quarter": 5000, "upkeep_per_quarter": 600}},
			{"id": "apartment", "kind": "facility", "tab": "structure", "width": APARTMENT_W, "cost": 30000,
					"floors": "above", "sim": {"role": "resident", "occupants": 2,
					"sale_price": 42000, "upkeep_per_quarter": 300}},
			{"id": "snack_bar", "kind": "facility", "tab": "structure", "width": BAR_W, "cost": 12000,
					"floors": "any", "sim": {"seats": 12, "price_per_visit": 30, "upkeep_per_quarter": 400}},
			{"id": "stairs", "kind": "facility", "tab": "structure", "width": STAIRS_W, "floors_tall": 2, "stackable": stackable_stairs, "floors_max": 100,
					"cost": 5000, "floors": "any", "sim": {"upkeep_per_quarter": 100}},
			{"id": "lift", "kind": "shaft", "tab": "structure", "width": 4, "floors_min": 2,
					"floors_max": 30, "cost": 2500, "floors": "any", "sim": {"cars_min": 1, "cars_max": 8,
					"car_cost": 8000, "upkeep_per_floor_per_quarter": 15, "upkeep_per_car_per_quarter": 150}},
			{"id": "express_lift", "kind": "shaft", "tab": "structure", "tier": 3, "width": 6, "floors_min": 15,
					"floors_max": 100, "cost": 4000, "floors": "any", "sim": {"cars_min": 1, "cars_max": 8,
					"car_cost": 14000, "speed_mult": 3.0, "car_capacity": 16, "default_depart_wait_s": 10,
					"stop_floor_kind": ["lobby", "sky_lobby"], "upkeep_per_floor_per_quarter": 20,
					"upkeep_per_car_per_quarter": 250}},
			{"id": "escalator", "kind": "facility", "tab": "structure", "width": 6, "floors_tall": 2,
					"cost": 20000, "floors": "any", "sim": {"upkeep_per_quarter": 500}},
			{"id": "kiosk", "kind": "facility", "tab": "structure", "width": 2, "cost": 100, "floors": "any"},
		],
	}


static func config_dict() -> Dictionary:
	return {
		"time": {"real_seconds_per_day": 120, "minutes_per_day": 1440, "days_per_quarter": 4,
				"weekend_day_index": 3, "start_minute_of_day": 360, "speeds": [0, 1, 3, 4, 10],
				"max_steps_per_frame": 240},
		"movement": {"walk_speed": 1.0, "climb_minutes_per_floor": 3.0, "stairs_max_floors": 4,
				"stairs_capacity": 6, "queue_giveup_minutes": 30,
				"band_height_frac": 0.11, "lane_count": 3},
		"stress": {"wait_rate": 1.5, "long_rate": 0.4, "trip_comfort": 25, "crowd_rate": 0.8,
				"crowd_comfort": 6, "crowd_bucket_cells": 8, "unreachable_stress": 60,
				"home_recovery_per_hour": 3.0, "idle_decay_per_hour": 0.5,
				"lunch_relief": 12, "no_lunch_stress": 5, "tint_uneasy": 30, "tint_angry": 60},
		"evaluation": {"w_stress": 0.6, "w_service": 0.4, "green_min": 65, "amber_min": 40,
				"min_samples": 2, "red_quarters_to_leave": 2, "relet_days": 4},
		"lifts": {
			"step_seconds": 5, "floor_steps": 1, "door_steps": 1, "board_per_step": 2, "alight_per_step": 3,
			"car_capacity": 10, "default_depart_wait_s": 10, "peak_depart_wait_s": 20, "stop_prob": 0.5,
			"max_lift_legs": 2, "route_alternatives": 2, "lift_giveup_minutes": 30,
			"stress": {"lift_wait_rate": 2.0, "ride_rate": 0.3, "car_comfort": 0.75, "ride_crowd_mult": 1.0},
			"overlay": {"bin_minutes": 5, "bins": 12, "wait_s": [30, 60, 120], "queue_draw_max": 12},
			"blocks": [
				{"id": "weekday_morning", "day": "weekday", "from": 360, "to": 600, "mode": "up_peak", "peak": true},
				{"id": "weekday_midday", "day": "weekday", "from": 600, "to": 960, "mode": "normal"},
				{"id": "weekday_evening", "day": "weekday", "from": 960, "to": 1140, "mode": "down_peak", "peak": true},
				{"id": "weekday_night", "day": "weekday", "from": 1140, "to": 360, "mode": "normal"},
				{"id": "weekend", "day": "weekend", "from": 0, "to": 1440, "mode": "normal"}
			]
		},
		"schedules": {
			"rng_seed": 20261217, "tenant_check_minute": 360, "move_in_min_minutes": 10, "move_in_max_minutes": 30,
			"move_in_check_minutes": 1, "lunch_minutes": 30, "seat_wait_max": 15,
			"office_worker": {
				"weekday": [{"event": "arrive", "base": 480, "span": 60},
						{"event": "lunch", "base": 720, "span": 60},
						{"event": "leave", "base": 1020, "span": 60}],
				"weekend": []},
			"resident": {
				"weekday": [{"event": "go_out", "base": 450, "span": 90},
						{"event": "come_home", "base": 1080, "span": 180}],
				"weekend": [{"event": "go_out", "base": 600, "span": 240},
						{"event": "come_home", "base": 1020, "span": 240}]},
		},
	}


static func make_config() -> SimConfig:
	return SimConfig.from_dict(config_dict())


static func make_model(funds: int = START_FUNDS, stackable_stairs: bool = true) -> TowerModel:
	return TowerModel.new(FacilityCatalog.from_dict(catalog_dict(funds, stackable_stairs)))


## Model with floors 1..top built over the whole lobby width.
## `stackable_stairs` false keeps stairs as fixed 2-floor pieces (what the legacy planner models).
static func make_tower(top: int, funds: int = START_FUNDS, stackable_stairs: bool = true) -> TowerModel:
	var m: TowerModel = make_model(funds, stackable_stairs)
	for f: int in range(1, top + 1):
		m.place_many("floor", TowerFixtures.row(LOBBY_X, f, LOBBY_W))
	return m


## Zigzag stairs chain linking floors 0..top (stairs at y = 0..top-1).
static func add_stairs_chain(m: TowerModel, top: int) -> void:
	for y: int in range(top):
		var x: int = STAIRS_EVEN_X if y % 2 == 0 else STAIRS_ODD_X
		assert(m.place("stairs", Vector2i(x, y)) == TowerModel.Result.OK)


static func make_sim(m: TowerModel, config_override: Dictionary = {}) -> Simulation:
	var d: Dictionary = config_dict()
	for section: String in config_override:
		(d[section] as Dictionary).merge(config_override[section] as Dictionary, true)
	return UtilityOff.apply(Simulation.new(m, SimConfig.from_dict(d)))


## Steps `minutes` whole minutes.
static func run(sim: Simulation, minutes: int) -> void:
	for i: int in range(minutes):
		sim.step_minute()


## Steps until the clock reads (day, minute_of_day).
static func run_to(sim: Simulation, day: int, minute_of_day: int) -> void:
	var target: int = day * sim.config.minutes_per_day + minute_of_day
	while sim.clock.minute < target:
		sim.step_minute()
