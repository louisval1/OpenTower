class_name BalanceUtilities
extends RefCounted
## Minimal utility handling of the balance bot: keeps the Utility Shaft and its risers up to the top built floor, and
## draws power/water branches from the riser to each room, using only TowerModel's validated API (check_line,
## add_line_cells, place_shaft) and UtilityConfig prices. Nothing is bypassed: a refused or unaffordable step is
## skipped and retried on the next call. Spends obey the session's reserve rule. No-op unless utilities.enforce is on.
## Expansion: when rooms are SHED (plant or trunk capacity exhausted) the bot builds one more plant of that utility
## (Power Station / Water Pumphouse, floor -1), a second Utility Shaft clear of rooms, its risers and the trunk run from
## plant to shaft base, one step per day (see `step_expansion`). New rooms then pick the riser whose plant has headroom.

const SHAFT: String = "utility_shaft"
const PLANT_DEF: Dictionary = {"power": "power_station", "water": "water_pumphouse"}
const BASEMENT: int = -1
const DEFAULT_MAX_PLANTS: int = 3  ## per utility, core plant included (config `util_max_plants`)


## Top floor the core's risers reach, and the shaft's left column x; Vector2i(-1, -1) when there is no riser.
static func riser_top(s: BalanceSession) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for r: Vector2i in s.model.lines.cells("power", LineNetwork.RISER):
		if best.x < 0 or r.y > best.y:
			best = r
	return best


## Sorted x of every Utility Shaft that carries at least one riser.
static func shaft_xs(s: BalanceSession) -> Array[int]:
	var seen: Dictionary = {}
	for u: String in s.model.lines.config.utilities:
		for r: Vector2i in s.model.lines.cells(u, LineNetwork.RISER):
			seen[r.x] = true
	var out: Array[int] = []
	for x: Variant in seen:
		out.append(int(x))
	out.sort()
	return out


## Shaft x -> {utility: plant uid}. Filled lazily with the starter core (first shaft, first plant of each utility).
## Shafts absent from the registry (no starter core) are treated as served by an unknown plant.
static func registry(s: BalanceSession) -> Dictionary:
	if s.util_plants.is_empty():
		var xs: Array[int] = shaft_xs(s)
		if not xs.is_empty():
			var reg: Dictionary = {}
			for u: String in s.model.lines.config.utilities:
				for pl: TowerModel.Placement in s.model.placements():
					if pl.def_id == PLANT_DEF.get(u, ""):
						reg[u] = pl.uid
						break
			s.util_plants[xs[0]] = reg
	return s.util_plants


## Extends every shaft and its risers floor by floor up to `top` (built floors only). Stops at the first floor that is
## unaffordable under the reserve rule or refused by the model. Returns true when `top` is reached everywhere.
static func extend_riser(s: BalanceSession, top: int) -> bool:
	var m: TowerModel = s.model
	var cfg: UtilityConfig = m.lines.config
	if not cfg.enforce:
		return true
	var def: FacilityDef = m.catalog.get_def(SHAFT)
	if def == null:
		return true
	var all_ok: bool = true
	for x: int in shaft_xs(s):
		var utils: Array[String] = []
		var ytop: int = -(1 << 30)
		for u: String in cfg.utilities:
			for r: Vector2i in m.lines.cells(u, LineNetwork.RISER):
				if r.x == x:
					ytop = maxi(ytop, r.y)
					if not utils.has(u):
						utils.append(u)
		for f: int in range(ytop + 1, top + 1):
			var cost: int = def.cost
			var cells: Array[Vector2i] = [Vector2i(x, f)]
			for u: String in utils:
				cost += cfg.cell_cost(u, LineNetwork.RISER)
			if m.structure_at(cells[0]) == "":
				cost += m.catalog.get_def("floor").cost * def.width
			if not s._afford(cost) or not s.ensure_slab(f, x, def.width) \
					or m.place_shaft(SHAFT, cells[0], 1) != TowerModel.Result.OK:
				all_ok = false
				break
			for u: String in utils:
				if m.add_line_cells(u, LineNetwork.RISER, cells) != 1:
					all_ok = false
					break
			if not all_ok:
				break
	return all_ok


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
		var best_full: int = 2
		var reg: Dictionary = registry(s)
		for r: Vector2i in m.lines.cells(u, LineNetwork.RISER):  # sorted by floor, then x
			if r.y < p.cell.y or r.y >= p.cell.y + p.floors_tall:
				continue
			var full: int = 0  # 0 = its plant has headroom (or unknown), 1 = full
			if reg.has(r.x):
				var plants: Dictionary = reg[r.x] as Dictionary
				if not plants.has(u):
					continue  # a shaft whose plant of this utility is not built yet
				var use: Dictionary = s.sim.utilities.plant_usage(int(plants[u]))
				if not use.is_empty() and int(use["capacity"]) - int(use["load"]) < cfg.load_of(p.def_id, u):
					full = 1
			var d: int = p.cell.x - r.x if r.x < p.cell.x else (r.x - x1 if r.x > x1 else 0)
			if full < best_full or (full == best_full and d < best_d):
				best_full = full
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


