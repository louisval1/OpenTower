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
const DEFAULT_MAX_PLANTS: int = 24  ## per utility, core plant included (config `util_max_plants`)
const FALLBACK_PLANTS_PER_SHAFT: int = 2  ## used only when the data lacks a riser or plant capacity


## Plants of `utility` one shaft can carry: floor(cap_riser / plant_cap), both read from data (min 1).
static func plants_per_shaft(s: BalanceSession, utility: String) -> int:
	var def: FacilityDef = s.model.catalog.get_def(PLANT_DEF.get(utility, ""))
	var riser: int = int(s.model.lines.config.cap_riser.get(utility, 0))
	if def == null or not def.sim.has("plant_cap") or riser <= 0 or int(def.sim["plant_cap"]) <= 0:
		return FALLBACK_PLANTS_PER_SHAFT
	return maxi(1, riser / int(def.sim["plant_cap"]))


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
		if s.util_blocked.has(x):
			continue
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
			var aff: bool = s._afford(cost)
			var slab: bool = aff and s.ensure_slab(f, x, def.width)
			var res: int = m.place_shaft(SHAFT, cells[0], 1) if slab else -1
			if res == TowerModel.Result.TOO_TALL:  # a Utility Shaft stack tops out at floors_max: continue in an upper shaft
				if _has_base(s, x):
					# Every base stack gets its own upper stack, so rooms above the cap draw from a riser near them
					# instead of overflowing through one branch tie row (cap_branch per row) to a single upper stack.
					if s.util_uppers.has(x):
						break
					if _build_upper(s, x, ytop, top, utils):
						s.util_uppers[x] = true
						break
				else:
					if _upper_reaches(s, top):
						break
					if _build_upper(s, x, ytop, top, utils):
						break
				all_ok = false
				break
			if res != TowerModel.Result.OK:
				if slab and m.placement_at(cells[0]) != null:  # refused by a room that stays: do not retry every sweep
					s.util_blocked[x] = true
				if OS.get_environment("BALANCE_UTIL_DEBUG") != "":
					print("[dbg] extend_riser x=", x, " f=", f, " afford=", aff, " slab=", slab, " place=", res, " occ=", m.placement_at(cells[0]).def_id, " occ2=", m.placement_at(Vector2i(x + 1, f)), " cost=", cost, " funds=", m.funds)
				all_ok = false
				break
			for u: String in utils:
				if m.add_line_cells(u, LineNetwork.RISER, cells) != 1:
					all_ok = false
					break
			if not all_ok:
				break
	return all_ok


## True when some shaft already carries risers up to floor `top`.
static func _upper_reaches(s: BalanceSession, top: int) -> bool:
	for u: String in s.model.lines.config.utilities:
		for r: Vector2i in s.model.lines.cells(u, LineNetwork.RISER):
			if r.y >= top:
				return true
	return false


