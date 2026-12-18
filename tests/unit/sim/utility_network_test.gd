extends GdUnitTestSuite
## UN1 solver (design/utilities/01-systems.md s4-5, s11; ADR-0001 P2). Story type: Logic (BLOCKING).

const U: String = "power"
const SERVED: int = UtilitySolver.SERVED
const SHED: int = UtilitySolver.SHED
const NONE: int = UtilitySolver.UNCONNECTED


func _cfg() -> UtilityConfig:
	## Explicit fixture from the doc's example numbers (01-systems.md s11), independent of
	## assets/data/utilities.json tuning. Fresh object per call; the shared default is never touched.
	return UtilityConfig.from_dict({
		"plant_cap": {"power": 400, "water": 400},
		"cap_riser": {"power": 300, "water": 300},
		"cap_branch": {"power": 60, "water": 60},
	})


func _room(uid: int, cell: Vector2i, load: int) -> Dictionary:
	return {"uid": uid, "cells": [cell], "load": load}


func _block(plants: Array, branch: Array, riser: Array, rooms: Array) -> Dictionary:
	return {"plants": plants, "branch": branch, "riser": riser, "rooms": rooms}


func _plant(uid: int, cell: Vector2i, cap: int = 400, live: bool = true) -> Dictionary:
	return {"uid": uid, "cell": cell, "capacity": cap, "live": live}


func _row(x0: int, x1: int, floor_: int) -> Array:
	var out: Array = []
	for x: int in range(x0, x1 + 1):
		out.append(Vector2i(x, floor_))
	return out


func _col(x: int, f0: int, f1: int) -> Array:
	var out: Array = []
	for f: int in range(f0, f1 + 1):
		out.append(Vector2i(x, f))
	return out


func _run(block: Dictionary) -> Dictionary:
	return UtilitySolver.solve_utility(U, block, _cfg())


func _state(res: Dictionary, uid: int) -> int:
	return int(((res["rooms"] as Dictionary)[uid] as Dictionary)["state"])


## Plant at (0,0), branch along floor 0 to x=5.
func _simple(rooms: Array, branch: Array = []) -> Dictionary:
	return _block([_plant(1, Vector2i(0, 0))], branch if not branch.is_empty() else _row(0, 5, 0), [], rooms)


func test_connected_iff_conduit_under_footprint() -> void:
	var res: Dictionary = _run(_simple([_room(1, Vector2i(3, 0), 5), _room(2, Vector2i(3, 1), 5)]))
	assert_int(_state(res, 1)).is_equal(SERVED)
	assert_int(_state(res, 2)).is_equal(NONE)
	assert_bool(res["rooms"][2]["conduit"]).is_false()


func test_gap_disconnects_conduit_but_no_path() -> void:
	var branch: Array = _row(0, 2, 0) + _row(4, 6, 0)
	var res: Dictionary = _run(_simple([_room(1, Vector2i(5, 0), 5)], branch))
	assert_int(_state(res, 1)).is_equal(NONE)
	assert_bool(res["rooms"][1]["conduit"]).is_true()  ## DEAD, not NONE, for P3


func test_loop_survives_one_cut() -> void:
	# Two risers x=0 and x=4 bridged by branches on floors 0 and 3; plant at (0,0).
	var riser: Array = _col(0, 0, 3) + _col(4, 0, 3)
	var branch: Array = _row(0, 4, 0) + _row(0, 4, 3)
	var rooms: Array = [_room(1, Vector2i(4, 3), 5)]
	assert_int(_state(_run(_block([_plant(1, Vector2i(0, 0))], branch, riser, rooms)), 1)).is_equal(SERVED)
	var cut: Array = branch.duplicate()
	cut.erase(Vector2i(2, 0))  ## floor-0 bridge cut: path goes up x=0, across floor 3
	assert_int(_state(_run(_block([_plant(1, Vector2i(0, 0))], cut, riser, rooms)), 1)).is_equal(SERVED)
	cut.erase(Vector2i(2, 3))  ## second cut disconnects
	assert_int(_state(_run(_block([_plant(1, Vector2i(0, 0))], cut, riser, rooms)), 1)).is_equal(NONE)


