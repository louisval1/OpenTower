class_name UtilitySolver
extends RefCounted
## UN1 flow, path and shedding (design/utilities/01-systems.md s4-5, ADR-0001 decision 2). Pure: plain data in,
## plain data out, no Simulation, TowerModel or scene reference.
##
## Input (`solve`): {utility: block}. Block:
##   "plants": [{"uid": int, "cell": Vector2i, "capacity": int (optional, config plant_cap), "live": bool (default true)}]
##   "branch": [Vector2i]   conduit cells of the branch layer
##   "riser":  [Vector2i]   conduit cells of the riser layer
##   "rooms":  [{"uid": int, "cells": [Vector2i] footprint on every occupied floor, "load": int}]
## Cell is Vector2i(x, floor). A cell in both layers is a tap (one node). Branch edges join x neighbours of two branch
## cells, riser edges join floor neighbours of two riser cells. Caps come from the UtilityConfig.
##
## Output: {"utilities": {utility: {"rooms": {uid: {state, conduit, plant, path_len, strained}},
##   "plants": {uid: {load, capacity, live}}, "edges": {key: {a, b, load, cap}}, "digest": String}}, "digest": String}.
## Every dictionary is inserted in sorted order so equal states give equal output (usable for state_hash).
## Tie-breaks: nearest plant, then lower plant uid, then lower cell id; admission order (path length, uid).

const SERVED: int = 0
const SHED: int = 1
const UNCONNECTED: int = 2

const _ROW: int = 65536  ## one floor in cell_id space
const _DIRS: Array[int] = [-_ROW, -1, 1, _ROW]  ## ascending cell id order


## Solves every utility present in `input`. `config` null loads the default.
static func solve(input: Dictionary, config: UtilityConfig = null) -> Dictionary:
	var cfg: UtilityConfig = config if config != null else UtilityConfig.load_default()
	var utilities: Array = input.keys()
	utilities.sort()
	var out: Dictionary = {}
	var digest: String = ""
	for u: Variant in utilities:
		var res: Dictionary = solve_utility(String(u), input[u] as Dictionary, cfg)
		out[String(u)] = res
		digest += String(res["digest"])
	return {"utilities": out, "digest": digest}


