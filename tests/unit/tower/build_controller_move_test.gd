extends GdUnitTestSuite
## BuildController MOVE tool: pick up, put down, refusals, Esc / right click / tool-change cancel, touch confirm.
## Story type: Logic (BLOCKING). Drives the controller's internals like build_controller_escape_test.

const R := TowerModel.Result


func _main() -> Main:
	var m: Main = auto_free(load("res://src/main.tscn").instantiate())
	add_child(m)
	return m


## Ctl with floors 1 and 2 across the lobby and an office on floor 1; returns the office uid via `out`.
func _setup(m: Main, out: Array) -> BuildController:
	var ctl: BuildController = m.get_node("%BuildController")
	var mod: TowerModel = m.model
	mod.funds = 100000000
	var x: int = mod.catalog.start_lobby_x
	for f: int in [1, 2]:
		mod.place_many("floor", TowerFixtures.row(x, f, mod.catalog.start_lobby_width))
	assert_int(mod.place("office", Vector2i(x, 1))).is_equal(R.OK)
	out.append(mod.placement_at(Vector2i(x, 1)).uid)
	return ctl


func test_tool_move_is_appended_as_four() -> void:
	assert_int(BuildController.Tool.MOVE).is_equal(4)
	assert_int(BuildController.Tool.PAN).is_equal(3)


func test_pick_up_then_put_down_moves_for_free() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	var uid: int = out[0]
	var x: int = m.model.catalog.start_lobby_x
	var funds: int = m.model.funds
	var picked: Array = []
	var moves: Array = []
	ctl.move_picked_up.connect(func(u: int) -> void: picked.append(u))
	ctl.moved.connect(func(u: int, a: Vector2i, b: Vector2i) -> void: moves.append([u, a, b]))
	ctl.select_tool(BuildController.Tool.MOVE)
	assert_bool(ctl.is_moving()).is_false()
	assert_bool(ctl._pick_up_at(Vector2i(x + 2, 1))).is_true()
	assert_bool(ctl.is_moving()).is_true()
	assert_array(picked).is_equal([uid])
	ctl._hover = Vector2i(x + 10 + 4, 2)  # office is 9 wide: anchor = hover.x - 4
	assert_bool(ctl._try_move()).is_true()
	assert_bool(ctl.is_moving()).is_false()
	assert_int(ctl.tool).is_equal(BuildController.Tool.MOVE)
	assert_object(m.model.placement(uid).cell).is_equal(Vector2i(x + 10, 2))
	assert_int(m.model.funds).is_equal(funds)
	assert_array(moves).has_size(1)
	assert_object(moves[0][1]).is_equal(Vector2i(x, 1))
	assert_object(moves[0][2]).is_equal(Vector2i(x + 10, 2))


func test_pick_up_nothing_does_not_carry() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	ctl.select_tool(BuildController.Tool.MOVE)
	assert_bool(ctl._pick_up_at(Vector2i(m.model.catalog.start_lobby_x + 40, 2))).is_false()
	assert_bool(ctl.is_moving()).is_false()


func test_pick_up_lift_is_denied_not_movable() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	# +40 keeps clear of the starter core (plants and Utility Shaft occupy the left of the lobby run on a new game).
	var x: int = m.model.catalog.start_lobby_x + 40
	assert_int(m.model.place_shaft("lift", Vector2i(x, 0), 3)).is_equal(R.OK)
	var denied: Array = []
	ctl.build_denied.connect(func(r: int) -> void: denied.append(r))
	ctl.select_tool(BuildController.Tool.MOVE)
	assert_bool(ctl._pick_up_at(Vector2i(x, 1))).is_false()
	assert_bool(ctl.is_moving()).is_false()
	assert_array(denied).is_equal([R.NOT_MOVABLE])


func test_refused_drop_keeps_carrying_and_changes_nothing() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	var uid: int = out[0]
	var x: int = m.model.catalog.start_lobby_x
	var denied: Array = []
	ctl.build_denied.connect(func(r: int) -> void: denied.append(r))
	ctl.select_tool(BuildController.Tool.MOVE)
	ctl._pick_up_at(Vector2i(x, 1))
	ctl._hover = Vector2i(x + 4, 3)  # floor 3 has no slab
	assert_bool(ctl._try_move()).is_false()
	assert_bool(ctl.is_moving()).is_true()
	assert_array(denied).is_equal([R.NO_FLOOR])
	assert_object(m.model.placement(uid).cell).is_equal(Vector2i(x, 1))