func test_two_floor_room_uses_shortest_entry() -> void:
	var riser: Array = _col(0, 0, 4)
	var room: Dictionary = {"uid": 1, "cells": [Vector2i(0, 3), Vector2i(0, 4)], "load": 10}
	var res: Dictionary = _run(_block([_plant(1, Vector2i(0, 0))], [Vector2i(0, 0)], riser, [room]))
	assert_int(_state(res, 1)).is_equal(SERVED)
	assert_int(res["rooms"][1]["path_len"]).is_equal(3)


func test_erase_turns_room_none() -> void:
	var rooms: Array = [_room(1, Vector2i(2, 0), 5)]
	assert_int(_state(_run(_simple(rooms)), 1)).is_equal(SERVED)
	var res: Dictionary = _run(_simple(rooms, [Vector2i(0, 0), Vector2i(1, 0)]))
	assert_int(_state(res, 1)).is_equal(NONE)
	assert_bool(res["rooms"][1]["conduit"]).is_false()


func _worked_block(offices: int) -> Dictionary:
	var rooms: Array = []
	for i: int in range(23):  ## 230 demand on floors 1..11
		rooms.append(_room(100 + i, Vector2i(0, 1 + i % 11), 10))
	for i: int in range(offices):  ## offices (load 4) topmost
		rooms.append(_room(200 + i, Vector2i(0, 12), 4))
	return _block([_plant(1, Vector2i(0, 0))], [Vector2i(0, 0)], _col(0, 0, 12), rooms)


func test_worked_example_under_riser_cap_all_served() -> void:
	var res: Dictionary = _run(_worked_block(0))
	for uid: int in (res["rooms"] as Dictionary):
		assert_int(_state(res, uid)).is_equal(SERVED)
	assert_int(res["plants"][1]["load"]).is_equal(230)


func test_worked_example_330_sheds_8_offices_to_298() -> void:
	var res: Dictionary = _run(_worked_block(25))
	var shed: Array = []
	for uid: int in (res["rooms"] as Dictionary):
		if _state(res, uid) == SHED:
			shed.append(uid)
	shed.sort()
	assert_array(shed).is_equal([217, 218, 219, 220, 221, 222, 223, 224])  ## 8 highest uids shed
	assert_int(res["plants"][1]["load"]).is_equal(298)
	var max_edge: int = 0
	for k: int in (res["edges"] as Dictionary):
		max_edge = maxi(max_edge, int(res["edges"][k]["load"]))
	assert_int(max_edge).is_equal(298)
	assert_bool(res["rooms"][100]["strained"]).is_true()  ## 298 / 300 >= 0.9


func test_second_plant_adds_nothing_when_riser_is_the_limit() -> void:
	var b: Dictionary = _worked_block(25)
	(b["plants"] as Array).append(_plant(2, Vector2i(0, 0)))  ## same cell: lower uid keeps the node
	var res: Dictionary = _run(b)
	assert_int(res["plants"][1]["load"]).is_equal(298)
	assert_int(res["plants"][2]["load"]).is_equal(0)


func test_tie_by_uid_lower_uid_served() -> void:
	var rooms: Array = [_room(7, Vector2i(2, 0), 40), _room(3, Vector2i(2, 0), 40)]  ## branch cap 60: one fits
	var res: Dictionary = _run(_simple(rooms))
	assert_int(_state(res, 3)).is_equal(SERVED)
	assert_int(_state(res, 7)).is_equal(SHED)


func test_unconnected_versus_shed() -> void:
	var rooms: Array = [_room(1, Vector2i(2, 0), 50), _room(2, Vector2i(2, 0), 50), _room(3, Vector2i(2, 5), 1)]
	var res: Dictionary = _run(_simple(rooms))
	assert_int(_state(res, 1)).is_equal(SERVED)
	assert_int(_state(res, 2)).is_equal(SHED)
	assert_int(_state(res, 3)).is_equal(NONE)
	assert_str(res["digest"]).is_equal("power|shed:2|none:3;")


func test_small_room_still_admitted_after_a_shed() -> void:
	var rooms: Array = [_room(1, Vector2i(1, 0), 50), _room(2, Vector2i(2, 0), 20), _room(3, Vector2i(3, 0), 10)]
	var res: Dictionary = _run(_simple(rooms))  ## 50 ok, 20 would make 70 > 60, 10 fits
	assert_int(_state(res, 2)).is_equal(SHED)
	assert_int(_state(res, 3)).is_equal(SERVED)


