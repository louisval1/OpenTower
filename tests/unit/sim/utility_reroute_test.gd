extends GdUnitTestSuite
## Solver reroute (UtilitySolver residual search): a room whose BFS-tree path crosses a full edge is served over a longer
## route with spare capacity instead of being shed. Story type: Logic (BLOCKING).

const U: String = "power"


func _cfg(budget: int = 64) -> UtilityConfig:
	return UtilityConfig.from_dict({"plant_cap": {"power": 1000}, "cap_riser": {"power": 1600},
			"cap_branch": {"power": 400}, "reroute_budget": budget})


func _row(x0: int, x1: int, f: int) -> Array:
	var out: Array = []
	for x: int in range(x0, x1 + 1):
		out.append(Vector2i(x, f))
	return out


## Plant (0,0); riser x=0 floors 0..2; short route up x=0 then floor 2 branch x0..5 (room R's left port is x=5);
## long route: floor 1 branch x0..6 and (if `long_tie`) a riser x=6 floors 1..2 reaching R's end cell (6,2).
## Room 1 (load `fill`, x=4 floor 2) saturates the first floor-2 edge; room 2 (load 3, x 6..7 floor 2) is the subject.
func _solve(long_tie: bool, fill: int, budget: int = 64) -> Dictionary:
	var riser: Array = [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)]
	if long_tie:
		riser.append_array([Vector2i(6, 1), Vector2i(6, 2)])
	var branch: Array = _row(0, 5, 2) + _row(0, 6, 1)
	return UtilitySolver.solve_utility(U, {"plants": [{"uid": 9, "cell": Vector2i(0, 0)}], "branch": branch,
			"riser": riser, "rooms": [
				{"uid": 1, "cells": [Vector2i(4, 2)], "load": fill},
				{"uid": 2, "cells": _row(6, 7, 2), "load": 3}]}, _cfg(budget))


func _over_cap(res: Dictionary) -> int:
	var n: int = 0
	for key: Variant in res["edges"]:
		var e: Dictionary = res["edges"][key]
		if int(e["load"]) > int(e["cap"]):
			n += 1
	return n


func test_full_tie_reroutes_over_longer_parallel_tie() -> void:
	var res: Dictionary = _solve(true, 398)
	assert_int(int(res["rooms"][1]["state"])).is_equal(UtilitySolver.SERVED)
	assert_int(int(res["rooms"][2]["state"])).is_equal(UtilitySolver.SERVED)
	assert_int(int(res["rooms"][2]["path_len"])).is_equal(8)  # the long way; the short one is 7
	assert_int(_over_cap(res)).is_equal(0)
	assert_int(int(res["plants"][9]["load"])).is_equal(401)


func test_without_the_longer_tie_the_room_is_still_shed() -> void:
	var res: Dictionary = _solve(false, 398)
	assert_int(int(res["rooms"][1]["state"])).is_equal(UtilitySolver.SERVED)
	assert_int(int(res["rooms"][2]["state"])).is_equal(UtilitySolver.SHED)
	assert_int(_over_cap(res)).is_equal(0)


func test_budget_zero_keeps_the_old_shed() -> void:
	assert_int(int(_solve(true, 398, 0)["rooms"][2]["state"])).is_equal(UtilitySolver.SHED)


func test_unsaturated_network_identical_with_knob_off() -> void:
	var on: Dictionary = _solve(true, 10)
	var off: Dictionary = _solve(true, 10, 0)
	assert_str(var_to_str(on)).is_equal(var_to_str(off))
	assert_int(int(on["rooms"][2]["path_len"])).is_equal(7)