func test_escape_cancels_carry_and_keeps_move_tool() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	var uid: int = out[0]
	var x: int = m.model.catalog.start_lobby_x
	var cancelled: Array = []
	ctl.move_cancelled.connect(func(u: int) -> void: cancelled.append(u))
	ctl.select_tool(BuildController.Tool.MOVE)
	ctl._pick_up_at(Vector2i(x, 1))
	assert_bool(ctl.esc_would_consume()).is_true()
	assert_bool(ctl.handle_escape()).is_true()
	assert_bool(ctl.is_moving()).is_false()
	assert_int(ctl.tool).is_equal(BuildController.Tool.MOVE)
	assert_array(cancelled).is_equal([uid])
	assert_object(m.model.placement(uid).cell).is_equal(Vector2i(x, 1))
	# A second Esc leaves the tool.
	assert_bool(ctl.handle_escape()).is_true()
	assert_int(ctl.tool).is_equal(BuildController.Tool.INSPECT)


func test_right_click_path_cancels_carry() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	ctl.select_tool(BuildController.Tool.MOVE)
	ctl._pick_up_at(Vector2i(m.model.catalog.start_lobby_x, 1))
	ctl._cancel_or_exit()  # what a right click calls
	assert_bool(ctl.is_moving()).is_false()
	assert_int(ctl.tool).is_equal(BuildController.Tool.MOVE)


func test_changing_tool_cancels_carry() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	var cancelled: Array = []
	ctl.move_cancelled.connect(func(u: int) -> void: cancelled.append(u))
	ctl.select_tool(BuildController.Tool.MOVE)
	ctl._pick_up_at(Vector2i(m.model.catalog.start_lobby_x, 1))
	ctl.select_tool(BuildController.Tool.BULLDOZE)
	assert_bool(ctl.is_moving()).is_false()
	assert_array(cancelled).is_equal([out[0]])


func test_carried_placement_destroyed_cancels_carry() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	ctl.select_tool(BuildController.Tool.MOVE)
	ctl._pick_up_at(Vector2i(m.model.catalog.start_lobby_x, 1))
	assert_bool(m.model.destroy_placement(out[0])).is_true()
	assert_bool(ctl.is_moving()).is_false()


func test_pending_info_for_move_is_free() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	var x: int = m.model.catalog.start_lobby_x
	ctl.select_tool(BuildController.Tool.MOVE)
	ctl._pick_up_at(Vector2i(x, 1))
	ctl._hover = Vector2i(x + 14, 2)
	ctl._set_pending(true)
	var info := ctl.pending_info()
	assert_bool(info["valid"]).is_true()
	assert_int(info["cost"]).is_equal(0)
	assert_int(info["count"]).is_equal(1)
	ctl._hover = Vector2i(x + 14, 3)
	info = ctl.pending_info()
	assert_bool(info["valid"]).is_false()
	assert_str(info["reason"]).is_equal(TowerModel.result_text(R.NO_FLOOR))
	assert_int(info["cost"]).is_equal(0)


func test_confirm_moves_for_free() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	var x: int = m.model.catalog.start_lobby_x
	var funds: int = m.model.funds
	ctl.select_tool(BuildController.Tool.MOVE)
	ctl._pick_up_at(Vector2i(x, 1))
	ctl._hover = Vector2i(x + 14, 2)
	ctl._set_pending(true)
	assert_bool(ctl.confirm()).is_true()
	assert_bool(ctl.has_pending()).is_false()
	assert_bool(ctl.is_moving()).is_false()
	assert_object(m.model.placement(out[0]).cell).is_equal(Vector2i(x + 10, 2))
	assert_int(m.model.funds).is_equal(funds)


func test_denied_confirm_stays_pending_and_carrying() -> void:
	var m := _main()
	await await_idle_frame()
	var out: Array = []
	var ctl := _setup(m, out)
	var x: int = m.model.catalog.start_lobby_x
	ctl.select_tool(BuildController.Tool.MOVE)
	ctl._pick_up_at(Vector2i(x, 1))
	ctl._hover = Vector2i(x + 14, 3)
	ctl._set_pending(true)
	assert_bool(ctl.confirm()).is_false()
	assert_bool(ctl.has_pending()).is_true()
	assert_bool(ctl.is_moving()).is_true()