func test_plant_capacity_sheds() -> void:
	var b: Dictionary = _simple([_room(1, Vector2i(1, 0), 30), _room(2, Vector2i(1, 0), 30)])
	b["plants"] = [_plant(1, Vector2i(0, 0), 40)]
	var res: Dictionary = _run(b)
	assert_int(_state(res, 1)).is_equal(SERVED)
	assert_int(_state(res, 2)).is_equal(SHED)


func test_dead_plant_leaves_rooms_unconnected() -> void:
	var b: Dictionary = _simple([_room(1, Vector2i(1, 0), 5)])
	b["plants"] = [_plant(1, Vector2i(0, 0), 400, false)]
	var res: Dictionary = _run(b)
	assert_int(_state(res, 1)).is_equal(NONE)
	assert_bool(res["rooms"][1]["conduit"]).is_true()


func test_two_plants_nearest_wins_and_ties_go_to_lower_uid() -> void:
	var b: Dictionary = _block([_plant(2, Vector2i(0, 0)), _plant(1, Vector2i(6, 0))], _row(0, 6, 0), [],
			[_room(1, Vector2i(1, 0), 10), _room(2, Vector2i(5, 0), 10), _room(3, Vector2i(3, 0), 10)])
	var res: Dictionary = _run(b)
	assert_int(res["rooms"][1]["plant"]).is_equal(2)
	assert_int(res["rooms"][2]["plant"]).is_equal(1)
	assert_int(res["rooms"][3]["plant"]).is_equal(1)  ## equidistant: lower plant uid
	assert_int(res["plants"][1]["load"]).is_equal(20)
	assert_int(res["plants"][2]["load"]).is_equal(10)


func test_two_plants_share_load_past_one_branch_cap() -> void:
	var rooms: Array = [_room(1, Vector2i(1, 0), 50), _room(2, Vector2i(5, 0), 50)]
	var b: Dictionary = _block([_plant(1, Vector2i(0, 0)), _plant(2, Vector2i(6, 0))], _row(0, 6, 0), [], rooms)
	var res: Dictionary = _run(b)
	assert_int(_state(res, 1)).is_equal(SERVED)
	assert_int(_state(res, 2)).is_equal(SERVED)


func _shuffled(a: Array, rng: RandomNumberGenerator) -> Array:
	var out: Array = a.duplicate(true)
	for i: int in range(out.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out


func test_100_shuffles_give_identical_output() -> void:
	var b: Dictionary = _block([_plant(1, Vector2i(0, 0)), _plant(2, Vector2i(8, 0))],
			_row(0, 8, 0) + _row(0, 8, 4) + _row(0, 8, 8), _col(0, 0, 8) + _col(8, 0, 8), [])
	var rooms: Array = []
	for i: int in range(40):
		rooms.append(_room(10 + i, Vector2i(i % 9, (i * 3) % 9), 12 + i % 7))
	b["rooms"] = rooms
	var base: Dictionary = _run(b)
	var base_text: String = var_to_str(base)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for n: int in range(100):
		var s: Dictionary = {}
		for k: String in ["plants", "branch", "riser", "rooms"]:
			s[k] = _shuffled(b[k], rng)
		assert_str(var_to_str(_run(s))).is_equal(base_text)


func test_solve_digest_lists_all_utilities_sorted() -> void:
	var res: Dictionary = UtilitySolver.solve({"water": _simple([_room(1, Vector2i(2, 0), 90)]),
			"power": _simple([_room(1, Vector2i(2, 0), 5)])}, _cfg())
	assert_str(res["digest"]).is_equal("power|shed:|none:;water|shed:1|none:;")


func test_5000_cell_network_solves_fast() -> void:
	# 50 floors x 100 cells of branch, one riser column, 600 rooms.
	var branch: Array = []
	for f: int in range(50):
		branch.append_array(_row(0, 99, f))
	var rooms: Array = []
	for i: int in range(600):
		rooms.append(_room(i + 1, Vector2i((i * 7) % 100, i % 50), 3))
	var b: Dictionary = _block([_plant(1, Vector2i(0, 0), 4000)], branch, _col(0, 0, 49), rooms)
	assert_int((b["branch"] as Array).size()).is_equal(5000)
	var t0: int = Time.get_ticks_usec()
	var res: Dictionary = _run(b)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("utility solver 5000 cells: %.2f ms" % ms)
	assert_float(ms).is_less(200.0)  ## ADR budget 12 ms on a throttled tablet; generous for headless
	assert_int((res["rooms"] as Dictionary).size()).is_equal(600)
