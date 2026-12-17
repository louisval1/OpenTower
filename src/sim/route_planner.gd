class_name RoutePlanner
extends RefCounted
## Stairs-only route planner (M3 adds lift edges to the same node graph). Routes are minimum
## trip-time paths (Dijkstra over stairs endpoints) limited to `stairs_max_floors` floors of
## stairs per trip, and are cached until `TowerModel.version` changes.

const STREET: int = -1000  ## Pass as a floor to mean "the street" (entering or leaving the lobby).
const STAIRS_ID: String = "stairs"
const LOBBY_ID: String = "lobby"
const _INF: float = 1.0e30

## One movement leg of a route.
class Leg extends RefCounted:
	enum Kind { WALK, CLIMB }
	var kind: Kind = Kind.WALK
	var floor_index: int = 0  ## Floor of the walk; start floor of a climb.
	var floor_to: int = 0  ## Climb target floor (equals floor_index for walks).
	var x0: float = 0.0
	var x1: float = 0.0
	var stairs_uid: int = 0
	var minutes: float = 0.0  ## Base minutes without queueing.

## A complete route. `ok` is false when no route exists within the stairs limit.
class Route extends RefCounted:
	var ok: bool = false
	var legs: Array[Leg] = []
	var distance_cells: float = 0.0
	var stair_floors: int = 0
	var minutes: float = 0.0  ## F1 base minutes (walk + climb, no waiting).
	var start_floor: int = 0
	var start_x: float = 0.0
	var end_floor: int = 0
	var end_x: float = 0.0

var _model: TowerModel
var _cfg: SimConfig
var _version: int = -1
var _cache: Dictionary = {}  ## String key -> Route
var _stairs: Array[TowerModel.Placement] = []
var _lobby_xs: Array[int] = []


func _init(model: TowerModel, config: SimConfig) -> void:
	_model = model
	_cfg = config


## Anchor x of a placement (cell.x + width / 2).
static func anchor_x(p: TowerModel.Placement) -> float:
	return p.cell.x + p.width / 2.0


## Number of cached routes (0 right after the tower changed).
func cache_size() -> int:
	return _cache.size()


## Route between two points; either floor may be STREET. Cached per (from, to) until the tower changes.
func plan(from_floor: int, from_x: float, to_floor: int, to_x: float) -> Route:
	_refresh()
	var key: String = "%d|%.3f|%d|%.3f" % [from_floor, from_x, to_floor, to_x]
	var cached: Route = _cache.get(key, null) as Route
	if cached != null:
		return cached
	var route: Route = _search(from_floor, from_x, to_floor, to_x)
	_cache[key] = route
	return route


## Route from the street to a placement's anchor.
func plan_from_street(dest: TowerModel.Placement) -> Route:
	return plan(STREET, 0.0, dest.cell.y, anchor_x(dest))


## True when the placement's anchor can be reached from the lobby within the stairs limit.
func is_reachable_from_street(dest: TowerModel.Placement) -> bool:
	return plan_from_street(dest).ok


## True when every cell between xa and xb on a floor has structure (no gap in the floor).
func walk_ok(floor_index: int, xa: float, xb: float) -> bool:
	for c: int in range(floori(minf(xa, xb)), floori(maxf(xa, xb)) + 1):
		if _model.structure_at(Vector2i(c, floor_index)) == "":
			return false
	return true


func _refresh() -> void:
	if _version == _model.version:
		return
	_version = _model.version
	_cache.clear()
	_stairs.clear()
	_lobby_xs.clear()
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


## Edge (minutes, distance, stair floors) between two nodes, minutes < 0 when none.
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


func _search(from_floor: int, from_x: float, to_floor: int, to_x: float) -> Route:
	var nf: Array[int] = [from_floor, to_floor]
	var nx: Array[float] = [from_x, to_x]
	var ns: Array[int] = [0, 0]
	for sp: TowerModel.Placement in _stairs:
		var ax: float = anchor_x(sp)
		nf.append(sp.cell.y)
		nx.append(ax)
		ns.append(sp.uid)
		nf.append(sp.cell.y + 1)
		nx.append(ax)
		ns.append(sp.uid)
	var n: int = nf.size()
	var layers: int = _cfg.stairs_max_floors + 1
	var dist := PackedFloat64Array()
	dist.resize(n * layers)
	dist.fill(_INF)
	var prev := PackedInt32Array()
	prev.resize(n * layers)
	prev.fill(-1)
	var done := PackedByteArray()
	done.resize(n * layers)
	dist[0] = 0.0
	var found: int = -1
	while true:
		var cur: int = -1
		var best: float = _INF
		for s: int in range(n * layers):
			if done[s] == 0 and dist[s] < best:
				best = dist[s]
				cur = s
		if cur == -1:
			break
		done[cur] = 1
		var a: int = cur / layers
		var used: int = cur % layers
		if a == 1:
			found = cur
			break
		for b: int in range(1, n):
			if b == a:
				continue
			var e: Vector3 = _edge(nf, nx, ns, a, b)
			if e.x < 0.0:
				continue
			var nu: int = used + int(e.z)
			if nu >= layers:
				continue
			var s2: int = b * layers + nu
			var nd: float = dist[cur] + e.x
			if nd < dist[s2] - 0.000000001:
				dist[s2] = nd
				prev[s2] = cur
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
