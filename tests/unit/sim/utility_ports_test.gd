extends GdUnitTestSuite
## Port connection rule (design/utilities/12-routing-and-connections.md s2). Story type: Logic (BLOCKING).

const U: String = "power"
const SERVED: int = UtilitySolver.SERVED
const NONE: int = UtilitySolver.UNCONNECTED


func _cfg(reach: int = 0) -> UtilityConfig:
	return UtilityConfig.from_dict({"plant_cap": {"power": 400}, "cap_riser": {"power": 300},
			"cap_branch": {"power": 60}, "tap_reach": reach})


func _row(x0: int, x1: int, f: int) -> Array:
	var out: Array = []
	for x: int in range(x0, x1 + 1):
		out.append(Vector2i(x, f))
	return out


## Room uid 1 is 5 wide, x 10..14, floors given; plant at (0,0), trunk branch x 0..`to` on floor 0.
func _state(branch: Array, riser: Array, floors: Array, reach: int = 0) -> int:
	var cells: Array = []
	for f: int in floors:
		cells.append_array(_row(10, 14, f))
	var res: Dictionary = UtilitySolver.solve_utility(U, {"plants": [{"uid": 9, "cell": Vector2i(0, 0), "capacity": 400}],
			"branch": branch, "riser": riser, "rooms": [{"uid": 1, "cells": cells, "load": 5}]}, _cfg(reach))
	return int(res["rooms"][1]["state"])


func test_mid_room_dead_end_is_not_connected() -> void:
	# A line cannot enter a room without crossing its end port, so a mid-room dead end is an island under the middle.
	assert_int(_state(_row(0, 8, 0) + _row(11, 12, 0), [], [0])).is_equal(NONE)


func test_end_port_is_connected() -> void:
	assert_int(_state(_row(0, 10, 0), [], [0])).is_equal(SERVED)
	assert_int(_state(_row(0, 14, 0), [], [0])).is_equal(SERVED)


func test_outside_port_is_connected() -> void:
	assert_int(_state(_row(0, 9, 0), [], [0])).is_equal(SERVED)
	assert_int(_state(_row(0, 15, 0), [], [0])).is_equal(SERVED)
	assert_int(_state(_row(0, 8, 0), [], [0])).is_equal(NONE)


func test_tap_reach_one_extends_ports() -> void:
	assert_int(_state(_row(0, 8, 0), [], [0], 0)).is_equal(NONE)
	assert_int(_state(_row(0, 8, 0), [], [0], 1)).is_equal(SERVED)


func test_riser_beside_room_connects_through_shaft_cell() -> void:
	# Riser column at x=9 (outside port), trunk to it on floor 0, room on floor 2.
	var riser: Array = [Vector2i(9, 0), Vector2i(9, 1), Vector2i(9, 2)]
	assert_int(_state(_row(0, 9, 0), riser, [2])).is_equal(SERVED)


func test_multi_floor_room_counts_ports_on_any_floor() -> void:
	# Floors 0 and 1; the line meets the port on floor 1 via a riser at x=9.
	var riser: Array = [Vector2i(9, 0), Vector2i(9, 1)]
	assert_int(_state(_row(0, 9, 0), riser, [0, 1])).is_equal(SERVED)
	# Mid-room only on both floors: not connected.
	assert_int(_state(_row(0, 8, 0) + _row(11, 12, 0), [], [0, 1])).is_equal(NONE)


func test_port_cells_two_per_end_per_floor() -> void:
	var ports: Array[Vector2i] = UtilitySolver.port_cells(_row(10, 14, 3))
	assert_array(ports).is_equal([Vector2i(9, 3), Vector2i(10, 3), Vector2i(14, 3), Vector2i(15, 3)])


func _model() -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	m.funds = 100000000
	m.place_many("lobby", TowerFixtures.row(30, 0, 60))
	m.place_many("floor", TowerFixtures.row(30, 1, 60))
	m.place_many("floor", TowerFixtures.row(30, -1, 60))
	return m


func _on_port(m: TowerModel, p: TowerModel.Placement, u: String) -> bool:
	var foot: Array = []
	for x: int in range(p.cell.x, p.cell.x + p.width):
		foot.append(Vector2i(x, p.cell.y))
	for c: Vector2i in UtilitySolver.port_cells(foot):
		if m.lines.has_cell(u, LineNetwork.BRANCH, c) or m.lines.has_cell(u, LineNetwork.RISER, c):
			return true
	return false


func test_auto_branch_reaches_a_port() -> void:
	var m: TowerModel = _model()
	assert_int(m.place_shaft("utility_shaft", Vector2i(35, -1), 3)).is_equal(TowerModel.Result.OK)
	var risers: Array[Vector2i] = [Vector2i(35, -1), Vector2i(35, 0), Vector2i(35, 1)]
	m.add_line_cells("power", LineNetwork.RISER, risers)
	m.add_line_cells("water", LineNetwork.RISER, risers)
	assert_int(m.place("office", Vector2i(40, 1))).is_equal(TowerModel.Result.OK)
	var p: TowerModel.Placement = m.placement_at(Vector2i(40, 1))
	assert_bool(m.lines.has_cell("power", LineNetwork.BRANCH, Vector2i(39, 1))).is_true()
	assert_bool(_on_port(m, p, "power")).is_true()
	assert_bool(_on_port(m, p, "water")).is_true()


func test_load_pass_extends_mid_room_dead_end_free() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("office", Vector2i(40, 1))).is_equal(TowerModel.Result.OK)
	m.lines.add_cell("power", LineNetwork.BRANCH, Vector2i(42, 1))  # old save: dead end under the room
	var funds: int = m.funds
	assert_bool(m.load_dict(m.to_dict())).is_true()
	var p: TowerModel.Placement = m.placement_at(Vector2i(40, 1))
	assert_bool(_on_port(m, p, "power")).is_true()
	assert_bool(m.lines.has_cell("power", LineNetwork.BRANCH, Vector2i(40, 1))).is_true()
	assert_int(m.funds).is_equal(funds)
	assert_int(m.extend_mid_room_stubs()).is_equal(0)  # idempotent
	assert_bool(m.lines.has_cell("water", LineNetwork.BRANCH, Vector2i(42, 1))).is_false()


func test_ports_api_and_open_ends() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("office", Vector2i(40, 1))).is_equal(TowerModel.Result.OK)
	var uid: int = m.placement_at(Vector2i(40, 1)).uid
	m.lines.add_cell("power", LineNetwork.BRANCH, Vector2i(30, 1))
	m.lines.add_cell("power", LineNetwork.BRANCH, Vector2i(31, 1))
	m.lines.add_cell("power", LineNetwork.BRANCH, Vector2i(41, 1))  # lone stub under the room: an open end
	m.lines.add_cell("power", LineNetwork.BRANCH, Vector2i(39, 1))  # sits on a port: not an open end
	var svc: UtilityService = UtilityService.new(m, m.lines.config)
	var ports: Array[Vector2i] = svc.ports_of(uid)
	assert_bool(ports.has(Vector2i(39, 1))).is_true()
	assert_bool((svc.ports(uid, "power")["lit"] as Array).has(Vector2i(39, 1))).is_true()
	var ends: Array[Vector2i] = svc.open_ends("power")
	assert_bool(ends.has(Vector2i(30, 1))).is_true()
	assert_bool(ends.has(Vector2i(31, 1))).is_true()
	assert_bool(ends.has(Vector2i(41, 1))).is_true()
	assert_bool(ends.has(Vector2i(39, 1))).is_false()
