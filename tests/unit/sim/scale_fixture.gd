class_name ScaleFixture
extends RefCounted
## Test helper (M7 A5): deterministic 100-floor, ~3.9k-person tower (shipping density: condo = 3), prebuilt in one stage (not placed by a
## player). Slab on floors 1-100, condos on both sides, three lift columns (two locals plus an express)
## and sky lobbies every 25 floors. Funds and tier are preset like the M5 session fixture.

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const PRESTIGE_PATH: String = "res://assets/data/prestige_tiers.json"
const TOP: int = 100
const LOT: int = 120
const SKY_FLOORS: Array[int] = [25, 50, 75]
const SKY_X: int = 56
const SKY_W: int = 20
const LEFT_XS: Array[int] = [0, 8, 16, 24, 32, 40, 48]
const RIGHT_XS: Array[int] = [70, 78, 86, 94, 102, 110]
## Local shafts: [x, bottom, top, cars].
const LOCALS: Array[Array] = [[56, 0, 25, 8], [66, 25, 50, 8], [56, 50, 75, 8], [66, 75, 100, 8]]
const EXPRESS_X: int = 60


static func row(x0: int, x1: int, f: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x: int in range(x0, x1 + 1):
		cells.append(Vector2i(x, f))
	return cells


## Builds the tower in `model` and returns the number of placement errors (0 expected).
static func build(model: TowerModel, sim: Simulation) -> int:
	var bad: int = 0
	model.funds = 2000000000
	model.tier = 3
	sim.tier_state.current = 3
	model.place_many("lobby", row(0, LOT - 1, 0))
	for f: int in range(1, TOP + 1):
		if model.place_many("floor", row(0, LOT - 1, f)) != LOT:
			bad += 1
	for f2: int in SKY_FLOORS:
		if model.place_sky_run("sky_lobby", row(SKY_X, SKY_X + SKY_W - 1, f2)) != TowerModel.Result.OK:
			bad += 1
	if model.place_shaft("express_lift", Vector2i(EXPRESS_X, 0), 76) != TowerModel.Result.OK:
		bad += 1
		print("FIXTURE express failed")
	else:
		model.set_shaft_cars(model.placement_at(Vector2i(EXPRESS_X, 0)).uid, 8)
	for lc: Array in LOCALS:
		var bottom: int = lc[1] as int
		if model.place_shaft("lift", Vector2i(lc[0] as int, bottom), (lc[2] as int) - bottom + 1) != TowerModel.Result.OK:
			bad += 1
		else:
			model.set_shaft_cars(model.placement_at(Vector2i(lc[0] as int, bottom)).uid, lc[3] as int)
	for f3: int in range(1, TOP + 1):
		for x: int in LEFT_XS:
			if model.place("condo", Vector2i(x, f3)) != TowerModel.Result.OK:
				bad += 1
		for x2: int in RIGHT_XS:
			if f3 in SKY_FLOORS and x2 < SKY_X + SKY_W:
				continue
			if model.place("condo", Vector2i(x2, f3)) != TowerModel.Result.OK:
				bad += 1
	model.tier = 3
	return bad


## Builds the tower and runs the first tenant check so the residents move in. Returns the simulation.
static func make_populated() -> Simulation:
	var model := TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	var sim := Simulation.new(model, SimConfig.load_from_file(SIM_PATH), PrestigeConfig.load_from_file(PRESTIGE_PATH))
	build(model, sim)
	var guard: int = 0
	while sim.population() < 10000 and guard < 3 * sim.config.minutes_per_day:
		sim.step_minute()
		guard += 1
	return sim