## The lower shaft at x is at the Utility Shaft height cap (floors_max). Builds an upper shaft from a tie floor j (a few
## floors below x's riser top) to `top` in a free 2-wide column, draws its risers and one branch run on floor j from x to
## the new column per utility, so the solver joins both stacks (riser and branch cells meet in taps). All-or-nothing on
## the price; true when the upper stack stands and is tied. A refused step is retried on the next call.
static func _build_upper(s: BalanceSession, x: int, ytop: int, top: int, utils: Array[String]) -> bool:
	var m: TowerModel = s.model
	var cfg: UtilityConfig = m.lines.config
	var def: FacilityDef = m.catalog.get_def(SHAFT)
	var have: Array[int] = shaft_xs(s)
	for back: int in [25, 20, 15, 10, 5, 3, 0]:
		var j: int = ytop - back
		if j < 0:
			break
		var cols: Array[int] = []
		for c: int in util_cols(s) + upper_cols(s):
			if not have.has(c) and not cols.has(c):
				cols.append(c)
		for c: int in range(0, TowerGrid.LOT_CELLS - 1):
			if not cols.has(c) and not have.has(c) and not _in_lane(s, c):
				cols.append(c)
		cols.sort_custom(func(a: int, b: int) -> bool: return absi(a - x) < absi(b - x) or (absi(a - x) == absi(b - x) and a < b))
		for c: int in cols:
			if absi(c - x) > 45 or not _span_clear(m, c, j, top):
				continue
			var run: Array[Vector2i] = []
			for xx: int in range(mini(x, c), maxi(x, c) + 1):
				run.append(Vector2i(xx, j))
			var valid: bool = true
			for u: String in utils:
				for cell: Vector2i in run:
					if not m.lines.has_cell(u, LineNetwork.BRANCH, cell):
						var r: int = m.check_line(u, LineNetwork.BRANCH, cell)
						if r != TowerModel.Result.OK and r != TowerModel.Result.NO_FUNDS:
							valid = false
							break
				if not valid:
					break
			if not valid:
				continue
			var n: int = top - j + 1
			var cost: int = n * (def.cost + m.catalog.get_def("floor").cost * def.width)
			for u: String in utils:
				cost += n * cfg.cell_cost(u, LineNetwork.RISER) + run.size() * cfg.cell_cost(u, LineNetwork.BRANCH)
			if not s._afford(cost):
				return false
			for f: int in range(j, top + 1):
				if not s.ensure_slab(f, c, def.width):
					return false
			if m.place_shaft(SHAFT, Vector2i(c, j), n) != TowerModel.Result.OK:
				return false
			var rc: Array[Vector2i] = []
			for f: int in range(j, top + 1):
				rc.append(Vector2i(c, f))
			for u: String in utils:
				m.add_line_cells(u, LineNetwork.RISER, rc)
				var fresh: Array[Vector2i] = []
				for cell: Vector2i in run:
					if not m.lines.has_cell(u, LineNetwork.BRANCH, cell):
						fresh.append(cell)
				if not fresh.is_empty():
					m.add_line_cells(u, LineNetwork.BRANCH, fresh)
			if OS.get_environment("BALANCE_UTIL_DEBUG") != "":
				print("[dbg] upper shaft x=", c, " floors ", j, "..", top, " tied to x=", x, " cost=", cost)
			return true
	return false


## Ties every upper stack (shaft with no basement column) to every lower stack by one branch row per utility on a
## floor both stacks carry risers on, so the solver can overflow upper-stack rooms to any lower stack's plants. A pair
## is tied once (`util_ties`); an unaffordable or refused tie is retried on the next call.
static func tie_upper_stacks(s: BalanceSession) -> void:
	var m: TowerModel = s.model
	var cfg: UtilityConfig = m.lines.config
	var xs: Array[int] = shaft_xs(s)
	for u: int in xs:
		if _has_base(s, u):
			continue
		for l: int in xs:
			if not _has_base(s, l) or s.util_ties.has(str(u, "_", l)):
				continue
			var lo: int = 1 << 30
			var hi_u: int = -(1 << 30)
			var hi_l: int = -(1 << 30)
			for ut: String in cfg.utilities:
				for r: Vector2i in m.lines.cells(ut, LineNetwork.RISER):
					if r.x == u:
						lo = mini(lo, r.y)
						hi_u = maxi(hi_u, r.y)
					elif r.x == l:
						hi_l = maxi(hi_l, r.y)
			var hi: int = mini(hi_u, hi_l)
			if hi < lo:
				continue
			var rows: int = 0
			var next_ok: int = hi
			for f: int in range(hi, maxi(lo, hi - 30) - 1, -1):
				if f > next_ok:
					continue
				var run: Array[Vector2i] = []
				for xx: int in range(mini(u, l), maxi(u, l) + 1):
					run.append(Vector2i(xx, f))
				var utils: Array[String] = []
				for ut: String in cfg.utilities:
					if m.lines.has_cell(ut, LineNetwork.RISER, Vector2i(u, f)) and m.lines.has_cell(ut, LineNetwork.RISER, Vector2i(l, f)):
						utils.append(ut)
				if utils.is_empty():
					continue
				var valid: bool = true
				var cost: int = 0
				for ut: String in utils:
					for cell: Vector2i in run:
						if m.lines.has_cell(ut, LineNetwork.BRANCH, cell):
							continue
						cost += cfg.cell_cost(ut, LineNetwork.BRANCH)
						var r: int = m.check_line(ut, LineNetwork.BRANCH, cell)
						if r != TowerModel.Result.OK and r != TowerModel.Result.NO_FUNDS:
							valid = false
							break
					if not valid:
						break
				if not valid:
					continue
				if not s._afford(cost):
					return
				for ut: String in utils:
					var fresh: Array[Vector2i] = []
					for cell: Vector2i in run:
						if not m.lines.has_cell(ut, LineNetwork.BRANCH, cell):
							fresh.append(cell)
					if not fresh.is_empty():
						m.add_line_cells(ut, LineNetwork.BRANCH, fresh)
				rows += 1
				next_ok = f - 4  # up to 6 tie rows, 4 floors apart
				if rows >= 6:
					break
			if rows > 0:
				s.util_ties[str(u, "_", l)] = true