## Daily sweep: risers up to the top built floor, one expansion step when rooms are shed, then branches for every
## room with loads (idempotent; rooms already wired cost nothing). Covers rooms the tier I auto-branch could not reach
## and every room from tier II.
static func sweep(s: BalanceSession) -> void:
	if not s.model.lines.config.enforce:
		return
	extend_riser(s, s.model.top_floor())
	step_expansion(s)
	for pl: TowerModel.Placement in s.model.placements():
		if s.model.lines.config.loads.has(pl.def_id) and not s.sim.utilities.is_served(pl.uid):
			connect_room(s, pl.cell)


## Rooms with a load of `utility` whose last solve state is SHED (the plant or a trunk/branch edge is full).
static func shed_rooms(s: BalanceSession, utility: String) -> Array[TowerModel.Placement]:
	var out: Array[TowerModel.Placement] = []
	for pl: TowerModel.Placement in s.model.placements():
		if s.sim.utilities.draws(pl.uid, utility) and s.sim.utilities.state(pl.uid, utility) == UtilityService.SHED:
			out.append(pl)
	return out


## One expansion step per call. Continues the pending expansion, else starts one for the first utility with SHED rooms
## and fewer than `util_max_plants` plants. Every step goes through the TowerModel API; a refused or unaffordable step
## is retried on the next call. Counts `util_expansions` when plant, shaft, risers and trunk are all in place.
static func step_expansion(s: BalanceSession) -> void:
	var m: TowerModel = s.model
	if not m.lines.config.enforce or m.catalog.get_def(SHAFT) == null:
		return
	if s.util_pending.is_empty():
		var reg: Dictionary = registry(s)
		if reg.is_empty():
			return
		for u: String in m.lines.config.utilities:
			if not _wants_plant(s, u) or _plant_count(s, u) >= int(s.cfg.get("util_max_plants", DEFAULT_MAX_PLANTS)):
				continue
			var cx: int = 0
			var shed: Array[TowerModel.Placement] = shed_rooms(s, u)
			for pl: TowerModel.Placement in shed:
				cx += pl.cell.x
			cx = cx / shed.size() if not shed.is_empty() else -1
			var x: int = _shaft_lacking(s, u, cx if cx >= 0 else 60)
			if x < 0:
				x = _pick_shaft_x(s, cx)
			if x < 0:
				continue
			s.util_pending = {"utility": u, "x": x, "plant": 0}
			break
		if s.util_pending.is_empty():
			return
	var u2: String = String(s.util_pending["utility"])
	var sx: int = int(s.util_pending["x"])
	if not _build_shaft(s, sx):
		return
	var reg2: Dictionary = registry(s)
	if not reg2.has(sx):
		reg2[sx] = {}
	if not _fill_risers(s, u2, sx):
		return
	if int(s.util_pending["plant"]) == 0:
		var uid: int = _build_plant(s, u2, sx)
		if uid == 0:
			return
		s.util_pending["plant"] = uid
	if not _build_trunk(s, u2, sx, int(s.util_pending["plant"])):
		return
	(reg2[sx] as Dictionary)[u2] = int(s.util_pending["plant"])
	s.util_pending = {}
	s.util_expansions += 1


