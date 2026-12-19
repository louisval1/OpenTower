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
const LOW: int = -2  # the water pumphouse's floor (stacked under the power plant)
const CHANNEL_FUNDS: int = 1000000000


## True for the def ids the core builds (the tutorial's pristine check tolerates them).
static func is_core_def(def_id: String) -> bool:
	return def_id == PLANT_POWER or def_id == PLANT_WATER or def_id == SHAFT


## Builds the core; returns true when it placed anything. Idempotent: a tower that already has a plant or
## shaft of the core is left alone. Layout (left to right, ending at the lobby centre column): power plant, Utility Shaft, water plant.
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
	# Footprint: power plant and shaft on floor -1, water pumphouse stacked UNDER the power plant on floor -2, the
	# shaft running floors -2..N so both plants branch into its base. The core spans x_lo..x_lo+21 only, which leaves
	# the 30-wide, 3-floor Transit Hub (floors -1..-3) free anywhere in the rest of the 60-wide lobby run.
	var x0: int = model.catalog.start_lobby_x
	var sx: int = x0 + power.width
	var x_end: int = sx + shaft.width  # exclusive
	if x_end > x0 + model.catalog.start_lobby_width or water.width > power.width:
		return false  # the lot run is too narrow for the core
	var floors: int = clampi(cfg.starter_riser_floors, 1, shaft.floors_max - 3) + 3  # floors -2..N
	var funds: int = model.funds
	var spent: int = model.construction_spent
	var refunded: int = model.construction_refunded
	model.funds = funds + CHANNEL_FUNDS
	for f: int in [BASEMENT, LOW]:  # floor -1 first: each basement slab needs the one above it
		var floor_cells: Array[Vector2i] = []
		for x: int in range(x0, x_end):
			floor_cells.append(Vector2i(x, f))
		model.place_many("floor", floor_cells)
	var ok: bool = model.place(PLANT_POWER, Vector2i(x0, BASEMENT)) == TowerModel.Result.OK
	ok = ok and model.place(PLANT_WATER, Vector2i(x0, LOW)) == TowerModel.Result.OK
	for f: int in range(1, floors + LOW):  # slab under the shaft on each floor it climbs (shafts need a floor)
		model.place_many("floor", [Vector2i(sx, f), Vector2i(sx + 1, f)] as Array[Vector2i])
	ok = ok and model.place_shaft(SHAFT, Vector2i(sx, LOW), floors) == TowerModel.Result.OK
	if ok:
		var risers: Array[Vector2i] = []
		for f: int in range(LOW, LOW + floors):
			risers.append(Vector2i(sx, f))
		model.add_line_cells("power", LineNetwork.RISER, risers)
		model.add_line_cells("water", LineNetwork.RISER, risers)
		model.add_line_cells("power", LineNetwork.BRANCH, _run(x0 + power.width - 1, sx, BASEMENT))
		model.add_line_cells("water", LineNetwork.BRANCH, _run(x0 + water.width - 1, sx, LOW))
	model.funds = funds
	model.construction_spent = spent
	model.construction_refunded = refunded
	model.clear_undo_history()
	return ok


static func _run(x_from: int, x_to: int, floor_y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in range(x_from, x_to + 1):
		out.append(Vector2i(x, floor_y))
	return out