## True when columns c and c+1 are free of rooms on every floor in [lo, hi] and no slab-less gap blocks them.
static func _span_clear(m: TowerModel, c: int, lo: int, hi: int) -> bool:
	for f: int in range(lo, hi + 1):
		if m.placement_at(Vector2i(c, f)) != null or m.placement_at(Vector2i(c + 1, f)) != null:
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
				var room: int = 0
				var known: bool = false
				for puid: int in _uids(plants[u]):
					var use: Dictionary = s.sim.utilities.plant_usage(puid)
					if not use.is_empty():
						known = true
						room = maxi(room, int(use["capacity"]) - int(use["load"]))
				if known and room < cfg.load_of(p.def_id, u):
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
	tie_upper_stacks(s)
	complete_expansions(s)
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
static func step_expansion(s: BalanceSession, extra: Dictionary = {}) -> void:
	var m: TowerModel = s.model
	if not m.lines.config.enforce or m.catalog.get_def(SHAFT) == null:
		return
	if s.util_pending.is_empty():
		var reg: Dictionary = registry(s)
		if reg.is_empty():
			return
		for u: String in m.lines.config.utilities:
			if not _wants_plant(s, u, extra) or _plant_count(s, u) >= int(s.cfg.get("util_max_plants", DEFAULT_MAX_PLANTS)):
				continue
			var cx: int = 0
			var shed: Array[TowerModel.Placement] = shed_rooms(s, u)
			for pl: TowerModel.Placement in shed:
				cx += pl.cell.x
			cx = cx / shed.size() if not shed.is_empty() else -1
			var x: int = _shaft_lacking(s, u, cx if cx >= 0 else 60)
			if x < 0:
				x = _shaft_with_room(s, u, cx if cx >= 0 else 60)
			if x < 0:
				x = _pick_shaft_x(s, cx)
			if x < 0:
				continue
			s.util_pending = {"utility": u, "x": x, "plant": 0, "floor": BASEMENT}
			break
		if s.util_pending.is_empty():
			return
	var u2: String = String(s.util_pending["utility"])
	var sx: int = int(s.util_pending["x"])
	if not _build_shaft(s, sx):
		if m.placement_at(Vector2i(sx, BASEMENT)) != null:
			_note_fail(s)  # occupied basement: not a funds problem, never going to work
		if OS.get_environment("BALANCE_UTIL_DEBUG") != "":
			var _p: TowerModel.Placement = m.placement_at(Vector2i(sx, BASEMENT))
			print("[dbg] shaft build fails x=", sx, " at -1: ", _p.def_id if _p != null else "none", " cell=", _p.cell if _p != null else "-", " funds=", m.funds, " ok=", s._afford(100000))
		return
	var reg2: Dictionary = registry(s)
	if not reg2.has(sx):
		reg2[sx] = {}
	if not _fill_risers(s, u2, sx):
		return
	if int(s.util_pending["plant"]) == 0:
		var plan: Dictionary = _plan_plant(s, u2, sx)
		if plan.is_empty():
			_note_fail(s)
			return
		var pf: int = int(plan["floor"])
		if not _extend_down(s, sx, pf) or not _fill_risers(s, u2, sx):
			return
		var uid: int = _build_plant(s, u2, plan)
		if uid == 0:
			return
		s.util_pending["plant"] = uid
		s.util_pending["floor"] = pf
	if not _build_trunk(s, u2, sx, int(s.util_pending["plant"])):
		return
	var dd: Dictionary = reg2[sx] as Dictionary
	var lst: Array[int] = _uids(dd[u2]) if dd.has(u2) else ([] as Array[int])
	lst.append(int(s.util_pending["plant"]))
	dd[u2] = lst
	s.util_pending = {}
	s.util_expansions += 1