## Solves one utility block (see class doc).
static func solve_utility(utility: String, block: Dictionary, cfg: UtilityConfig) -> Dictionary:
	var cap_branch: int = int(cfg.cap_branch.get(utility, 0))
	var cap_riser: int = int(cfg.cap_riser.get(utility, 0))
	var default_plant_cap: int = int(cfg.plant_cap.get(utility, 0))
	var branch: Dictionary = {}
	var riser: Dictionary = {}
	var nodes: Dictionary = {}
	for c: Vector2i in (block.get("branch", []) as Array):
		var id: int = LineNetwork.cell_id(c)
		branch[id] = true
		nodes[id] = true
	for c: Vector2i in (block.get("riser", []) as Array):
		var id: int = LineNetwork.cell_id(c)
		riser[id] = true
		nodes[id] = true

	# Plants, sorted by uid; duplicates by uid ignored.
	var plant_rows: Array = []
	var plant_seen: Dictionary = {}
	for p: Dictionary in (block.get("plants", []) as Array):
		var puid: int = int(p["uid"])
		if plant_seen.has(puid):
			continue
		plant_seen[puid] = true
		plant_rows.append(p)
	plant_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["uid"]) < int(b["uid"]))
	var plant_cap: Dictionary = {}
	var plants_out: Dictionary = {}
	var dist: Dictionary = {}
	var parent: Dictionary = {}
	var root: Dictionary = {}
	var frontier: Array[int] = []
	for p: Dictionary in plant_rows:
		var puid: int = int(p["uid"])
		var cap: int = int(p.get("capacity", default_plant_cap))
		var live: bool = bool(p.get("live", true))
		plant_cap[puid] = cap
		plants_out[puid] = {"load": 0, "capacity": cap, "live": live}
		var pid: int = LineNetwork.cell_id(p["cell"] as Vector2i)
		if live and nodes.has(pid) and not dist.has(pid):
			dist[pid] = 0
			root[pid] = puid
			frontier.append(pid)

	# Multi-source BFS; each node keeps the best (plant uid, parent cell id) among equal-length parents.
	var depth: int = 0
	while not frontier.is_empty():
		var next: Array[int] = []
		for id: int in frontier:
			for d: int in _DIRS:
				var nb: int = id + d
				if not nodes.has(nb) or not _linked(id, nb, branch, riser):
					continue
				if not dist.has(nb):
					dist[nb] = depth + 1
					parent[nb] = id
					root[nb] = root[id]
					next.append(nb)
				elif int(dist[nb]) == depth + 1:
					var r_new: int = root[id]
					var r_old: int = root[nb]
					if r_new < r_old or (r_new == r_old and id < int(parent[nb])):
						parent[nb] = id
						root[nb] = r_new
		frontier = next
		depth += 1

	# Trunk edges (ADR-0001 addendum): the purely horizontal run from a live plant to the farthest riser cell on each side
	# is that plant's own feed, so each of its edges is capped at that plant's capacity instead of cap_branch. Runs of
	# several plants may overlap; an edge keeps the largest capacity.
	var trunk: Dictionary = {}
	var trunk_by: Dictionary = {}  ## plant uid -> its own trunk edges (key -> that plant's capacity)
	for p: Dictionary in plant_rows:
		var tpid: int = LineNetwork.cell_id(p["cell"] as Vector2i)
		if not bool(p.get("live", true)) or not nodes.has(tpid):
			continue
		var tcap: int = int(plant_cap[int(p["uid"])])
		var own: Dictionary = {}
		trunk_by[int(p["uid"])] = own
		for step: int in [-1, 1]:
			var walk: Array[int] = []
			var cur: int = tpid
			var last_riser: int = 0  ## edges up to the farthest riser cell reached
			while branch.has(cur) and branch.has(cur + step):
				walk.append(_edge_key(cur, cur + step))
				cur += step
				if riser.has(cur):
					last_riser = walk.size()
			for i: int in last_riser:
				trunk[walk[i]] = maxi(int(trunk.get(walk[i], 0)), tcap)
				own[walk[i]] = tcap

	# Rooms: entry cell, admission order.
	var rooms: Array = []
	var room_seen: Dictionary = {}
	for r: Dictionary in (block.get("rooms", []) as Array):
		var uid: int = int(r["uid"])
		if room_seen.has(uid):
			continue
		room_seen[uid] = true
		var conduit: bool = false
		var entry: int = -1
		var best: int = 1 << 40
		var ids: Array[int] = []
		for c: Vector2i in (r["cells"] as Array):
			if nodes.has(LineNetwork.cell_id(c)):
				conduit = true  # some line under the footprint (UI hint only; it does not connect)
		# Port rule (design/utilities/12 s2): only the end cells, the cell outside each end and tap_reach more connect.
		for c: Vector2i in port_cells(r["cells"] as Array, int(cfg.tap_reach)):
			var id: int = LineNetwork.cell_id(c)
			ids.append(id)
			if dist.has(id):
				var dd: int = int(dist[id])
				# Equal path length: lower plant uid, then lower cell id (keeps the "ties go to the lower uid" rule across ports).
				if dd < best or (dd == best and (int(root[id]) < int(root[entry])
						or (int(root[id]) == int(root[entry]) and id < entry))):
					best = dd
					entry = id
		rooms.append({"uid": uid, "load": maxi(0, int(r.get("load", 0))), "entry": entry, "ids": ids, "conduit": conduit,
				"len": best if entry >= 0 else -1})
	rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["uid"]) < int(b["uid"]))
	var order: Array = []
	for r: Dictionary in rooms:
		if int(r["entry"]) >= 0:
			order.append(r)
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["len"]) != int(b["len"]):
			return int(a["len"]) < int(b["len"])
		return int(a["uid"]) < int(b["uid"]))

	# Admission, shortest path first. A room tries its nearest plant first (the multi-source tree above), then, only if that
	# fails, every other live plant in ascending path length then plant uid (ADR-0001 overflow rule). Each other plant gets
	# its own single-source BFS, built lazily and cached, so a world that never sheds pays nothing extra. A plant admits
	# a room when it has spare capacity and every edge on its own path does (that plant's trunk caps, else branch/riser).
	var flow: Dictionary = {}
	var plant_flow: Dictionary = {}
	var shed: Dictionary = {}
	var served: Dictionary = {}  ## uid -> {plant, entry, len, parent}
	var live_uids: Array[int] = []
	for p: Dictionary in plant_rows:
		var lpid: int = LineNetwork.cell_id(p["cell"] as Vector2i)
		if bool(p.get("live", true)) and nodes.has(lpid):
			live_uids.append(int(p["uid"]))
	var plant_cell: Dictionary = {}
	for p: Dictionary in plant_rows:
		plant_cell[int(p["uid"])] = LineNetwork.cell_id(p["cell"] as Vector2i)
	var tree_cache: Dictionary = {}  ## plant uid -> {dist, parent}
	var reroute_left: int = maxi(0, int(cfg.reroute_budget))  ## residual searches left in this solve
	for r: Dictionary in order:
		var load: int = r["load"]
		var near: int = root[int(r["entry"])]
		var path: Variant = _try_path(int(r["entry"]), parent, near, load, flow, plant_flow, plant_cap,
				trunk_by.get(near, {}), cap_branch, cap_riser)
		if path != null:
			_commit(path as Array, near, load, flow, plant_flow)
			served[int(r["uid"])] = {"plant": near, "entry": int(r["entry"]), "len": int(r["len"]), "parent": parent}
			continue
		# Overflow: other plants that reach the room, nearest first.
		var cands: Array = []
		for puid: int in live_uids:
			if puid == near:
				continue
			if not tree_cache.has(puid):
				tree_cache[puid] = _bfs_from(int(plant_cell[puid]), nodes, branch, riser)
			var tree: Dictionary = tree_cache[puid]
			var td: Dictionary = tree["dist"]
			var e: int = -1
			var best_len: int = 1 << 40
			for id: int in (r["ids"] as Array):
				if td.has(id):
					var dd: int = int(td[id])
					if dd < best_len or (dd == best_len and id < e):
						best_len = dd
						e = id
			if e >= 0:
				cands.append({"plant": puid, "entry": e, "len": best_len})
		cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["len"]) != int(b["len"]):
				return int(a["len"]) < int(b["len"])
			return int(a["plant"]) < int(b["plant"]))
		var placed: bool = false
		for c: Dictionary in cands:
			var cp_uid: int = c["plant"]
			var cparent: Dictionary = (tree_cache[cp_uid] as Dictionary)["parent"]
			var cpath: Variant = _try_path(int(c["entry"]), cparent, cp_uid, load, flow, plant_flow, plant_cap,
					trunk_by.get(cp_uid, {}), cap_branch, cap_riser)
			if cpath != null:
				_commit(cpath as Array, cp_uid, load, flow, plant_flow)
				served[int(r["uid"])] = {"plant": cp_uid, "entry": int(c["entry"]), "len": int(c["len"]), "parent": cparent}
				placed = true
				break
		if not placed and reroute_left > 0:
			# Reroute: a room about to be shed gets one residual search per plant (near plant first, then the
			# overflow candidates in order), over edges that still have room for its load. Bounded by reroute_budget.
			var tries: Array[int] = [near]
			for cc: Dictionary in cands:
				tries.append(int(cc["plant"]))
			for tp: int in tries:
				if reroute_left <= 0:
					break
				if int(plant_flow.get(tp, 0)) + load > int(plant_cap[tp]):
					continue  # no spare plant capacity: a search cannot help, and costs no budget
				reroute_left -= 1
				var rres: Dictionary = _residual_path(int(plant_cell[tp]), r["ids"] as Array, load, flow,
						trunk_by.get(tp, {}), nodes, branch, riser, cap_branch, cap_riser)
				if rres.is_empty():
					continue
				_commit(rres["path"] as Array, tp, load, flow, plant_flow)
				served[int(r["uid"])] = {"plant": tp, "entry": int(rres["entry"]), "len": int(rres["len"]),
						"parent": rres["parent"]}
				placed = true
				break
		if not placed:
			shed[int(r["uid"])] = true

	# Strain (util >= strain_pct) per edge and plant, then per served room.
	var strain_edge: Dictionary = {}
	for key: Variant in flow:
		var cp: int = _edge_cap(int(key), cap_branch, cap_riser, trunk)
		if cp > 0 and float(flow[key]) >= cfg.strain_pct * float(cp):
			strain_edge[key] = true
	var rooms_out: Dictionary = {}
	var shed_ids: Array[int] = []
	var unconnected_ids: Array[int] = []
	for r: Dictionary in rooms:
		var uid: int = int(r["uid"])
		var entry: int = r["entry"]
		var state: int = UNCONNECTED
		var strained: bool = false
		var plant: int = -1
		var plen: int = int(r["len"])
		if entry >= 0:
			plant = root[entry]
			if shed.has(uid):
				state = SHED
			else:
				state = SERVED
				var sv: Dictionary = served[uid]
				plant = sv["plant"]
				plen = sv["len"]
				var sparent: Dictionary = sv["parent"]
				var cp: int = int(plant_cap[plant])
				strained = cp > 0 and float(plant_flow.get(plant, 0)) >= cfg.strain_pct * float(cp)
				var id: int = int(sv["entry"])
				while not strained and sparent.has(id):
					var pid: int = sparent[id]
					strained = strain_edge.has(_edge_key(id, pid))
					id = pid
		if state == SHED:
			shed_ids.append(uid)
		elif state == UNCONNECTED:
			unconnected_ids.append(uid)
		rooms_out[uid] = {"state": state, "conduit": r["conduit"], "plant": plant, "path_len": plen,
				"strained": strained}
	for puid: Variant in plants_out:
		(plants_out[puid] as Dictionary)["load"] = int(plant_flow.get(puid, 0))

	var keys: Array = flow.keys()
	keys.sort()
	var edges_out: Dictionary = {}
	for key: Variant in keys:
		if int(flow[key]) <= 0:
			continue
		var lo: int = int(key) >> 1
		var hi: int = lo + (1 if (int(key) & 1) == 0 else _ROW)
		edges_out[int(key)] = {"a": _cell_of(lo), "b": _cell_of(hi), "load": int(flow[key]),
				"cap": _edge_cap(int(key), cap_branch, cap_riser, trunk)}
	var digest: String = "%s|shed:%s|none:%s;" % [utility, ",".join(_strs(shed_ids)), ",".join(_strs(unconnected_ids))]
	return {"rooms": rooms_out, "plants": plants_out, "edges": edges_out, "digest": digest}


