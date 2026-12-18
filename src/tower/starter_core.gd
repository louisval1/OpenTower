class_name StarterCore
extends RefCounted
## Starter core for a NEW game or the tutorial tower: free Power Station and Water Pumphouse on floor -1, a free
## Utility Shaft with power and water risers from floor -1 up to `starter_riser_floors`, and the branch cells
## linking each plant to the shaft base. The player draws only the branches on the room floors.
## Implements: design/utilities/01-systems.md s12 (D7a), docs/architecture/adr-0001-line-network.md (starter core).
## Never call it for a loaded save. Does nothing unless utilities.enforce and utilities.starter_core are on.
## Funds, construction totals and the undo history are left as if nothing was built (refund 0).

const PLANT_POWER: String = "power_station"
const PLANT_WATER: String = "water_pumphouse"
const SHAFT: String = "utility_shaft"
const BASEMENT: int = -1
const CHANNEL_FUNDS: int = 1000000000


## True for the def ids the core builds (the tutorial's pristine check tolerates them).
static func is_core_def(def_id: String) -> bool:
	return def_id == PLANT_POWER or def_id == PLANT_WATER or def_id == SHAFT


## Builds the core; returns true when it placed anything. Idempotent: a tower that already has a plant or
## shaft of the core is left alone. Layout from the start lobby run: power plant, Utility Shaft, water plant.
static func apply(model: TowerModel, cfg: UtilityConfig) -> bool:
	if model == null or cfg == null or not cfg.enforce or not cfg.starter_core:
		return false
	var power: FacilityDef = model.catalog.get_def(PLANT_POWER)
	var water: FacilityDef = model.catalog.get_def(PLANT_WATER)
	var shaft: FacilityDef = model.catalog.get_def(SHAFT)
	if power == null or water == null or shaft == null:
		return false
	for pl: TowerModel.Placement in model.placements():
		if is_core_def(pl.def_id):
			return false
	var x0: int = model.catalog.start_lobby_x
	var sx: int = x0 + power.width
	var wx: int = sx + shaft.width
	var x_end: int = wx + water.width  # exclusive
	if x_end > x0 + model.catalog.start_lobby_width:
		return false  # the lot run is too narrow for the core
	var floors: int = clampi(cfg.starter_riser_floors, 1, shaft.floors_max - 2) + 2  # floors -1..N
	var funds: int = model.funds
	var spent: int = model.construction_spent
	var refunded: int = model.construction_refunded
	model.funds = funds + CHANNEL_FUNDS
	var floor_cells: Array[Vector2i] = []
	for x: int in range(x0, x_end):
		floor_cells.append(Vector2i(x, BASEMENT))
	model.place_many("floor", floor_cells)
	var ok: bool = model.place(PLANT_POWER, Vector2i(x0, BASEMENT)) == TowerModel.Result.OK
	ok = ok and model.place(PLANT_WATER, Vector2i(wx, BASEMENT)) == TowerModel.Result.OK
	for f: int in range(1, floors + BASEMENT):  # slab under the shaft on each floor it climbs (shafts need a floor)
		model.place_many("floor", [Vector2i(sx, f), Vector2i(sx + 1, f)] as Array[Vector2i])
	ok = ok and model.place_shaft(SHAFT, Vector2i(sx, BASEMENT), floors) == TowerModel.Result.OK
	if ok:
		var risers: Array[Vector2i] = []
		for f: int in range(BASEMENT, BASEMENT + floors):
			risers.append(Vector2i(sx, f))
		model.add_line_cells("power", LineNetwork.RISER, risers)
		model.add_line_cells("water", LineNetwork.RISER, risers)
		model.add_line_cells("power", LineNetwork.BRANCH, _run(x0 + power.width - 1, sx))
		model.add_line_cells("water", LineNetwork.BRANCH, _run(sx, wx))
	model.funds = funds
	model.construction_spent = spent
	model.construction_refunded = refunded
	model.clear_undo_history()
	return ok


static func _run(x_from: int, x_to: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in range(x_from, x_to + 1):
		out.append(Vector2i(x, BASEMENT))
	return out
