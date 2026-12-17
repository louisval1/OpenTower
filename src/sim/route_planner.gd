class_name RoutePlanner
extends RefCounted
## Route planner over stairs and lifts. Routes are minimum trip-time paths (Dijkstra over stairs
## endpoints and lift stops) limited to `stairs_max_floors` floors of stairs and `max_lift_legs`
## lift rides per trip. A lift ride costs its FL1 planning estimate (W_est + R_est). Routes are
## cached until `TowerModel.version` changes. Lifts have no floor limit.
## Note: a ride is one edge per ordered stop pair (S^2 edges per shaft) so R_est(a, b) stays exact;
## the edges live in a static adjacency list built once per tower version.

const STREET: int = -1000  ## Pass as a floor to mean "the street" (entering or leaving the lobby).
const STAIRS_ID: String = "stairs"
const LOBBY_ID: String = "lobby"
const _INF: float = 1.0e30

## One movement leg of a route.
class Leg extends RefCounted:
	enum Kind { WALK, CLIMB, LIFT }
	var kind: Kind = Kind.WALK
	var floor_index: int = 0  ## Floor of the walk; start floor of a climb or ride.
	var floor_to: int = 0  ## Climb or ride target floor (equals floor_index for walks).
	var x0: float = 0.0
	var x1: float = 0.0
	var stairs_uid: int = 0
	var shaft_uid: int = 0  ## Lift legs: placement uid of the shaft.
	var minutes: float = 0.0  ## Base minutes without queueing (lift legs: FL1 wait + ride estimate).

	## Save data (JSON safe).
	func to_dict() -> Dictionary:
		return {"kind": int(kind), "floor": floor_index, "floor_to": floor_to, "x0": x0, "x1": x1,
				"stairs": stairs_uid, "shaft": shaft_uid, "minutes": minutes}

	## Builds a leg from `to_dict()` data; null when malformed.
	static func from_dict(d: Dictionary) -> Leg:
		if not StateIO.nums(d, ["kind", "floor", "floor_to", "x0", "x1", "stairs", "shaft", "minutes"]) \
				or int(d["kind"]) < 0 or int(d["kind"]) > int(Kind.LIFT):
			return null
		var l := Leg.new()
		l.kind = int(d["kind"]) as Kind
		l.floor_index = int(d["floor"])
		l.floor_to = int(d["floor_to"])
		l.x0 = float(d["x0"])
		l.x1 = float(d["x1"])
		l.stairs_uid = int(d["stairs"])
		l.shaft_uid = int(d["shaft"])
		l.minutes = float(d["minutes"])
		return l

## A complete route. `ok` is false when no route exists within the limits.
class Route extends RefCounted:
	var ok: bool = false
	var legs: Array[Leg] = []
	var distance_cells: float = 0.0
	var stair_floors: int = 0
	var lift_legs: int = 0
	var minutes: float = 0.0  ## F1 base minutes (walk + climb + lift estimates, no queueing).
	var start_floor: int = 0
	var start_x: float = 0.0
	var end_floor: int = 0
	var end_x: float = 0.0

	## Save data (JSON safe).
	func to_dict() -> Dictionary:
		var ls: Array = []
		for l: Leg in legs:
			ls.append(l.to_dict())
		return {"ok": ok, "legs": ls, "distance_cells": distance_cells, "stair_floors": stair_floors,
				"lift_legs": lift_legs, "minutes": minutes, "start_floor": start_floor, "start_x": start_x,
				"end_floor": end_floor, "end_x": end_x}

	## Builds a route from `to_dict()` data; null when malformed.
	static func from_dict(d: Dictionary) -> Route:
		if not StateIO.has_bool(d, "ok") or not StateIO.has_arr(d, "legs") or not StateIO.nums(d,
				["distance_cells", "stair_floors", "lift_legs", "minutes", "start_floor", "start_x",
				"end_floor", "end_x"]):
			return null
		var r := Route.new()
		for row: Variant in d["legs"]:
			if not (row is Dictionary):
				return null
			var l: Leg = Leg.from_dict(row as Dictionary)
			if l == null:
				return null
			r.legs.append(l)
		r.ok = bool(d["ok"])
		r.distance_cells = float(d["distance_cells"])
		r.stair_floors = int(d["stair_floors"])
		r.lift_legs = int(d["lift_legs"])
		r.minutes = float(d["minutes"])
		r.start_floor = int(d["start_floor"])
		r.start_x = float(d["start_x"])
		r.end_floor = int(d["end_floor"])
		r.end_x = float(d["end_x"])
		return r