## Port cells of a room footprint: per occupied floor the leftmost and rightmost footprint cell, the cell just outside
## each end, and `reach` further cells beyond each of those (tap_reach). Sorted by floor then x, no duplicates.
static func port_cells(footprint: Array, reach: int = 0) -> Array[Vector2i]:
	var lo: Dictionary = {}
	var hi: Dictionary = {}
	for c: Vector2i in footprint:
		lo[c.y] = mini(int(lo.get(c.y, c.x)), c.x)
		hi[c.y] = maxi(int(hi.get(c.y, c.x)), c.x)
	var floors: Array = lo.keys()
	floors.sort()
	var out: Array[Vector2i] = []
	for f: int in floors:
		var x0: int = int(lo[f])
		var x1: int = int(hi[f])
		var seen: Dictionary = {}
		for x: int in range(x0 - 1 - reach, x0 + 1):
			seen[x] = true
		for x: int in range(x1, x1 + 2 + reach):
			seen[x] = true
		var xs: Array = seen.keys()
		xs.sort()
		for x: int in xs:
			out.append(Vector2i(x, f))
	return out


## Single-source BFS from one plant cell: {dist, parent}. Equal-length parents keep the lowest cell id.
static func _bfs_from(start: int, nodes: Dictionary, branch: Dictionary, riser: Dictionary) -> Dictionary:
	var dist: Dictionary = {start: 0}
	var parent: Dictionary = {}
	var frontier: Array[int] = [start]
	var depth: int = 0
	while not frontier.is_empty():
		var next: Array[int] = []
		for id: int in frontier:
			for d: int in _DIRS:
				var nb: int = id + d
				if not nodes.has(nb) or not _linked(id, nb, branch, riser):
					continue
				if not dist.has(nb):
					dist[nb] = depth + 1
					parent[nb] = id
					next.append(nb)
				elif int(dist[nb]) == depth + 1 and id < int(parent[nb]):
					parent[nb] = id
		frontier = next
		depth += 1
	return {"dist": dist, "parent": parent}