## True when rooms of `utility` are SHED, or a plant of it is loaded past `util_expand_frac` (default 0.7) of its
## capacity: the bot expands before rooms are shed, as a player watching the plant meter would.
static func _wants_plant(s: BalanceSession, utility: String) -> bool:
	if not shed_rooms(s, utility).is_empty():
		return true
	var frac: float = float(s.cfg.get("util_expand_frac", 0.7))
	for pl: TowerModel.Placement in s.model.placements():
		if pl.def_id != PLANT_DEF.get(utility, ""):
			continue
		var use: Dictionary = s.sim.utilities.plant_usage(pl.uid)
		if not use.is_empty() and float(use["load"]) >= frac * float(use["capacity"]):
			return true
	return false


## Reserved utility shaft columns (config `util_cols`, left x of a 2-wide column kept free of rooms on every floor).
static func util_cols(s: BalanceSession) -> Array[int]:
	var out: Array[int] = []
	for c: Variant in (s.cfg.get("util_cols", []) as Array):
		out.append(int(c))
	return out


static func _plant_count(s: BalanceSession, utility: String) -> int:
	var n: int = 0
	for pl: TowerModel.Placement in s.model.placements():
		if pl.def_id == PLANT_DEF.get(utility, ""):
			n += 1
	return n


## Existing shaft (not the one a pending build uses) that has no plant of `utility` yet, nearest to `cx`; -1 if none.
static func _shaft_lacking(s: BalanceSession, utility: String, cx: int) -> int:
	var best: int = -1
	var reg: Dictionary = registry(s)
	for x: int in shaft_xs(s):
		if (reg.get(x, {}) as Dictionary).has(utility):
			continue
		if best < 0 or absi(x - cx) < absi(best - cx):
			best = x
	return best


## Left column of a clear 2-wide column from the basement to the top built floor, outside the bot's configured room
## gaps (above floor 0) and lift/stairs lanes where possible; nearest to `cx`. -1 when none.
static func _pick_shaft_x(s: BalanceSession, cx: int) -> int:
	var m: TowerModel = s.model
	var top: int = m.top_floor()
	var best: int = -1
	var best_key: int = 1 << 40
	var have: Array[int] = shaft_xs(s)
	var best_gain: int = 0
	for c: int in util_cols(s):  # reserved columns: pick the one that brings the most load closest to a riser
		if have.has(c):
			continue
		var gain: int = 0
		for pl: TowerModel.Placement in m.placements():
			if not m.lines.config.loads.has(pl.def_id):
				continue
			var dn: int = 1 << 20
			for hx: int in have:
				dn = mini(dn, absi(hx - pl.cell.x))
			var dc: int = absi(c - pl.cell.x)
			if dc < dn:
				gain += (dn - dc) * m.lines.config.load_of(pl.def_id, "power")
		if gain > best_gain:
			best_gain = gain
			best = c
	if best >= 0:
		return best
	for x: int in range(0, TowerGrid.LOT_CELLS - 1):
		var clear: bool = true
		for f: int in range(BASEMENT, top + 1):
			if m.placement_at(Vector2i(x, f)) != null or m.placement_at(Vector2i(x + 1, f)) != null:
				clear = false
				break
		if not clear or _in_lane(s, x):
			continue
		var pen: int = 1000 if _in_gap(s, x) else 0
		var key: int = pen + absi(x - cx)
		if key < best_key:
			best_key = key
			best = x
	return best


static func _in_lane(s: BalanceSession, x: int) -> bool:
	var lanes: Array = []
	for lx: Variant in (s.cfg.get("shaft_xs", []) as Array):
		lanes.append([int(lx) - 1, int(lx) + 6])
	for lx: Variant in (s.cfg.get("stairs_xs", []) as Array):
		lanes.append([int(lx) - 1, int(lx) + 7])
	if s.cfg.has("service_lift_x"):
		lanes.append([int(s.cfg["service_lift_x"]) - 1, int(s.cfg["service_lift_x"]) + 5])
	for l: Variant in lanes:
		if x + 2 > int((l as Array)[0]) and x < int((l as Array)[1]):
			return true
	return false


