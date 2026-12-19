class_name UtilityService
extends RefCounted
## Sim-side owner of per-room utility state (ADR-0001 decision 3, part P3a; design/utilities/01-systems.md).
## Builds the UtilitySolver input from the TowerModel, solves at the START of a whole game minute and only when
## dirty (model.version, lines.lines_version or tier changed), so results never depend on game speed.
## States are derived: not saved, recomputed on load (a new service starts dirty).
## Behaviour is gated by UtilityConfig.enforce (default false: consumers ignore this service) and .compute.
## With zero plants and enforce off the solve is skipped entirely.

const NONE: int = 0  ## no conduit under the room
const DEAD: int = 1  ## conduit but no path to a live plant
const FAULT: int = 2  ## reserved (Stage E plant trips)
const SHED: int = 3
const STRAINED: int = 4
const OK: int = 5

var cfg: UtilityConfig
var solve_count: int = 0  ## full solves run (tests, perf)

var _model: TowerModel
var _seen_version: int = -1
var _seen_lines: int = -1
var _seen_tier: int = -1
var _forced_dirty: bool = true
var _states: Dictionary = {}  ## uid -> {utility: state}
var _required: Dictionary = {}  ## uid -> {utility: true} for utilities the room draws
var _digest: String = ""
var _edges: Dictionary = {}  ## utility -> solver edges (overlay)
var _plants: Dictionary = {}  ## plant uid -> {utility, load, capacity, live} from the last solve (inspector)


func _init(model: TowerModel, config: UtilityConfig = null) -> void:
	_model = model
	cfg = config if config != null else UtilityConfig.load_default()


## Forces a re-solve at the next update (e.g. after a model load that kept the same version numbers).
func invalidate() -> void:
	_forced_dirty = true


func is_dirty(tier: int) -> bool:
	return _forced_dirty or _seen_version != _model.version or _seen_lines != _model.lines.lines_version \
			or _seen_tier != tier


## Call on the first tick of every game minute. Solves only when dirty. Returns true when a solve ran.
func update(tier: int) -> bool:
	if not cfg.compute or not is_dirty(tier):
		return false
	_forced_dirty = false
	_seen_version = _model.version
	_seen_lines = _model.lines.lines_version
	_seen_tier = tier
	var input: Dictionary = build_input()
	var any_plant: bool = false
	for u: Variant in input:
		if not ((input[u] as Dictionary)["plants"] as Array).is_empty():
			any_plant = true
	if not any_plant and not cfg.enforce:
		_states = {}
		_required = {}
		_edges = {}
		_plants = {}
		_digest = ""
		return false
	var res: Dictionary = UtilitySolver.solve(input, cfg)
	solve_count += 1
	_apply(res)
	return true


## Per-room state of `utility` (NONE when unknown or the room draws none of it).
func state(uid: int, utility: String) -> int:
	return int((_states.get(uid, {}) as Dictionary).get(utility, NONE))


## Port sockets of a room for `utility` (design/utilities/12 s2), for the Utility view: {"cells": Array[Vector2i] every
## port cell (tap_reach included), "lit": Array[Vector2i] ports with a branch or riser cell on them, "state": int}.
## Empty cells for an unknown or shaft/plant room.
func ports(uid: int, utility: String) -> Dictionary:
	var out: Dictionary = {"cells": [] as Array[Vector2i], "lit": [] as Array[Vector2i], "state": state(uid, utility)}
	for p: TowerModel.Placement in _model.placements_cached():
		if p.uid != uid:
			continue
		var foot: Array = []
		for x: int in range(p.cell.x, p.cell.x + p.width):
			for f: int in range(p.cell.y, p.cell.y + p.floors_tall):
				foot.append(Vector2i(x, f))
		var cells: Array[Vector2i] = UtilitySolver.port_cells(foot, cfg.tap_reach)
		out["cells"] = cells
		var lit: Array[Vector2i] = []
		for c: Vector2i in cells:
			if _model.lines.has_cell(utility, LineNetwork.BRANCH, c) or _model.lines.has_cell(utility, LineNetwork.RISER, c):
				lit.append(c)
		out["lit"] = lit
		break
	return out


## Port cells of a room for the Utility view (shorthand for ports(uid, "power")["cells"]; ports are utility independent).
func ports_of(uid: int) -> Array[Vector2i]:
	return ports(uid, "power")["cells"]


## Open ends for the Utility view's end caps: branch cells of `utility` with at most one branch/riser neighbour (a line
## end) that sit on no room port and inside no plant or shaft footprint (they own their cells). Sorted by floor, x.
func open_ends(utility: String) -> Array[Vector2i]:
	var port_set: Dictionary = {}
	var foot_set: Dictionary = {}
	for p: TowerModel.Placement in _model.placements_cached():
		var foot: Array = []
		for x: int in range(p.cell.x, p.cell.x + p.width):
			for f: int in range(p.cell.y, p.cell.y + p.floors_tall):
				foot.append(Vector2i(x, f))
				if not cfg.loads.has(p.def_id):
					foot_set[Vector2i(x, f)] = true
		if cfg.loads.has(p.def_id):
			for c: Vector2i in UtilitySolver.port_cells(foot, cfg.tap_reach):
				port_set[c] = true
	var out: Array[Vector2i] = []
	for c: Vector2i in _model.lines.cells(utility, LineNetwork.BRANCH):
		if port_set.has(c) or foot_set.has(c):
			continue
		var n: int = 0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _model.lines.has_cell(utility, LineNetwork.BRANCH, c + d) or _model.lines.has_cell(utility, LineNetwork.RISER, c + d):
				n += 1
		if n <= 1:
			out.append(c)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


