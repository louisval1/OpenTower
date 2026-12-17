class_name SkyFixtures
extends RefCounted
## Towers with sky lobbies and chained lift zones for the M5 tier III tests (spec m5-tier3-facilities 3.1, 3.3).

const RUN_X: int = 12  ## Sky lobby runs cover x 12..31 (20 cells).
const RUN_W: int = 20
const ZONE_X: Array[int] = [12, 20, 28, 36]  ## Shaft x per zone: zone i serves floors 15*i .. 15*(i+1).


## Config with `max_lift_legs` and `transfer_bias_min` overridden.
static func config(legs: int = 3, bias: float = 0.5) -> SimConfig:
	var d: Dictionary = SimFixtures.config_dict()
	(d["lifts"] as Dictionary)["max_lift_legs"] = legs
	(d["lifts"] as Dictionary)["transfer_bias_min"] = bias
	return SimConfig.from_dict(d)


## Tier 3 tower with slab on floors 1..top.
static func tower(top: int, funds: int = SimFixtures.START_FUNDS) -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(top, funds)
	m.tier = 3
	return m


static func run_cells(floor_index: int, x: int = RUN_X, width: int = RUN_W) -> Array[Vector2i]:
	return TowerFixtures.row(x, floor_index, width)


## Builds sky lobby runs on floors 15, 30, ... up to `top` (ASSERTS on failure).
static func add_sky_lobbies(m: TowerModel, top: int) -> void:
	for f: int in range(15, top + 1, 15):
		assert(m.place_sky_run("sky_lobby", run_cells(f)) == TowerModel.Result.OK)


## Places the local shaft of zone `zone` (floors 15*zone .. 15*zone+15).
static func add_zone_shaft(m: TowerModel, zone: int) -> int:
	assert(m.place_shaft("lift", Vector2i(ZONE_X[zone], 15 * zone), 16) == TowerModel.Result.OK)
	return m.placement_at(Vector2i(ZONE_X[zone], 15 * zone)).uid