static func _in_gap(s: BalanceSession, x: int) -> bool:
	for g: Variant in (s.cfg["gaps"] as Array):
		var gx: int = int((g as Array)[0])
		var gw: int = int((g as Array)[1])
		if x + 2 > gx and x < gx + gw:
			return true
	return false


## Builds the shaft column x from the basement to the top built floor (slabs first); true when it stands.
static func _build_shaft(s: BalanceSession, x: int) -> bool:
	var m: TowerModel = s.model
	if m.placement_at(Vector2i(x, BASEMENT)) != null:
		return m.is_riser_column(Vector2i(x, BASEMENT)) or m.placement_at(Vector2i(x, BASEMENT)).def_id == SHAFT
	var def: FacilityDef = m.catalog.get_def(SHAFT)
	var top: int = maxi(m.top_floor(), 0)
	var n: int = top - BASEMENT + 1
	var cost: int = n * (def.cost + m.catalog.get_def("floor").cost * def.width)
	if not s._afford(cost):
		return false
	for f: int in range(BASEMENT, top + 1):
		if not s.ensure_slab(f, x, def.width):
			return false
	return m.place_shaft(SHAFT, Vector2i(x, BASEMENT), n) == TowerModel.Result.OK


## Draws `utility` risers on every floor of the shaft at x that lacks one; true when complete.
static func _fill_risers(s: BalanceSession, utility: String, x: int) -> bool:
	var m: TowerModel = s.model
	var cells: Array[Vector2i] = []
	for f: int in range(BASEMENT, m.top_floor() + 1):
		var c := Vector2i(x, f)
		if m.is_riser_column(c) and not m.lines.has_cell(utility, LineNetwork.RISER, c):
			cells.append(c)
	if cells.is_empty():
		return true
	if not s._afford(cells.size() * m.lines.config.cell_cost(utility, LineNetwork.RISER)):
		return false
	return m.add_line_cells(utility, LineNetwork.RISER, cells) == cells.size()


## Places a plant of `utility` on the basement as close to the shaft at x as a free run allows; returns its uid or 0.
static func _build_plant(s: BalanceSession, utility: String, x: int) -> int:
	var m: TowerModel = s.model
	var def: FacilityDef = m.catalog.get_def(PLANT_DEF.get(utility, ""))
	if def == null:
		return 0
	var best: int = -1
	var best_d: int = 1 << 30
	for x0: int in range(0, TowerGrid.LOT_CELLS - def.width + 1):
		var free: bool = true
		for xx: int in range(x0, x0 + def.width):
			if m.placement_at(Vector2i(xx, BASEMENT)) != null:
				free = false
				break
		if not free:
			continue
		var d: int = x - (x0 + def.width - 1) if x0 + def.width - 1 < x else x0 - (x + 1)
		if d < best_d:
			best_d = d
			best = x0
	if best < 0 or not s._afford(def.cost + m.catalog.get_def("floor").cost * def.width):
		return 0
	if not s.ensure_slab(BASEMENT, best, def.width):
		return 0
	if m.place(def.id, Vector2i(best, BASEMENT)) != TowerModel.Result.OK:
		return 0
	var p: TowerModel.Placement = m.placement_at(Vector2i(best, BASEMENT))
	return p.uid if p != null else 0


## Branch run on the basement from the plant's edge facing the shaft to the shaft's riser column; true when complete.
static func _build_trunk(s: BalanceSession, utility: String, x: int, plant_uid: int) -> bool:
	var m: TowerModel = s.model
	var p: TowerModel.Placement = null
	for pl: TowerModel.Placement in m.placements():
		if pl.uid == plant_uid:
			p = pl
			break
	if p == null:
		return false
	var last: int = p.cell.x + p.width - 1
	var from_x: int = last if last < x else x
	var to_x: int = x if last < x else p.cell.x
	var run: Array[Vector2i] = []
	for xx: int in range(from_x, to_x + 1):
		var c := Vector2i(xx, BASEMENT)
		if not m.lines.has_cell(utility, LineNetwork.BRANCH, c):
			run.append(c)
	if run.is_empty():
		return true
	if not s._afford(run.size() * m.lines.config.cell_cost(utility, LineNetwork.BRANCH) \
			+ run.size() * m.catalog.get_def("floor").cost):
		return false
	if not s.ensure_slab(BASEMENT, from_x, to_x - from_x + 1):
		return false
	for c: Vector2i in run:
		if m.check_line(utility, LineNetwork.BRANCH, c) != TowerModel.Result.OK:
			return false
	return m.add_line_cells(utility, LineNetwork.BRANCH, run) == run.size()