var _model: TowerModel
var _cfg: SimConfig
var _lifts: LiftSystem
var _version: int = -1
var _cache: Dictionary = {}  ## String key -> Route
var _stairs: Array[TowerModel.Placement] = []
var _lobby_xs: Array[int] = []
var _static_ready: bool = false
var _sf: Array[int] = []  ## static nodes: floor
var _sx: Array[float] = []  ## anchor x
var _ss: Array[int] = []  ## stairs uid (0 none)
var _sl: Array[int] = []  ## shaft uid (0 none)
var _sst: Array[bool] = []  ## static node is a staff-only lift stop
var _sadj: Array = []  ## per static node: Array of [static index, minutes, stair floors, lift 0/1]


## `lifts` may be omitted; the planner then keeps its own LiftSystem view of the model.
func _init(model: TowerModel, config: SimConfig, lifts: LiftSystem = null) -> void:
	_model = model
	_cfg = config
	_lifts = lifts if lifts != null else LiftSystem.new(model, config)


## Anchor x of a placement (cell.x + width / 2).
static func anchor_x(p: TowerModel.Placement) -> float:
	return p.cell.x + p.width / 2.0


## Number of cached routes (0 right after the tower changed).
func cache_size() -> int:
	return _cache.size()


## Route between two points; either floor may be STREET. Cached per (from, to) until the tower changes.
## `staff` routes use stairs and staff-only shafts; everyone else uses stairs and public shafts.
func plan(from_floor: int, from_x: float, to_floor: int, to_x: float, staff: bool = false) -> Route:
	_refresh()
	var key: String = "%d|%.3f|%d|%.3f|%d" % [from_floor, from_x, to_floor, to_x, 1 if staff else 0]
	var cached: Route = _cache.get(key, null) as Route
	if cached != null:
		return cached
	var route: Route = _search(from_floor, from_x, to_floor, to_x, staff)
	_cache[key] = route
	return route


## Route from the street to a placement's anchor.
func plan_from_street(dest: TowerModel.Placement, staff: bool = false) -> Route:
	return plan(STREET, 0.0, dest.cell.y, anchor_x(dest), staff)


## True when the placement's anchor can be reached from the lobby within the limits.
func is_reachable_from_street(dest: TowerModel.Placement, staff: bool = false) -> bool:
	return plan_from_street(dest, staff).ok


## True when every cell between xa and xb on a floor has structure (no gap in the floor).
func walk_ok(floor_index: int, xa: float, xb: float) -> bool:
	for c: int in range(floori(minf(xa, xb)), floori(maxf(xa, xb)) + 1):
		if _model.structure_at(Vector2i(c, floor_index)) == "":
			return false
	return true


func _refresh() -> void:
	_lifts.sync()
	if _version == _model.version:
		return
	_version = _model.version
	_cache.clear()
	_stairs.clear()
	_lobby_xs.clear()
	_static_ready = false
	for p: TowerModel.Placement in _model.placements():
		if p.def_id == STAIRS_ID:
			_stairs.append(p)
	var xs: Array[int] = []
	var cells: Dictionary = _model.structure_cells()
	for cell: Vector2i in cells:
		if cell.y == 0 and cells[cell] == LOBBY_ID:
			xs.append(cell.x)
	xs.sort()
	_lobby_xs = xs


## x where a person steps in from the street to reach waypoint x on the ground floor, or NAN.
func _lobby_entry(wx: float) -> float:
	if _lobby_xs.is_empty():
		return NAN
	var wc: int = floori(wx)
	var best: int = _lobby_xs[0]
	for lx: int in _lobby_xs:
		if absi(lx - wc) < absi(best - wc):
			best = lx
	var entry: float = wx if best == wc else best + 0.5
	if not walk_ok(0, entry, wx):
		return NAN
	return entry


## Edge (minutes, distance, stair floors) between two nodes, minutes < 0 when none. Lift edges are
## handled by the static adjacency, never here.
func _edge(nf: Array[int], nx: Array[float], ns: Array[int], a: int, b: int) -> Vector3:
	var none := Vector3(-1.0, 0.0, 0.0)
	if ns[a] != 0 and ns[a] == ns[b]:
		return Vector3(_cfg.climb_minutes_per_floor, 0.0, 1.0) if nf[a] != nf[b] else none
	var street_a: bool = nf[a] == STREET
	var street_b: bool = nf[b] == STREET
	if street_a and street_b:
		return none
	if street_a or street_b:
		var other: int = b if street_a else a
		if nf[other] != 0:
			return none
		var entry: float = _lobby_entry(nx[other])
		if is_nan(entry):
			return none
		var dd: float = absf(nx[other] - entry)
		return Vector3(dd / _cfg.walk_speed, dd, 0.0)
	if nf[a] != nf[b] or not walk_ok(nf[a], nx[a], nx[b]):
		return none
	var d: float = absf(nx[a] - nx[b])
	return Vector3(d / _cfg.walk_speed, d, 0.0)