## True when rooms of `utility` are SHED, or a plant of it is loaded past `util_expand_frac` (default 0.7) of its
## capacity: the bot expands before rooms are shed, as a player watching the plant meter would.
static func _wants_plant(s: BalanceSession, utility: String, extra: Dictionary = {}) -> bool:
	if not shed_rooms(s, utility).is_empty():
		return true
	var frac: float = float(s.cfg.get("util_expand_frac", 0.6))
	var cap: int = total_capacity(s, utility)
	if cap > 0 and float(projected_demand(s, utility) + int(extra.get(utility, 0))) > frac * float(cap):
		return true
	for pl: TowerModel.Placement in s.model.placements():
		if pl.def_id != PLANT_DEF.get(utility, ""):
			continue
		var use: Dictionary = s.sim.utilities.plant_usage(pl.uid)
		if not use.is_empty() and float(use["load"]) >= frac * float(use["capacity"]):
			return true
	return false


## Sum of `utility` loads of every placed room, served or not, including rooms placed since the last solve.
static func projected_demand(s: BalanceSession, utility: String) -> int:
	var n: int = 0
	var loads: Dictionary = s.model.lines.config.loads
	for pl: TowerModel.Placement in s.model.placements():
		if loads.has(pl.def_id):
			n += int((loads[pl.def_id] as Dictionary).get(utility, 0))
	return n


## Total plant capacity of `utility` (all built plants).
static func total_capacity(s: BalanceSession, utility: String) -> int:
	var n: int = 0
	var def: FacilityDef = s.model.catalog.get_def(PLANT_DEF.get(utility, ""))
	if def == null:
		return 0
	return _plant_count(s, utility) * int(def.sim.get("plant_cap", 0))


## Runs expansions (shaft base, risers, plant, trunk) back to back in one call, up to 3 plants, stopping at the first
## step that cannot finish (funds or refusal).
static func complete_expansions(s: BalanceSession, extra: Dictionary = {}) -> void:
	for _i: int in 3:
		var before: int = s.util_expansions
		step_expansion(s, extra)
		if s.util_expansions == before:
			return


## Called before a room with utility loads is placed: when the projected demand incl. the new room passes the expand
## fraction, expansion runs first so the plant exists before the room does.
static func ensure_headroom(s: BalanceSession, def_id: String) -> void:
	if not s.model.lines.config.enforce or not s.model.lines.config.loads.has(def_id):
		return
	var extra: Dictionary = {}
	for u: String in s.model.lines.config.utilities:
		extra[u] = int((s.model.lines.config.loads[def_id] as Dictionary).get(u, 0))
	complete_expansions(s, extra)


## Reserved utility shaft columns (config `util_cols`, left x of a 2-wide column kept free of rooms on every floor).
static func util_cols(s: BalanceSession) -> Array[int]:
	var out: Array[int] = []
	for c: Variant in (s.cfg.get("util_cols", []) as Array):
		out.append(int(c))
	return out


## Reserved upper-stack columns (config `upper_cols`), kept free of rooms from floor `upper_from` up.
static func upper_cols(s: BalanceSession) -> Array[int]:
	var out: Array[int] = []
	for c: Variant in (s.cfg.get("upper_cols", []) as Array):
		out.append(int(c))
	return out


static func _plant_count(s: BalanceSession, utility: String) -> int:
	var n: int = 0
	for pl: TowerModel.Placement in s.model.placements():
		if pl.def_id == PLANT_DEF.get(utility, ""):
			n += 1
	return n