## Edge keys from `entry` to the plant along `parent` when the plant and every edge have spare capacity for `load`;
## null otherwise. `own_trunk` holds this plant's trunk edges (cap = its capacity).
static func _try_path(entry: int, parent: Dictionary, plant: int, load: int, flow: Dictionary, plant_flow: Dictionary,
		plant_cap: Dictionary, own_trunk: Dictionary, cap_branch: int, cap_riser: int) -> Variant:
	if int(plant_flow.get(plant, 0)) + load > int(plant_cap[plant]):
		return null
	var path: Array[int] = []
	var id: int = entry
	while parent.has(id):
		var pid: int = parent[id]
		var key: int = _edge_key(id, pid)
		if int(flow.get(key, 0)) + load > _edge_cap(key, cap_branch, cap_riser, own_trunk):
			return null
		path.append(key)
		id = pid
	return path


## Residual search for a room that its BFS-tree paths could not admit: breadth-first from `plant_cell` over edges that
## still have room for `load` (this plant's trunk caps, else branch/riser caps), to the nearest of the room's port cells
## `ids`. Equal-length parents keep the lowest cell id, like `_bfs_from`, so the result is deterministic. Returns
## {entry, len, parent, path} (path = edge keys, entry to plant) or {} when no port is reachable.
## Example: `_residual_path(plant_id, room_ids, 3, flow, own_trunk, nodes, branch, riser, 400, 1600)`.
static func _residual_path(plant_cell: int, ids: Array, load: int, flow: Dictionary, own_trunk: Dictionary,
		nodes: Dictionary, branch: Dictionary, riser: Dictionary, cap_branch: int, cap_riser: int) -> Dictionary:
	var targets: Dictionary = {}
	for id: int in ids:
		targets[id] = true
	var dist: Dictionary = {plant_cell: 0}
	var parent: Dictionary = {}
	var frontier: Array[int] = [plant_cell]
	var depth: int = 0
	while not frontier.is_empty():
		var next: Array[int] = []
		for id: int in frontier:
			for d: int in _DIRS:
				var nb: int = id + d
				if not nodes.has(nb) or not _linked(id, nb, branch, riser):
					continue
				var key: int = _edge_key(id, nb)
				if int(flow.get(key, 0)) + load > _edge_cap(key, cap_branch, cap_riser, own_trunk):
					continue
				if not dist.has(nb):
					dist[nb] = depth + 1
					parent[nb] = id
					next.append(nb)
				elif int(dist[nb]) == depth + 1 and id < int(parent[nb]):
					parent[nb] = id
		var entry: int = -1
		for id: int in next:
			if targets.has(id) and (entry < 0 or id < entry):
				entry = id
		if entry >= 0:
			var path: Array[int] = []
			var cur: int = entry
			while parent.has(cur):
				path.append(_edge_key(cur, int(parent[cur])))
				cur = parent[cur]
			return {"entry": entry, "len": depth + 1, "parent": parent, "path": path}
		frontier = next
		depth += 1
	return {}


