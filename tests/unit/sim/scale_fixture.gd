class_name ScaleFixture
extends RefCounted
## Test helper (M7 A5): deterministic 100-floor, 10k+ person tower, prebuilt in one stage (not placed by a
## player). Slab on floors 1-100, condos on both sides, three lift columns (two locals plus an express)
## and sky lobbies every 25 floors. Funds and tier are preset like the M5 session fixture.

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const PRESTIGE_PATH: String = "res://assets/data/prestige_tiers.json"
const TOP: int = 100
const LOT: int = 120
const SKY_FLOORS: Array[int] = [30, 60, 90]
const SKY_W: int = 8
## The lot is 120 cells wide. Two 10-cell cores side by side in the middle (x48-67): each is a 6-wide express over
## the sky lobbies plus a 4-wide local; stacked shafts at one x merge (30 floors max), so core A carries locals for
## zones 0 and 2 and core B for zones 1 and 3 (the cores share the 20-wide sky lobby run). That leaves 100 cells:
## 12 condos (96 cells) per floor, 9,600 residents, and any floor is at most two lift legs from the street.
const CORE_XS: Array[int] = [48, 58]
const CONDO_XS: Array[int] = [0, 8, 16, 24, 32, 40, 68, 76, 84, 92, 100, 108]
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
		var sky: Array[Vector2i] = row(48, 67, f2)
		var sr: int = model.place_sky_run("sky_lobby", sky)
		if sr != TowerModel.Result.OK:
			bad += 1
			print("FIXBAD sky ", f2, " ", sr)
	for ci: int in range(CORE_XS.size()):
		var cx: int = CORE_XS[ci]
		if model.place_shaft("express_lift", Vector2i(cx, 0), 100) != TowerModel.Result.OK:
			bad += 1
			print("FIXBAD express ", cx)
		else:
			model.set_shaft_cars(model.placement_at(Vector2i(cx, 0)).uid, 8)
		for zone: int in range(ci, 4, 2):
			var zf: int = 30 if zone < 3 else 11
			if model.place_shaft("lift", Vector2i(cx + 6, zone * 30), zf) != TowerModel.Result.OK:
				bad += 1
				print("FIXBAD local ", cx, " ", zone)
			else:
				model.set_shaft_cars(model.placement_at(Vector2i(cx + 6, zone * 30)).uid, 8)
	for f3: int in range(1, TOP + 1):
		for x: int in CONDO_XS:
			if model.place("condo", Vector2i(x, f3)) != TowerModel.Result.OK:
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