## Plant uids of a registry value (a single uid or an array of uids).
static func _uids(v: Variant) -> Array[int]:
	var out: Array[int] = []
	if v is Array:
		for e: Variant in (v as Array):
			out.append(int(e))
	else:
		out.append(int(v))
	return out


## Shaft x (nearest `cx`) that carries fewer than plants_per_shaft() plants of `utility` (at least one); -1 if none.
## True when the shaft at x stands in the basement (floor -1), i.e. a plant can join it. Upper stacks do not.
static func _has_base(s: BalanceSession, x: int) -> bool:
	var pl: TowerModel.Placement = s.model.placement_at(Vector2i(x, BASEMENT))
	return pl != null and pl.def_id == SHAFT  # another room in the basement cell is not a shaft base


## Counts a refused expansion step on the pending target; after 3 the target x is blacklisted and the pending cleared,
## so `_pick_shaft_x` runs again instead of retrying the same column forever.
static func _note_fail(s: BalanceSession) -> void:
	if s.util_pending.is_empty():
		return
	s.util_pending["fails"] = int(s.util_pending.get("fails", 0)) + 1
	if int(s.util_pending["fails"]) >= 3:
		var bx: int = int(s.util_pending["x"])
		if not s.util_bad_x.has(bx):
			s.util_bad_x.append(bx)
		s.util_pending = {}


static func _shaft_with_room(s: BalanceSession, utility: String, cx: int) -> int:
	var best: int = -1
	var reg: Dictionary = registry(s)
	for x: int in shaft_xs(s):
		if not _has_base(s, x):
			continue  # an upper stack has no basement column: no plant can ever join it
		var d: Dictionary = reg.get(x, {}) as Dictionary
		if not d.has(utility) or _uids(d[utility]).size() >= plants_per_shaft(s, utility):
			continue
		if best < 0 or absi(x - cx) < absi(best - cx):
			best = x
	return best


## Existing shaft (not the one a pending build uses) that has no plant of `utility` yet, nearest to `cx`; -1 if none.
static func _shaft_lacking(s: BalanceSession, utility: String, cx: int) -> int:
	var best: int = -1
	var reg: Dictionary = registry(s)
	for x: int in shaft_xs(s):
		if not _has_base(s, x) or s.util_bad_x.has(x) or (reg.get(x, {}) as Dictionary).has(utility):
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
		if have.has(c) or s.util_bad_x.has(c):
			continue
		if m.placement_at(Vector2i(c, BASEMENT)) != null or m.placement_at(Vector2i(c + 1, BASEMENT)) != null:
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
		var clear: bool = not s.util_bad_x.has(x)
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
	if int(s.cfg.get("h_max_sky", 0)) > 0:  # express columns (built from the sky lobby step on) with a 1-cell margin
		for ex: int in s.express_xs():
			lanes.append([ex - 1, ex + int(s.cfg.get("express_w", 6)) + 1])
	var br: Dictionary = s.cfg.get("build_reserve", {}) as Dictionary
	for rid: Variant in br.keys():  # unbuilt tier-room reserves (clinic, recycling plant): no utility shaft through them
		var r: Dictionary = s.reserved_slot(str(rid))
		if not r.is_empty():
			lanes.append([int(r["x"]), int(r["x"]) + int(r["w"])])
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
		if m.is_riser_column(Vector2i(x, BASEMENT)) or m.placement_at(Vector2i(x, BASEMENT)).def_id == SHAFT:
			return true
		_note_fail(s)  # basement cell held by something else: count it so the column is dropped, not retried forever
		return false
	var def: FacilityDef = m.catalog.get_def(SHAFT)
	var top: int = maxi(m.top_floor(), 0)
	var n: int = top - BASEMENT + 1
	var cost: int = n * (def.cost + m.catalog.get_def("floor").cost * def.width)
	if not s._afford(cost):
		return false
	for f: int in range(BASEMENT, top + 1):
		if not s.ensure_slab(f, x, def.width):
			_note_fail(s)
			return false
	if m.place_shaft(SHAFT, Vector2i(x, BASEMENT), n) != TowerModel.Result.OK:
		_note_fail(s)
		return false
	return true