## Builds the static nodes (stairs ends, lift stops) and their adjacency once per tower version.
func _build_static() -> void:
	_static_ready = true
	_sf.clear()
	_sx.clear()
	_ss.clear()
	_sl.clear()
	_sst.clear()
	_sadj.clear()
	for sp: TowerModel.Placement in _stairs:
		var ax: float = anchor_x(sp)
		for f: int in [sp.cell.y, sp.cell.y + 1]:
			_sf.append(f)
			_sx.append(ax)
			_ss.append(sp.uid)
			_sl.append(0)
			_sst.append(false)
	var lmax: int = _cfg.lifts.max_lift_legs if _cfg.lifts.loaded else 0
	var lift_ranges: Array[Vector3i] = []  ## shaft uid, first node, count
	if lmax > 0:
		for uid: int in _lifts.shaft_uids():
			var sh: LiftShaft = _lifts.shaft(uid)
			if sh.living_cars() < 1 or sh.stops.size() < 2:
				continue
			var first: int = _sf.size()
			for f: int in sh.stops:
				_sf.append(f)
				_sx.append(sh.anchor_x)
				_ss.append(0)
				_sl.append(uid)
				_sst.append(sh.staff_only)
			lift_ranges.append(Vector3i(uid, first, sh.stops.size()))
	var n: int = _sf.size()
	for i: int in range(n):
		_sadj.append([])
	for a: int in range(n):
		for b: int in range(n):
			if a == b or _sl[a] != 0 or _sl[b] != 0:
				continue
			var e: Vector3 = _edge(_sf, _sx, _ss, a, b)
			if e.x >= 0.0:
				(_sadj[a] as Array).append([b, e.x, int(e.z), 0])
	# walks between lift stops and stairs ends / other shafts' stops on the same floor
	for a: int in range(n):
		for b: int in range(n):
			if a == b or (_sl[a] == 0 and _sl[b] == 0) or _sf[a] != _sf[b]:
				continue
			if _sl[a] != 0 and _sl[a] == _sl[b]:
				continue
			var e2: Vector3 = _edge(_sf, _sx, _ss, a, b)
			if e2.x >= 0.0:
				(_sadj[a] as Array).append([b, e2.x, 0, 0])
	for r: Vector3i in lift_ranges:
		var sh2: LiftShaft = _lifts.shaft(r.x)
		for i: int in range(r.z):
			for j: int in range(r.z):
				if i == j:
					continue
				var minutes: float = (sh2.w_est_s() + sh2.r_est_s(sh2.stops[i], sh2.stops[j])) / 60.0
				(_sadj[r.y + i] as Array).append([r.y + j, minutes, 0, 1])