## True when the room draws `utility` (it has a load and was in the last solve).
func draws(uid: int, utility: String) -> bool:
	return (_required.get(uid, {}) as Dictionary).has(utility)


## True when the room draws `utility` and its state counts as DOWN (NONE, DEAD, FAULT, SHED; 01 s4).
func is_down(uid: int, utility: String) -> bool:
	if not draws(uid, utility):
		return false
	var s: int = state(uid, utility)
	return s != OK and s != STRAINED


## True when every utility the room draws is SERVED (STRAINED counts). False for unknown rooms.
func is_served(uid: int) -> bool:
	if not _required.has(uid):
		return false
	for u: Variant in (_required[uid] as Dictionary):
		var s: int = state(uid, String(u))
		if s != OK and s != STRAINED:
			return false
	return true


## Last-solve usage of a plant: {utility, load, capacity, live}, or {} when the uid is not a solved plant.
func plant_usage(uid: int) -> Dictionary:
	return (_plants.get(uid, {}) as Dictionary).duplicate()


## Edge utilisation per utility from the last solve (overlay).
func edges(utility: String) -> Dictionary:
	return _edges.get(utility, {}) as Dictionary


## Deterministic hash of the last solve (sorted states), for the sim state hash.
func state_hash() -> int:
	return SimHash.combine(SimHash.mix32(_digest.hash()), _digest.length())


func digest() -> String:
	return _digest


## Solver input from the model (public for tests).
func build_input() -> Dictionary:
	var out: Dictionary = {}
	var placements: Array[TowerModel.Placement] = _model.placements_cached()
	for u: String in cfg.utilities:
		out[u] = {"plants": [], "branch": _model.lines.cells(u, LineNetwork.BRANCH),
				"riser": _model.lines.cells(u, LineNetwork.RISER), "rooms": []}
	for p: TowerModel.Placement in placements:
		var def: FacilityDef = _model.catalog.get_def(p.def_id)
		if def == null or def.is_shaft():
			continue
		var plant_u: String = String(def.sim.get("utility", ""))
		if plant_u != "" and out.has(plant_u) and def.sim.has("plant_cap"):
			var cell: Variant = _plant_cell(p, plant_u)
			if cell != null:
				((out[plant_u] as Dictionary)["plants"] as Array).append(
						{"uid": p.uid, "cell": cell, "capacity": int(def.sim["plant_cap"]), "live": true})
			continue
		var cells: Array = []
		for x: int in range(p.cell.x, p.cell.x + p.width):
			for f: int in range(p.cell.y, p.cell.y + p.floors_tall):
				cells.append(Vector2i(x, f))
		for u: String in cfg.utilities:
			var load_pts: int = cfg.load_of(p.def_id, u)
			if load_pts > 0:
				((out[u] as Dictionary)["rooms"] as Array).append({"uid": p.uid, "cells": cells, "load": load_pts})
	return out


## Lowest cell_id branch cell under the plant footprint, or null.
func _plant_cell(p: TowerModel.Placement, utility: String) -> Variant:
	var best: Variant = null
	var best_id: int = 0
	for x: int in range(p.cell.x, p.cell.x + p.width):
		for f: int in range(p.cell.y, p.cell.y + p.floors_tall):
			var c := Vector2i(x, f)
			if _model.lines.has_cell(utility, LineNetwork.BRANCH, c):
				var id: int = LineNetwork.cell_id(c)
				if best == null or id < best_id:
					best = c
					best_id = id
	return best


func _apply(res: Dictionary) -> void:
	_states = {}
	_required = {}
	_edges = {}
	_plants = {}
	_digest = String(res["digest"])
	var utils: Dictionary = res["utilities"] as Dictionary
	for u: Variant in utils:
		var block: Dictionary = utils[u] as Dictionary
		_edges[u] = block.get("edges", {})
		var pl: Dictionary = block.get("plants", {}) as Dictionary
		for puid: Variant in pl:
			var pd: Dictionary = pl[puid] as Dictionary
			_plants[int(puid)] = {"utility": String(u), "load": int(pd.get("load", 0)),
					"capacity": int(pd.get("capacity", 0)), "live": bool(pd.get("live", true))}
		var rooms: Dictionary = block["rooms"] as Dictionary
		for uid: Variant in rooms:
			var r: Dictionary = rooms[uid] as Dictionary
			var s: int
			match int(r["state"]):
				UtilitySolver.SERVED:
					s = STRAINED if bool(r["strained"]) else OK
				UtilitySolver.SHED:
					s = SHED
				_:
					s = DEAD if bool(r["conduit"]) else NONE
			if not _states.has(uid):
				_states[uid] = {}
				_required[uid] = {}
			(_states[uid] as Dictionary)[String(u)] = s
			(_required[uid] as Dictionary)[String(u)] = true


## Snap targets for the Utility view of `utility`: port cells of every room that draws it, then open line ends.
func snap_cells(utility: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p: TowerModel.Placement in _model.placements_cached():
		if draws(p.uid, utility):
			out.append_array(ports_of(p.uid))
	out.append_array(open_ends(utility))
	return out


## Cell of the first room that draws `utility` and is SHED or NONE (placement order), or null when none.
## Used by the Shortage Report Show button.
func first_down_room_cell(utility: String) -> Variant:
	for p: TowerModel.Placement in _model.placements_cached():
		if not draws(p.uid, utility):
			continue
		var st: int = state(p.uid, utility)
		if st == SHED or st == NONE:
			return p.cell
	return null