## Draws `utility` risers on every floor of the shaft at x that lacks one; true when complete.
static func _fill_risers(s: BalanceSession, utility: String, x: int) -> bool:
	var m: TowerModel = s.model
	var cells: Array[Vector2i] = []
	for f: int in range(TowerGrid.MIN_FLOOR, m.top_floor() + 1):
		var c := Vector2i(x, f)
		if m.is_riser_column(c) and not m.lines.has_cell(utility, LineNetwork.RISER, c):
			cells.append(c)
	if cells.is_empty():
		return true
	if not s._afford(cells.size() * m.lines.config.cell_cost(utility, LineNetwork.RISER)):
		return false
	return m.add_line_cells(utility, LineNetwork.RISER, cells) == cells.size()


## Extends the shaft at x downward to floor `f` (slab, then one shaft cell per floor); true when it stands there.
static func _extend_down(s: BalanceSession, x: int, f: int) -> bool:
	var m: TowerModel = s.model
	var def: FacilityDef = m.catalog.get_def(SHAFT)
	for g: int in range(BASEMENT - 1, f - 1, -1):
		if m.placement_at(Vector2i(x, g)) != null:
			if m.is_riser_column(Vector2i(x, g)):
				continue
			return false
		if not s._afford(def.cost + m.catalog.get_def("floor").cost * def.width):
			return false
		if not s.ensure_slab(g, x, def.width) or m.place_shaft(SHAFT, Vector2i(x, g), 1) != TowerModel.Result.OK:
			return false
	return true


## Cheapest plant site for `utility` near the shaft at x: floor -1 first, then deeper basements. Returns
## {"x0", "floor"} or {} when no free run exists on any basement floor.
static func _plan_plant(s: BalanceSession, utility: String, x: int) -> Dictionary:
	var m: TowerModel = s.model
	var def: FacilityDef = m.catalog.get_def(PLANT_DEF.get(utility, ""))
	if def == null:
		return {}
	var deepest: int = maxi(TowerGrid.MIN_FLOOR, m.lowest_build_floor())
	var best: Dictionary = {}
	var best_score: int = 1 << 30
	for f: int in range(BASEMENT, deepest - 1, -1):
		if f < BASEMENT and not _column_clear(m, x, f):
			continue  # the shaft cannot reach this floor
		for x0: int in range(0, TowerGrid.LOT_CELLS - def.width + 1):
			var free: bool = true
			for xx: int in range(x0, x0 + def.width):
				if m.placement_at(Vector2i(xx, f)) != null:
					free = false
					break
			if not free:
				continue
			if _hub_reserved(s, x0, def.width, f):
				continue  # keep the future Transit Hub box free of plants
			for c: int in util_cols(s):  # keep reserved shaft columns free for later shafts
				if c + 2 > x0 and c < x0 + def.width and c != x:
					free = false
			if not free:
				continue
			var d: int = x - (x0 + def.width - 1) if x0 + def.width - 1 < x else (x0 - (x + 1) if x0 > x + 1 else 0)
			var score: int = d + 6 * (BASEMENT - f)
			if score < best_score:
				best_score = score
				best = {"x0": x0, "floor": f}
	if OS.get_environment("BALANCE_UTIL_DEBUG") != "":
		print("[dbg] plan ", utility, " shaft x=", x, " -> ", best, " deepest=", deepest)
		if best.is_empty():
			for f: int in range(BASEMENT, BASEMENT - 4, -1):
				var row: String = ""
				for xx: int in range(0, 120, 2):
					row += "#" if m.placement_at(Vector2i(xx, f)) != null else "."
				print("[dbg]   f", f, " clear=", _column_clear(m, x, f), " ", row)
	return best


