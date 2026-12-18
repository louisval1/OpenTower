extends GdUnitTestSuite
## Trunk edges and expansion (ADR-0001 addendum "Trunk rule and sizing"). Story type: Logic (BLOCKING).
## The horizontal run from a live plant to a riser carries the plant's capacity; per-floor branches keep cap_branch.

const U: String = "power"
const SERVED: int = UtilitySolver.SERVED
const SHED: int = UtilitySolver.SHED
const BRANCH_CAP: int = 60
const RISER_CAP: int = 300
const PLANT_CAP: int = 400


func _cfg() -> UtilityConfig:
	return UtilityConfig.from_dict({
		"plant_cap": {"power": PLANT_CAP}, "cap_riser": {"power": RISER_CAP}, "cap_branch": {"power": BRANCH_CAP}})


func _plant(uid: int, cell: Vector2i, cap: int = PLANT_CAP) -> Dictionary:
	return {"uid": uid, "cell": cell, "capacity": cap, "live": true}


func _room(uid: int, cell: Vector2i, load: int) -> Dictionary:
	return {"uid": uid, "cells": [cell], "load": load}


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


func _solve(plants: Array, branch: Array, riser: Array, rooms: Array) -> Dictionary:
	return UtilitySolver.solve_utility(U, {"plants": plants, "branch": branch, "riser": riser, "rooms": rooms}, _cfg())


func _state(res: Dictionary, uid: int) -> int:
	return int(res["rooms"][uid]["state"])


func test_trunk_edge_cap_equals_plant_capacity_not_branch_cap() -> void:
	# Plant (0,0), trunk along floor 0 to the riser at x=5, room at the top of the riser drawing 200 > cap_branch 60.
	var res: Dictionary = _solve([_plant(1, Vector2i(0, 0))], _row(0, 5, 0), _col(5, 0, 2), [_room(1, Vector2i(5, 2), 200)])
	assert_int(_state(res, 1)).is_equal(SERVED)
	var trunk_edge: Dictionary = res["edges"][UtilitySolver._edge_key(LineNetwork.cell_id(Vector2i(0, 0)), LineNetwork.cell_id(Vector2i(1, 0)))]
	assert_int(trunk_edge["cap"]).is_equal(PLANT_CAP)
	assert_int(trunk_edge["load"]).is_equal(200)


func test_trunk_still_bounded_by_plant_capacity() -> void:
	var res: Dictionary = _solve([_plant(1, Vector2i(0, 0))], _row(0, 5, 0), _col(5, 0, 2), [_room(1, Vector2i(5, 2), PLANT_CAP + 1)])
	assert_int(_state(res, 1)).is_equal(SHED)


func test_floor_branch_off_riser_still_sheds_above_cap_branch() -> void:
	var branch: Array = _row(0, 5, 0) + _row(5, 8, 2)
	var rooms: Array = [_room(1, Vector2i(8, 2), BRANCH_CAP + 10), _room(2, Vector2i(7, 2), BRANCH_CAP - 10)]
	var res: Dictionary = _solve([_plant(1, Vector2i(0, 0))], branch, _col(5, 0, 2), rooms)
	assert_int(_state(res, 1)).is_equal(SHED)
	assert_int(_state(res, 2)).is_equal(SERVED)


func test_branch_without_riser_is_not_a_trunk() -> void:
	var res: Dictionary = _solve([_plant(1, Vector2i(0, 0))], _row(0, 5, 0), [],
			[_room(1, Vector2i(5, 0), BRANCH_CAP + 10), _room(2, Vector2i(3, 0), BRANCH_CAP - 10)])
	assert_int(_state(res, 1)).is_equal(SHED)
	assert_int(_state(res, 2)).is_equal(SERVED)


func test_second_power_station_on_same_row_adds_capacity_and_shares_load() -> void:
	var branch: Array = _row(0, 10, 0)
	var riser: Array = _col(5, 0, 2)
	var rooms: Array = [_room(1, Vector2i(5, 1), 300), _room(2, Vector2i(5, 2), 300)]
	# Rooms at the riser: with one plant 600 > 400 so one is shed.
	var one: Dictionary = _solve([_plant(1, Vector2i(0, 0))], branch, riser, rooms)
	assert_int(_state(one, 1) + _state(one, 2)).is_equal(SERVED + SHED)
	# Second plant on the same row: capacity 800 total; load is shared across both plants.
	var rooms_split: Array = [_room(1, Vector2i(2, 0), 300), _room(2, Vector2i(8, 0), 300)]
	var two: Dictionary = _solve([_plant(1, Vector2i(0, 0)), _plant(2, Vector2i(10, 0))], branch, riser, rooms_split)
	assert_int(_state(two, 1)).is_equal(SERVED)
	assert_int(_state(two, 2)).is_equal(SERVED)
	assert_int(two["plants"][1]["load"]).is_equal(300)
	assert_int(two["plants"][2]["load"]).is_equal(300)
	var single: Dictionary = _solve([_plant(1, Vector2i(0, 0))], branch, riser, rooms_split)
	assert_int(_state(single, 1) + _state(single, 2)).is_equal(SERVED + SHED)


