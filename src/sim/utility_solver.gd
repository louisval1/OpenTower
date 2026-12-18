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
	for p: Dictionary in plant_rows:
		var tpid: int = LineNetwork.cell_id(p["cell"] as Vector2i)
		if not bool(p.get("live", true)) or not nodes.has(tpid):
			continue
		var tcap: int = int(plant_cap[int(p["uid"])])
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
		for c: Vector2i in (r["cells"] as Array):
			var id: int = LineNetwork.cell_id(c)
			if nodes.has(id):
				conduit = true
			if dist.has(id):
				var dd: int = int(dist[id])
				if dd < best or (dd == best and id < entry):
					best = dd
					entry = id
		rooms.append({"uid": uid, "load": maxi(0, int(r.get("load", 0))), "entry": entry, "conduit": conduit,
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

	# Admission, shortest path first: every edge on the path and the plant need spare capacity.
	var flow: Dictionary = {}
	var plant_flow: Dictionary = {}
	var shed: Dictionary = {}
	var path: Array[int] = []
	for r: Dictionary in order:
		var load: int = r["load"]
		var plant: int = root[int(r["entry"])]
		var ok: bool = int(plant_flow.get(plant, 0)) + load <= int(plant_cap[plant])
		path.clear()
		var id: int = int(r["entry"])
		while ok and parent.has(id):
			var pid: int = parent[id]
			var key: int = _edge_key(id, pid)
			if int(flow.get(key, 0)) + load > _edge_cap(key, cap_branch, cap_riser, trunk):
				ok = false
			path.append(key)
			id = pid
		if not ok:
			shed[int(r["uid"])] = true
			continue
		plant_flow[plant] = int(plant_flow.get(plant, 0)) + load
		for key: int in path:
			flow[key] = int(flow.get(key, 0)) + load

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
		if entry >= 0:
			plant = root[entry]
			if shed.has(uid):
				state = SHED
			else:
				state = SERVED
				var cp: int = int(plant_cap[plant])
				strained = cp > 0 and float(plant_flow.get(plant, 0)) >= cfg.strain_pct * float(cp)
				var id: int = entry
				while not strained and parent.has(id):
					var pid: int = parent[id]
					strained = strain_edge.has(_edge_key(id, pid))
					id = pid
		if state == SHED:
			shed_ids.append(uid)
		elif state == UNCONNECTED:
			unconnected_ids.append(uid)
		rooms_out[uid] = {"state": state, "conduit": r["conduit"], "plant": plant, "path_len": r["len"],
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