static func _commit(path: Array, plant: int, load: int, flow: Dictionary, plant_flow: Dictionary) -> void:
	plant_flow[plant] = int(plant_flow.get(plant, 0)) + load
	for key: int in path:
		flow[key] = int(flow.get(key, 0)) + load


## True when a branch edge (x neighbours, both branch) or riser edge (floor neighbours, both riser) joins a and b.
static func _linked(a: int, b: int, branch: Dictionary, riser: Dictionary) -> bool:
	if absi(a - b) == 1:
		return branch.has(a) and branch.has(b)
	return riser.has(a) and riser.has(b)


## key = lower cell id * 2 + (0 horizontal, 1 vertical).
static func _edge_key(a: int, b: int) -> int:
	return mini(a, b) * 2 +(0 if absi(a - b) == 1 else 1)


static func _edge_cap(key: int, cap_branch: int, cap_riser: int, trunk: Dictionary = {}) -> int:
	if trunk.has(key):
		return int(trunk[key])
	return cap_branch if (key & 1) == 0 else cap_riser


static func _cell_of(id: int) -> Vector2i:
	return Vector2i((id & 0xFFFF) - 32768, (id >> 16) - 1024)


static func _strs(ids: Array[int]) -> PackedStringArray:
	var out := PackedStringArray()
	for i: int in ids:
		out.append(str(i))
	return out