func _search(from_floor: int, from_x: float, to_floor: int, to_x: float, staff: bool = false) -> Route:
	if not _static_ready:
		_build_static()
	var ns_count: int = _sf.size()
	var nf: Array[int] = [from_floor, to_floor]
	var nx: Array[float] = [from_x, to_x]
	var ns: Array[int] = [0, 0]
	var nl: Array[int] = [0, 0]
	var nst: Array[bool] = [false, false]
	nf.append_array(_sf)
	nx.append_array(_sx)
	ns.append_array(_ss)
	nl.append_array(_sl)
	nst.append_array(_sst)
	var n: int = ns_count + 2
	var smax: int = _cfg.stairs_max_floors + 1
	var lmax: int = (_cfg.lifts.max_lift_legs if _cfg.lifts.loaded else 0) + 1
	var layers: int = smax * lmax
	# edges leaving the origin and entering the destination (walks / stairs only)
	var from_edges: Array = []
	var to_edge: Array[Vector3] = []
	to_edge.resize(n)
	for b: int in range(1, n):
		var e: Vector3 = _edge(nf, nx, ns, 0, b)
		if e.x >= 0.0:
			from_edges.append([b, e.x, int(e.z), 0])
	for a: int in range(2, n):
		to_edge[a] = _edge(nf, nx, ns, a, 1)
	var dist := PackedFloat64Array()
	dist.resize(n * layers)
	dist.fill(_INF)
	var prev := PackedInt32Array()
	prev.resize(n * layers)
	prev.fill(-1)
	var done := PackedByteArray()
	done.resize(n * layers)
	var queued := PackedByteArray()
	queued.resize(n * layers)
	var open: Array[int] = [0]
	queued[0] = 1
	dist[0] = 0.0
	var found: int = -1
	while not open.is_empty():
		var oi: int = 0
		var best: float = _INF
		for k: int in range(open.size()):
			var d0: float = dist[open[k]]
			if d0 < best:
				best = d0
				oi = k
		var cur: int = open[oi]
		open[oi] = open[open.size() - 1]
		open.pop_back()
		done[cur] = 1
		var a: int = cur / layers
		var used: int = cur % layers
		if a == 1:
			found = cur
			break
		var su: int = used / lmax
		var lu: int = used % lmax
		var edges: Array = from_edges if a == 0 else (_sadj[a - 2] as Array)
		var count: int = edges.size() + (1 if a >= 2 else 0)
		for ei: int in range(count):
			var b: int
			var minutes: float
			var dz: int
			var is_lift: int
			if ei < edges.size():
				var ed: Array = edges[ei] as Array
				b = int(ed[0]) if a == 0 else int(ed[0]) + 2
				minutes = ed[1]
				dz = int(ed[2])
				is_lift = int(ed[3])
			else:
				var te: Vector3 = to_edge[a]
				if te.x < 0.0:
					continue
				b = 1
				minutes = te.x
				dz = int(te.z)
				is_lift = 0
			if b == 0 or (nl[b] != 0 and nst[b] != staff):
				continue
			var nsu: int = su + dz
			var nlu: int = lu + is_lift
			if nsu >= smax or nlu >= lmax:
				continue
			var s2: int = b * layers + nsu * lmax + nlu
			if done[s2] == 1:
				continue
			var nd: float = dist[cur] + minutes
			if nd < dist[s2] - 0.000000001:
				dist[s2] = nd
				prev[s2] = cur
				if queued[s2] == 0:
					queued[s2] = 1
					open.append(s2)
	var route := Route.new()
	if found == -1:
		return route
	var chain: Array[int] = []
	var state: int = found
	while state != -1:
		chain.push_front(state / layers)
		state = prev[state]
	route.ok = true
	route.start_floor = from_floor
	route.start_x = from_x
	route.end_floor = to_floor
	route.end_x = to_x
	for i: int in range(chain.size() - 1):
		var a: int = chain[i]
		var b: int = chain[i + 1]
		var leg := Leg.new()
		if ns[a] != 0 and ns[a] == ns[b]:
			leg.kind = Leg.Kind.CLIMB
			leg.floor_index = nf[a]
			leg.floor_to = nf[b]
			leg.x0 = nx[a]
			leg.x1 = nx[a]
			leg.stairs_uid = ns[a]
			leg.minutes = _cfg.climb_minutes_per_floor
			route.stair_floors += 1
		elif nl[a] != 0 and nl[a] == nl[b]:
			var sh: LiftShaft = _lifts.shaft(nl[a])
			leg.kind = Leg.Kind.LIFT
			leg.floor_index = nf[a]
			leg.floor_to = nf[b]
			leg.x0 = nx[a]
			leg.x1 = nx[a]
			leg.shaft_uid = nl[a]
			leg.minutes = (sh.w_est_s() + sh.r_est_s(nf[a], nf[b])) / 60.0
			route.lift_legs += 1
		else:
			leg.kind = Leg.Kind.WALK
			if nf[a] == STREET:
				leg.floor_index = 0
				leg.x0 = _lobby_entry(nx[b])
				leg.x1 = nx[b]
				route.start_floor = 0
				route.start_x = leg.x0
			elif nf[b] == STREET:
				leg.floor_index = 0
				leg.x0 = nx[a]
				leg.x1 = _lobby_entry(nx[a])
				route.end_floor = 0
				route.end_x = leg.x1
			else:
				leg.floor_index = nf[a]
				leg.x0 = nx[a]
				leg.x1 = nx[b]
			leg.floor_to = leg.floor_index
			var d: float = absf(leg.x1 - leg.x0)
			leg.minutes = d / _cfg.walk_speed
			route.distance_cells += d
			if d <= 0.0:
				continue
		route.minutes += leg.minutes
		route.legs.append(leg)
	return route