func test_second_shaft_adds_riser_capacity() -> void:
	var plant: Dictionary = _plant(1, Vector2i(0, 0), 1000)
	var branch: Array = _row(0, 15, 0)
	# One shaft at x=5: two rooms of 200 up the same riser exceed riser cap 300 -> one shed.
	var one: Dictionary = _solve([plant], branch, _col(5, 0, 3), [_room(1, Vector2i(5, 3), 200), _room(2, Vector2i(5, 2), 200)])
	assert_int(_state(one, 1) + _state(one, 2)).is_equal(SERVED + SHED)
	# A second shaft at x=15 with its own riser: the room beyond the first riser's cap is served via the second.
	var two: Dictionary = _solve([plant], branch, _col(5, 0, 3) + _col(15, 0, 3), [_room(1, Vector2i(5, 3), 200), _room(2, Vector2i(15, 3), 200)])
	assert_int(_state(two, 1)).is_equal(SERVED)
	assert_int(_state(two, 2)).is_equal(SERVED)
	assert_int(two["plants"][1]["load"]).is_equal(400)


# --- Overflow to other plants (ADR-0001 addendum "Overflow") ---

func test_overflow_serves_room_via_second_plant_when_nearest_is_full() -> void:
	# Plant 1 at x=0 (cap 40) is nearest to all three rooms; plant 2 at x=10 has spare capacity.
	var rooms: Array = [_room(1, Vector2i(1, 0), 20), _room(2, Vector2i(2, 0), 20), _room(3, Vector2i(3, 0), 20)]
	var res: Dictionary = _solve([_plant(1, Vector2i(0, 0), 40), _plant(2, Vector2i(10, 0), 40)], _row(0, 10, 0), [], rooms)
	assert_int(_state(res, 1)).is_equal(SERVED)
	assert_int(_state(res, 2)).is_equal(SERVED)
	assert_int(_state(res, 3)).is_equal(SERVED)
	assert_int(res["rooms"][3]["plant"]).is_equal(2)


func test_overflow_shares_load_between_plants() -> void:
	var rooms: Array = [_room(1, Vector2i(1, 0), 20), _room(2, Vector2i(2, 0), 20), _room(3, Vector2i(3, 0), 20)]
	var res: Dictionary = _solve([_plant(1, Vector2i(0, 0), 40), _plant(2, Vector2i(10, 0), 40)], _row(0, 10, 0), [], rooms)
	assert_int(res["plants"][1]["load"]).is_equal(40)
	assert_int(res["plants"][2]["load"]).is_equal(20)
	assert_int(_state(res, 3)).is_equal(SERVED)


func test_overflow_leaves_room_shed_when_every_plant_is_full() -> void:
	var rooms: Array = [_room(1, Vector2i(1, 0), 20), _room(2, Vector2i(9, 0), 20), _room(3, Vector2i(2, 0), 20)]
	var res: Dictionary = _solve([_plant(1, Vector2i(0, 0), 20), _plant(2, Vector2i(10, 0), 20)], _row(0, 10, 0), [], rooms)
	assert_int(_state(res, 1)).is_equal(SERVED)
	assert_int(_state(res, 2)).is_equal(SERVED)
	assert_int(_state(res, 3)).is_equal(SHED)


func test_overflow_still_reports_unconnected_room() -> void:
	var rooms: Array = [_room(1, Vector2i(1, 0), 10), _room(2, Vector2i(5, 3), 10)]
	var res: Dictionary = _solve([_plant(1, Vector2i(0, 0)), _plant(2, Vector2i(10, 0))], _row(0, 10, 0), [], rooms)
	assert_int(_state(res, 1)).is_equal(SERVED)
	assert_int(_state(res, 2)).is_equal(UtilitySolver.UNCONNECTED)


func test_overflow_is_deterministic_with_three_plants_shuffled() -> void:
	var plants: Array = [_plant(1, Vector2i(0, 0), 40), _plant(2, Vector2i(6, 0), 40), _plant(3, Vector2i(12, 0), 40)]
	var rooms: Array = []
	for i: int in 12:
		rooms.append(_room(i + 1, Vector2i(i, 0), 20))
	var branch: Array = _row(0, 12, 0)
	var base: String = var_to_str(_solve(plants, branch, [], rooms))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for n: int in 100:
		var p: Array = plants.duplicate()
		var r: Array = rooms.duplicate()
		var b: Array = branch.duplicate()
		for arr: Array in [p, r, b]:
			for i: int in range(arr.size() - 1, 0, -1):
				var j: int = rng.randi_range(0, i)
				var t: Variant = arr[i]
				arr[i] = arr[j]
				arr[j] = t
		assert_str(var_to_str(_solve(p, b, [], r))).is_equal(base)
