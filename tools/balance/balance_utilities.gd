class_name BalanceUtilities
extends RefCounted
## Minimal utility handling of the balance bot: keeps the Utility Shaft and its risers up to the top built floor, and
## draws power/water branches from the riser to each room, using only TowerModel's validated API (check_line,
## add_line_cells, place_shaft) and UtilityConfig prices. Nothing is bypassed: a refused or unaffordable step is
## skipped and retried on the next call. Spends obey the session's reserve rule. No-op unless utilities.enforce is on.

const SHAFT: String = "utility_shaft"


## Top floor the core's risers reach, and the shaft's left column x; Vector2i(-1, -1) when there is no riser.
static func riser_top(s: BalanceSession) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for r: Vector2i in s.model.lines.cells("power", LineNetwork.RISER):
		if best.x < 0 or r.y > best.y:
			best = r
	return best


## Extends the shaft and both risers floor by floor up to `top` (built floors only). Stops at the first floor that is
## unaffordable under the reserve rule or refused by the model. Returns true when `top` is reached.
static func extend_riser(s: BalanceSession, top: int) -> bool:
	var m: TowerModel = s.model
	var cfg: UtilityConfig = m.lines.config
	if not cfg.enforce:
		return true
	var base: Vector2i = riser_top(s)
	var def: FacilityDef = m.catalog.get_def(SHAFT)
	if base.x < 0 or def == null:
		return true
	for f: int in range(base.y + 1, top + 1):
		var cost: int = def.cost
		var cells: Array[Vector2i] = [Vector2i(base.x, f)]
		for u: String in cfg.utilities:
			cost += cfg.cell_cost(u, LineNetwork.RISER)
		if m.structure_at(cells[0]) == "":
			cost += m.catalog.get_def("floor").cost * def.width
		if not s._afford(cost):
			return false
		if not s.ensure_slab(f, base.x, def.width):
			return false
		if m.place_shaft(SHAFT, cells[0], 1) != TowerModel.Result.OK:
			return false
		for u: String in cfg.utilities:
			if m.add_line_cells(u, LineNetwork.RISER, cells) != 1:
				return false
	return true


## Draws, for each utility the room at `cell` loads, the branch run from its edge to the nearest riser on one of its
## floors (ties: lowest floor, then lowest x). Existing cells are reused. All-or-nothing per utility on validity and on
## the reserve rule. Returns how many cells were drawn.
static func connect_room(s: BalanceSession, cell: Vector2i) -> int:
	var m: TowerModel = s.model
	var cfg: UtilityConfig = m.lines.config
	var p: TowerModel.Placement = m.placement_at(cell)
	if not cfg.enforce or p == null or not cfg.loads.has(p.def_id):
		return 0
	var drawn: int = 0
	var x1: int = p.cell.x + p.width - 1
	for u: String in cfg.utilities:
		if cfg.load_of(p.def_id, u) <= 0:
			continue
		var best: Vector2i = Vector2i(-1, -1)
		var best_d: int = 1 << 30
		for r: Vector2i in m.lines.cells(u, LineNetwork.RISER):  # sorted by floor, then x
			if r.y < p.cell.y or r.y >= p.cell.y + p.floors_tall:
				continue
			var d: int = p.cell.x - r.x if r.x < p.cell.x else (r.x - x1 if r.x > x1 else 0)
			if d < best_d:
				best_d = d
				best = r
		if best.x < 0 or (best.x >= p.cell.x and best.x <= x1):
			continue
		var run: Array[Vector2i] = []
		var from_x: int = best.x if best.x < p.cell.x else x1
		var to_x: int = p.cell.x if best.x < p.cell.x else best.x
		for x: int in range(mini(from_x, to_x), maxi(from_x, to_x) + 1):
			var c := Vector2i(x, best.y)
			if not m.lines.has_cell(u, LineNetwork.BRANCH, c):
				run.append(c)
		if run.is_empty():
			continue
		var valid: bool = true
		for c: Vector2i in run:
			var r: int = m.check_line(u, LineNetwork.BRANCH, c)
			if r != TowerModel.Result.OK and r != TowerModel.Result.NO_FUNDS:
				valid = false
				break
		if valid and s._afford(run.size() * cfg.cell_cost(u, LineNetwork.BRANCH)):
			drawn += m.add_line_cells(u, LineNetwork.BRANCH, run)
	return drawn


## Daily sweep: risers up to the top built floor, then branches for every room with loads (idempotent; rooms
## already wired cost nothing). Covers rooms the tier I auto-branch could not reach and every room from tier II.
static func sweep(s: BalanceSession) -> void:
	if not s.model.lines.config.enforce:
		return
	extend_riser(s, s.model.top_floor())
	for pl: TowerModel.Placement in s.model.placements():
		if s.model.lines.config.loads.has(pl.def_id) and not s.sim.utilities.is_served(pl.uid):
			connect_room(s, pl.cell)


## Rooms with loads that the last utility solve does not serve (column `util_unserved`).
static func unserved(s: BalanceSession) -> int:
	var n: int = 0
	for pl: TowerModel.Placement in s.model.placements():
		if s.model.lines.config.loads.has(pl.def_id) and not s.sim.utilities.is_served(pl.uid):
			n += 1
	return n