## True while the Transit Hub is not built (tier III on) and cells x0..x0+w-1 on floor f fall in its box.
static func _hub_reserved(s: BalanceSession, x0: int, w: int, f: int) -> bool:
	if s.model.tier < 3 or s.count("transit_hub") > 0:
		return false
	var hdef: FacilityDef = s.model.catalog.get_def("transit_hub")
	if hdef == null:
		return false
	var hx: int = int(s.cfg.get("hub_x", 6))
	var top: int = s.model.endgame.hub_top_floor
	return x0 < hx + hdef.width and x0 + w > hx and f <= top and f > top - hdef.floors_tall


## Drops a bulldozed plant's uid from the registry so its shaft counts as lacking that utility and a plant is rebuilt.
static func forget_plant(s: BalanceSession, uid: int) -> void:
	for x: Variant in s.util_plants.keys():
		var d: Dictionary = s.util_plants[x] as Dictionary
		for u: Variant in d.keys():
			var left: Array = _uids(d[u]).filter(func(v: int) -> bool: return v != uid)
			if left.is_empty():
				d.erase(u)
			elif left.size() == 1:
				d[u] = left[0]
			else:
				d[u] = left


## True when the shaft column at x is free (or already a shaft) on every floor from -2 down to `f`.
static func _column_clear(m: TowerModel, x: int, f: int) -> bool:
	for g: int in range(BASEMENT - 1, f - 1, -1):
		for xx: int in range(x, x + 2):
			var p: TowerModel.Placement = m.placement_at(Vector2i(xx, g))
			if p != null and not (m.is_riser_column(Vector2i(x, g)) and m.placement_at(Vector2i(x, g)) == p):
				return false
	return true


## Slabs on every basement floor from -1 down to `f` across [x0, x0 + w): each deeper slab needs the one above it.
static func _slabs_down(s: BalanceSession, x0: int, w: int, f: int) -> bool:
	for g: int in range(BASEMENT, f - 1, -1):
		if not s.ensure_slab(g, x0, w):
			return false
	return true


## Places the planned plant (slabs from -1 down first); returns its uid or 0.
static func _build_plant(s: BalanceSession, utility: String, plan: Dictionary) -> int:
	var m: TowerModel = s.model
	var def: FacilityDef = m.catalog.get_def(PLANT_DEF.get(utility, ""))
	var f: int = int(plan["floor"])
	var best: int = int(plan["x0"])
	if def == null or not s._afford(def.cost * 2 + m.catalog.get_def("floor").cost * def.width * (BASEMENT - f + 1)):
		return 0
	if not _slabs_down(s, best, def.width, f):
		return 0
	if m.place(def.id, Vector2i(best, f)) != TowerModel.Result.OK:
		return 0
	var p: TowerModel.Placement = m.placement_at(Vector2i(best, f))
	return p.uid if p != null else 0


## Branch run on the plant's floor from its edge facing the shaft to the shaft's riser column; true when complete.
static func _build_trunk(s: BalanceSession, utility: String, x: int, plant_uid: int) -> bool:
	var m: TowerModel = s.model
	var p: TowerModel.Placement = null
	for pl: TowerModel.Placement in m.placements():
		if pl.uid == plant_uid:
			p = pl
			break
	if p == null:
		return false
	var f: int = p.cell.y
	var last: int = p.cell.x + p.width - 1
	var from_x: int = last if last < x else x
	var to_x: int = x if last < x else p.cell.x
	var run: Array[Vector2i] = []
	for xx: int in range(from_x, to_x + 1):
		var c := Vector2i(xx, f)
		if not m.lines.has_cell(utility, LineNetwork.BRANCH, c):
			run.append(c)
	if run.is_empty():
		return true
	if not s._afford(run.size() * m.lines.config.cell_cost(utility, LineNetwork.BRANCH) \
			+ run.size() * m.catalog.get_def("floor").cost * (BASEMENT - f + 1)):
		return false
	if not _slabs_down(s, from_x, to_x - from_x + 1, f):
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
	print("[dbg] pending=", s.util_pending, " reg=", registry(s), " plants=", _plant_count(s, "power"), "/", _plant_count(s, "water")); print("[dbg] q=", q, " top=", top, " risers(top by util+x)=", riser_top_by_x, " funds=", m.funds)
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