## Rooms with loads that the last utility solve does not serve (column `util_unserved`).
static func unserved(s: BalanceSession) -> int:
	var n: int = 0
	for pl: TowerModel.Placement in s.model.placements():
		if s.model.lines.config.loads.has(pl.def_id) and not s.sim.utilities.is_served(pl.uid):
			n += 1
	return n


## Debug dump (env BALANCE_UTIL_DEBUG): per unserved room its floor, utility state and nearby line cells.
static func debug_dump(s: BalanceSession, q: int) -> void:
	var m: TowerModel = s.model
	var rows: Dictionary = {}
	var top: int = m.top_floor()
	var riser_top_by_x: Dictionary = {}
	for u: String in m.lines.config.utilities:
		for r: Vector2i in m.lines.cells(u, LineNetwork.RISER):
			riser_top_by_x[str(u, r.x)] = maxi(int(riser_top_by_x.get(str(u, r.x), -99)), r.y)
	print("[dbg] q=", q, " top=", top, " risers(top by util+x)=", riser_top_by_x, " funds=", m.funds)
	for u: String in m.lines.config.utilities:
		for pl: TowerModel.Placement in m.placements():
			if pl.def_id == PLANT_DEF.get(u, ""):
				print("[dbg] plant ", u, " uid=", pl.uid, " x=", pl.cell.x, " usage=", s.sim.utilities.plant_usage(pl.uid))
	var n: int = 0
	for pl: TowerModel.Placement in m.placements():
		if not m.lines.config.loads.has(pl.def_id) or s.sim.utilities.is_served(pl.uid):
			continue
		for u: String in m.lines.config.utilities:
			if not s.sim.utilities.draws(pl.uid, u):
				continue
			var st: int = s.sim.utilities.state(pl.uid, u)
			if st >= UtilityService.STRAINED:
				continue
			var has_branch: bool = false
			for x: int in range(pl.cell.x - 1, pl.cell.x + pl.width + 1):
				if m.lines.has_cell(u, LineNetwork.BRANCH, Vector2i(x, pl.cell.y)):
					has_branch = true
			var key: String = str("st=", st, " ", u, " branch_adj=", has_branch, " riser_on_floor=", _riser_on(m, u, pl.cell.y))
			rows[key] = int(rows.get(key, 0)) + 1
			if n < 3:
				var bx: int = -1
				for r: Vector2i in m.lines.cells(u, LineNetwork.RISER):
					if r.y == pl.cell.y:
						var full: bool = false
						var reg: Dictionary = registry(s)
						var info: String = str(" riser x=", r.x, " reg=", reg.get(r.x, "none"))
						var bad: String = ""
						var x0: int = mini(r.x, pl.cell.x)
						var x1: int = maxi(r.x, pl.cell.x + pl.width - 1)
						for xx: int in range(x0, x1 + 1):
							var cr: int = m.check_line(u, LineNetwork.BRANCH, Vector2i(xx, pl.cell.y))
							if cr != TowerModel.Result.OK and not m.lines.has_cell(u, LineNetwork.BRANCH, Vector2i(xx, pl.cell.y)):
								bad += str(" ", xx, ":", cr)
						print("[dbg]   ", info, " blocked cells:", bad.substr(0, 200), " afford1000=", s._afford(1000), " reserve=", s.reserve_cash())
			if n < 12:
				print("[dbg] ", pl.def_id, " floor=", pl.cell.y, " x=", pl.cell.x, " ", key)
				n += 1
	print("[dbg] summary ", rows)


static func _riser_on(m: TowerModel, u: String, f: int) -> bool:
	for r: Vector2i in m.lines.cells(u, LineNetwork.RISER):
		if r.y == f:
			return true
	return false
