class_name BuildController
extends Node
## Translates mouse and keyboard input into TowerModel build commands.
##
## Implements: design/GDD.md section 11 (tools, ghost placement, undo) for milestone 1.
## Structure and bulldoze tools drag along one floor row and apply on release; facilities
## place on click, centred horizontally on the cursor. Right click or Esc cancels an
## active drag; with no drag active it returns to the inspect tool.

## MOVE (appended, = 4): click a facility to pick it up, click a free spot to put it down for free.
## LINES (appended, = 5): press, drag axis-locked (vertical riser, horizontal branch), release builds utility lines.
enum Tool { INSPECT, PLACE, BULLDOZE, PAN, MOVE, LINES }

signal tool_changed(tool: int, def_id: String)
signal status_changed(text: String)
signal selection_changed(p: TowerModel.Placement)
## Emits the shaft placement uid when a lift is selected, -1 for anything else or no selection.
signal shaft_selected(shaft_uid: int)
## A build succeeded: def id, number placed and the def kind ("structure", "facility", "shaft").
signal placed(def_id: String, count: int, kind: String)
## Bulldoze removed `count` items.
signal bulldozed(count: int)
## A build attempt was refused; `result` is a TowerModel.Result.
signal build_denied(result: int)
## A build succeeded at `cell` (first cell of a drag). `floor` is cell.y. Feeds Hud.notify_placement_committed.
signal placement_committed(def_id: String, cell: Vector2i, floor: int)
## A build attempt was refused; `reason` is the player-facing text (TowerModel.result_text).
signal placement_rejected(def_id: String, reason: String)

## MOVE tool: a facility was picked up (uid of the carried placement).
signal move_picked_up(uid: int)
## MOVE tool: the carried facility was put down. `from_cell` / `to_cell` are the placement's stored cells
## (bottom-left) before and after.
signal moved(uid: int, from_cell: Vector2i, to_cell: Vector2i)
## MOVE tool: carrying was abandoned (Esc, right click, tool change, or the placement vanished).
signal move_cancelled(uid: int)
## LINES tool: the utility being drawn changed ("power" or "water").
signal lines_utility_changed(utility: String)
## Utility view entered (true) or left (false). The view arms the LINES tool and blocks room placement tools.
signal utility_view_changed(on: bool)
## LINES tool: a stroke built `count` cells of `layer` for `utility`.
signal lines_built(utility: String, layer: String, count: int)

## The hovered floor changed (feeds the HUD: `below` items are offered only on basement floors, spec m7 11 B1).
signal hover_floor_changed(floor: int)

## Pending placement (touch ghost awaiting Confirm) changed. `info` keys: valid (bool), reason (String), cost (int,
## negative = refund) and count (int). `active` false means no pending placement.
signal pending_changed(active: bool, info: Dictionary)

## Long-press on the world (touch): the HUD opens its detail card for this cell.
signal inspect_card_requested(cell: Vector2i)
## Touch tap landed on empty world (no facility, not HUD): the HUD closes its detail card.
signal inspect_card_dismissed

const TOUCH_CONFIG_PATH := "res://assets/data/touch_input.json"

var model: TowerModel
var view: TowerView
var camera: CameraRig
var catalog: FacilityCatalog

var tool: int = Tool.INSPECT
## True while the Utility view (design/utilities/12 s1) is on: lines are drawn and shown, the tower is dimmed,
## and PLACE / MOVE are refused. Ephemeral UI state, never saved.
var utility_view: bool = false
var def_id: String = ""

const DISMISS_GRACE_MS: int = 500
var _long_press_ms: int = -1  ## Ticks of the last long-press, -1 none.
var _over_ui: bool = false
var _hover: Vector2i = Vector2i.ZERO
var _has_hover: bool = false
var _last_hover_floor: int = -2147483648  ## last floor sent through hover_floor_changed
var _hover_pinned: bool = false
var _dragging: bool = false
var _drag_start: Vector2i
var _panning: bool = false
var _last_mouse: Vector2 = Vector2(-1.0, -1.0)
var _last_cam_pos: Vector2 = Vector2.INF
var _last_zoom: Vector2 = Vector2.ZERO
var _selected: TowerModel.Placement
var _move_uid: int = 0  ## Placement carried by the MOVE tool, 0 when none.
## LINES tool: utility the next stroke draws.
var lines_utility: String = "power"
## Set by Main: source of port sockets and open ends for the 48 px touch snap in the Utility view.
var utilities: UtilityService = null
var _lines: LinesStroke = null  ## Stroke in progress (mouse or one finger), null when none.
var _pending_lines: LinesStroke = null  ## Touch stroke left as a ghost, waiting for Confirm / Cancel.
## Quick build (spec section 3): on touch, build on release without Confirm. Mouse is always quick.
var quick_build: bool = false
## Screen px the ghost floats above a finger that is dragging a facility (data: touch_input.json ghost_offset_px).
var ghost_offset_px: float = 64.0
## Edge-pan while a touch paint drag is active (data: touch_input.json edge_pan_band_px / edge_pan_speed).
var edge_pan_band: float = 48.0
var edge_pan_speed: float = 600.0
var _drag_pointer: Vector2 = Vector2.ZERO
var _pending: bool = false  ## A ghost is waiting for Confirm / Cancel (touch, quick build off).
var _pending_cells: Array[Vector2i] = []  ## Structure / bulldoze run awaiting Confirm.
var _vrun: bool = false  ## The live drag is a vertical lift/stairs run (column locked to `_run_col`).
var _run_pending: bool = false  ## The pending ghost is a vertical run (touch Confirm flow).
var _run_col: int = 0  ## Left cell x of the run's column.
var _run_from: int = 0  ## Floor the press landed on.
var _run_to: int = 0  ## Floor the drag has reached.
var _finger_ghosting: bool = false  ## A finger is moving a facility ghost right now.
## Returns the screen x run handles must stay left of (Hud.right_dock_left_edge); unset = no limit.
var handle_limit_provider: Callable = Callable()
var _handle_drag: int = RunHandles.Handle.NONE  ## Run-end handle a finger is dragging (RunHandles.Handle).
var _handle_grab: Vector2 = Vector2.ZERO  ## Run edge minus finger at grab, screen px (keeps the edge under the thumb).
var _handle_snapshot: Array[Vector2i] = []  ## Run before a handle drag, restored if a second finger cancels it.
## Hand toggle (spec section 2): one finger pans even with a paint tool armed. Resets on tool change.
var hand_mode: bool = false:
	set(v):
		hand_mode = v
		_sync_touch_mode()


## Wires the controller to the model, view, camera and catalog.
func setup(m: TowerModel, v: TowerView, cam: CameraRig, cat: FacilityCatalog) -> void:
	model = m
	view = v
	camera = cam
	catalog = cat
	model.changed.connect(_on_model_changed)
	var r := camera.touch_router
	r.tap.connect(_on_touch_tap)
	r.long_pressed.connect(_on_touch_long_press)
	r.drag_started.connect(_on_touch_drag_started)
	r.drag_moved.connect(_on_touch_drag_moved)
	r.drag_ended.connect(_on_touch_drag_ended)
	r.paint_cancelled.connect(_on_touch_paint_cancelled)
	_load_edge_pan_config()
	_sync_touch_mode()
	var f := FileAccess.open(TOUCH_CONFIG_PATH, FileAccess.READ)
	if f != null:
		var data: Variant = JSON.parse_string(f.get_as_text())
		if data is Dictionary:
			ghost_offset_px = float((data as Dictionary).get("ghost_offset_px", ghost_offset_px))


## Chooses the active tool; `id` is the facility id when `t` is Tool.PLACE.
## True when the last input came from touch (status/hint text then says "tap").
func _touch() -> bool:
	return camera != null and camera.input_mode != null and camera.input_mode.is_touch()


func select_tool(t: int, id: String = "") -> void:
	if utility_view and (t == Tool.PLACE or t == Tool.MOVE):
		status_changed.emit("Leave the utility view (U or Esc) to place or move rooms.")
		return
	if t == Tool.LINES:
		_set_utility_view_flag(true)  # the Lines tool is the default tool of the Utility view
	elif t == Tool.INSPECT:
		_set_utility_view_flag(false)  # Inspect is the neutral tool: leaving the view disarms it
	_cancel_move()
	if t == Tool.PLACE and (catalog == null or catalog.get_def(id) == null):
		t = Tool.INSPECT
		id = ""
	tool = t
	def_id = id if t == Tool.PLACE else ""
	_cancel_drag()
	_clear_pending()
	hand_mode = false
	_set_selected(null)
	tool_changed.emit(tool, def_id)
	match tool:
		Tool.PLACE:
			status_changed.emit(("Placing %s. Tap to build, Cancel to stop." if _touch() else "Placing %s. Click to build, right click to stop.") % catalog.get_def(def_id).name)
		Tool.BULLDOZE:
			status_changed.emit("Bulldoze: tap or drag along a floor." if _touch() else "Bulldoze: click or drag along a floor.")
		Tool.PAN:
			status_changed.emit("Drag to pan the view.")
		Tool.MOVE:
			status_changed.emit("Move: tap a facility to pick it up." if _touch() else "Move: click a facility to pick it up.")
		Tool.LINES:
			status_changed.emit("Utilities: paint a stroke from a floor or shaft cell, then Confirm. Vertical is a riser, horizontal a branch." if _touch() \
					else "Utilities: drag from a floor or shaft cell. Vertical is a riser, horizontal a branch.")
		_:
			status_changed.emit("Inspect: tap a facility." if _touch() else "Inspect: click a facility.")
	_refresh_preview()


## Tells the controller the pointer is over HUD controls (ignores world hover and clicks).
func set_pointer_over_ui(over: bool) -> void:
	_over_ui = over
	if over:
		if not _dragging:
			view.clear_preview()
	else:
		_refresh_preview()


## Sets the hovered cell directly and keeps it until the real mouse moves (evidence captures).
func set_hover_cell(cell: Vector2i) -> void:
	_hover = cell
	_has_hover = true
	_hover_pinned = true
	_refresh_preview(true)


## True when a placement is waiting for Confirm.
func has_pending() -> bool:
	return _pending


## Builds (or bulldozes) the pending placement. Returns true when something was applied;
## a denied facility stays pending so the player can move it. Quick build and mouse never reach this.
func confirm() -> bool:
	if not _pending:
		return false
	var applied := false
	if tool == Tool.PLACE:
		var def := catalog.get_def(def_id)
		if _run_pending:
			var rr: TowerModel.Result = model.place_run(def_id, Vector2i(_run_col, _run_from), _run_to)
			_report_place(def, rr, 1 if rr == TowerModel.Result.OK else 0, Vector2i(_run_col, mini(_run_from, _run_to)))
			applied = rr == TowerModel.Result.OK
		elif _is_sky_run(def):
			var rs: TowerModel.Result = model.place_sky_run(def_id, _pending_cells)
			_report_place(def, rs, _pending_cells.size() if rs == TowerModel.Result.OK else 0)
			applied = rs == TowerModel.Result.OK
		elif def.is_structure():
			var n := model.place_many(def_id, _pending_cells)
			var first := model.check_place(def_id, _pending_cells[0]) if n == 0 and not _pending_cells.is_empty() else TowerModel.Result.OK
			_report_place(def, first, n, _pending_cells[0] if not _pending_cells.is_empty() else _hover)
			applied = n > 0
		else:
			var r := model.place(def_id, _facility_cell(def, _hover))
			_report_place(def, r, 1 if r == TowerModel.Result.OK else 0, _facility_cell(def, _hover))
			applied = r == TowerModel.Result.OK
	elif tool == Tool.BULLDOZE:
		_apply_bulldoze(_pending_cells)
		applied = true
	elif tool == Tool.MOVE and _move_uid != 0:
		applied = _try_move()
	elif tool == Tool.LINES and _pending_lines != null:
		applied = _build_stroke(_pending_lines)
	if applied:
		_clear_pending()
	_refresh_preview()
	return applied


## Cancels the pending placement or active drag; with nothing pending, returns to the inspect tool
## (the floating Cancel button and Esc / right click share this).
func cancel() -> void:
	_cancel_or_exit()


## State of the pending placement for the Confirm bar: valid, reason, cost (negative = refund), count.
func pending_info() -> Dictionary:
	var info := {"valid": false, "reason": "", "cost": 0, "count": 0}
	if not _pending:
		return info
	if tool == Tool.PLACE:
		var def := catalog.get_def(def_id)
		if _run_pending:
			var pv := model.preview_run(def_id, Vector2i(_run_col, _run_from), _run_to)
			var rr: int = pv["result"]
			info["count"] = int(pv["new_floors"]) if rr == TowerModel.Result.OK else 0
			info["cost"] = int(pv["cost"])
			info["valid"] = rr == TowerModel.Result.OK
			info["reason"] = "" if rr == TowerModel.Result.OK else EndgameUi.ghost_reason(def, rr)
		elif def.is_structure():
			var ok := 0
			var first := TowerModel.Result.OK
			for c in _pending_cells:
				var r := model.check_place(def_id, c)
				if r == TowerModel.Result.OK:
					ok += 1
				elif first == TowerModel.Result.OK:
					first = r
			info["count"] = ok
			info["cost"] = ok * def.cost
			info["valid"] = ok > 0
			info["reason"] = "" if ok > 0 else TowerModel.result_text(first)
		else:
			var r := model.check_place(def_id, _facility_cell(def, _hover))
			info["count"] = 1 if r == TowerModel.Result.OK else 0
			info["cost"] = def.cost
			info["valid"] = r == TowerModel.Result.OK
			info["reason"] = "" if r == TowerModel.Result.OK else TowerModel.result_text(r)
	elif tool == Tool.LINES and _pending_lines != null:
		var s: LinesStroke = _pending_lines
		return LinesStroke.pending_info_of(LinesStroke.evaluate(model, s.utility, s.layer(), s.cells()))
	elif tool == Tool.MOVE and _move_uid != 0:
		var mr := model.check_move(_move_uid, _move_cell())
		info["count"] = 1 if mr == TowerModel.Result.OK else 0
		info["cost"] = 0  # moving is free
		info["valid"] = mr == TowerModel.Result.OK
		info["reason"] = "" if mr == TowerModel.Result.OK else TowerModel.result_text(mr)
	elif tool == Tool.BULLDOZE:
		var n := 0
		var refund := 0
		for c in _pending_cells:
			var p := model.placement_at(c)
			if p != null:
				n += 1
				refund += model.refund_for_placement(p)
			elif model.structure_at(c) != "":
				n += 1
				refund += catalog.refund_for(catalog.get_def(model.structure_at(c)))
		info["count"] = n
		info["cost"] = -refund
		info["valid"] = n > 0
		info["reason"] = "" if n > 0 else TowerModel.result_text(TowerModel.Result.NOTHING_THERE)
	return info


## Undoes the last placement.
func undo() -> void:
	if model.undo():
		status_changed.emit("Undid last placement.")
	else:
		status_changed.emit("Nothing to undo.")


func _process(delta: float) -> void:
	_edge_pan_step(delta)
	if _hover_pinned or _over_ui or view == null:
		return
	if camera.input_mode.is_touch():
		return  # no hover state on touch; the ghost follows taps and drags
	var mouse := view.get_viewport().get_mouse_position()
	if mouse == _last_mouse and camera.position == _last_cam_pos and camera.zoom == _last_zoom:
		return
	_last_mouse = mouse
	_last_cam_pos = camera.position
	_last_zoom = camera.zoom
	var prev := _hover
	var had := _has_hover
	_update_hover_from_mouse()
	if not had or _hover != prev:
		_refresh_preview(true)


func _unhandled_input(event: InputEvent) -> void:
	if InputModeService.is_emulated_mouse(event):
		return  # the touch path (TouchGestureRouter) drives the world; see touch-controls-spec section 1
	if event is InputEventMouseMotion:
		_hover_pinned = false
		if _panning:
			camera.pan_by_screen(-(event as InputEventMouseMotion).relative)
			return
		if _lines != null:
			var mpos: Vector2 = (event as InputEventMouseMotion).position
			_update_hover_from_mouse(mpos)
			_lines.update(_hover, mpos)
			_refresh_preview(true)
			return
		if not _over_ui:
			var prev := _hover
			_update_hover_from_mouse((event as InputEventMouseMotion).position)
			if _hover != prev:
				_refresh_preview(true)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_hover_pinned = false
			_left_pressed(mb.position)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_cancel_or_exit()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_ESCAPE:
			# Consume the event so Main (parent) does not also open the pause menu this press.
			if handle_escape():
				get_viewport().set_input_as_handled()
		elif InputActions.pressed(event, &"undo"):
			undo()


## Releases are read in _input so a release over the HUD still ends the drag.
func _input(event: InputEvent) -> void:
	if InputModeService.is_emulated_mouse(event):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_panning = false
			if _lines != null:
				_finish_lines()
			if _dragging:
				_finish_drag()


## True when one finger should paint/drag (not pan) with the current tool.
func _touch_paints() -> bool:
	if hand_mode:
		return false
	if tool == Tool.BULLDOZE:
		return true
	if tool == Tool.PLACE:
		return catalog != null and catalog.get_def(def_id) != null
	if tool == Tool.LINES:
		return true  # one finger paints a stroke, two pan / zoom (04-ux 2.3)
	return tool == Tool.MOVE and _move_uid != 0  # a finger drags the carried ghost


func _sync_touch_mode() -> void:
	if camera == null:
		return
	camera.touch_router.one_finger_mode = TouchGestureRouter.OneFingerMode.DRAG if _touch_paints() \
		else TouchGestureRouter.OneFingerMode.PAN


func _load_edge_pan_config() -> void:
	var f := FileAccess.open(TOUCH_CONFIG_PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data is Dictionary:
		edge_pan_band = float((data as Dictionary).get("edge_pan_band_px", edge_pan_band))
		edge_pan_speed = float((data as Dictionary).get("edge_pan_speed", edge_pan_speed))


## While a finger paints (structure/bulldoze run or ghost drag) near the viewport edge, pan the camera.
func _edge_pan_step(delta: float) -> void:
	if camera == null or view == null or not camera.input_mode.is_touch():
		return
	if not (_dragging or _finger_ghosting or _lines != null):
		return
	var v := EdgePan.velocity(_drag_pointer, camera.get_viewport_rect(), edge_pan_band, edge_pan_speed)
	if v == Vector2.ZERO:
		return
	camera.pan_by_screen(v * delta)
	var prev := _hover
	if _lines != null:
		_lines_touch_move(_drag_pointer)
		return
	_touch_world_pos(_drag_pointer if _dragging else _touch_ghost_pos(_drag_pointer))
	if _hover != prev:
		_refresh_preview(true)


func _touch_world_pos(screen_pos: Vector2) -> void:
	_hover_pinned = false
	_update_hover_from_mouse(screen_pos)


## Pure: true while a tap is too soon after a long-press opened the inspector to dismiss it
## (the lift of the same finger or an emulated click must not close it).
static func dismiss_blocked(now_ms: int, long_press_ms: int) -> bool:
	return long_press_ms >= 0 and now_ms - long_press_ms < DISMISS_GRACE_MS


func _on_touch_tap(pos: Vector2) -> void:
	_over_ui = false  # the router already rejected taps that began on the HUD; touch has no mouse_exited
	if tool == Tool.PAN:
		return
	if _handle_at(pos) != RunHandles.Handle.NONE:
		return  # a tap on a handle is not a new ghost
	if tool == Tool.LINES and _touch_paints():
		_lines_touch_begin(pos)
		_lines_touch_end()  # a tap is a one-cell stroke
		return
	_touch_world_pos(pos)
	if _over_ui:
		return
	if model.placement_at(_hover) == null and model.structure_at(_hover) == "" \
			and not dismiss_blocked(Time.get_ticks_msec(), _long_press_ms):
		inspect_card_dismissed.emit()
	if _wants_pending():
		# Ghost first, Confirm builds (spec section 3). A tap moves an existing ghost.
		_run_pending = false
		_pending_cells = [_hover]
		_set_pending(true)
		_refresh_preview(true)
		return
	_left_pressed(pos)
	if _dragging:
		_finish_drag()


## True when a paint tool's result should wait for Confirm (touch, Quick build off).
func _wants_pending() -> bool:
	if camera == null or not camera.input_mode.is_touch() or quick_build:
		return false
	return tool == Tool.BULLDOZE or (tool == Tool.PLACE and catalog.get_def(def_id) != null) \
			or (tool == Tool.MOVE and _move_uid != 0)


## Position whose cell the ghost occupies: floated `ghost_offset_px` above the finger for facilities.
func _touch_ghost_pos(screen_pos: Vector2) -> Vector2:
	var def := _ghost_def()
	if def != null and not def.is_structure() and not _is_run_def(def):
		return screen_pos - Vector2(0.0, ghost_offset_px)
	return screen_pos


func _on_touch_long_press(pos: Vector2) -> void:
	_over_ui = false
	# Long-press never builds; it inspects the cell (card UI is batch 2).
	_touch_world_pos(pos)
	_inspect(_hover)
	_long_press_ms = Time.get_ticks_msec()
	inspect_card_requested.emit(_hover)


func _on_touch_drag_started(start: Vector2) -> void:
	_over_ui = false
	_drag_pointer = start
	# Handles take priority over painting a new run.
	var h := _handle_at(start)
	if h != RunHandles.Handle.NONE:
		_handle_drag = h
		_handle_snapshot = _pending_cells.duplicate()
		var edges := _run_edges_screen()
		_handle_grab = (edges[0] if h == RunHandles.Handle.LEFT else edges[1]) - start
		return
	_finger_ghosting = false
	if tool == Tool.LINES:
		_lines_touch_begin(start)
		return
	var def := _ghost_def()
	if tool == Tool.BULLDOZE or (def != null and def.is_structure()) or (tool == Tool.PLACE and _is_run_def(def)):
		_set_pending(false)  # a new run replaces the pending one
		_touch_world_pos(start)
		_left_pressed(start)
	else:
		_touch_world_pos(_touch_ghost_pos(start))
		_finger_ghosting = _wants_pending()
		if _finger_ghosting:
			_pending_cells = []
			_set_pending(true)
		_refresh_preview(true)  # facility: the ghost follows the finger


func _on_touch_drag_moved(pos: Vector2) -> void:
	_drag_pointer = pos
	if _handle_drag != RunHandles.Handle.NONE:
		_drag_handle_to(pos)
		return
	if _lines != null:
		_lines_touch_move(pos)
		return
	var prev := _hover
	_touch_world_pos(pos if _dragging else _touch_ghost_pos(pos))
	if _hover != prev:
		_refresh_preview(true)


func _on_touch_drag_ended(_pos: Vector2) -> void:
	if _handle_drag != RunHandles.Handle.NONE:
		_handle_drag = RunHandles.Handle.NONE
		_handle_snapshot = []
		return
	_finger_ghosting = false
	if _lines != null:
		_lines_touch_end()
		return
	if _dragging:
		_finish_drag()


func _on_touch_paint_cancelled() -> void:
	# A second finger (pinch) aborts the gesture; nothing is built and no ghost is left behind.
	if _handle_drag != RunHandles.Handle.NONE:
		_handle_drag = RunHandles.Handle.NONE
		_pending_cells = _handle_snapshot.duplicate()  # a cancelled resize keeps the run as it was
		_handle_snapshot = []
		_refresh_preview(true)
		return
	if _lines != null:
		_lines = null
		_clear_pending()
		_refresh_preview()
		status_changed.emit("Cancelled.")
		return
	if _dragging or _finger_ghosting:
		_finger_ghosting = false
		_cancel_drag()
		_clear_pending()
		status_changed.emit("Cancelled.")


func _update_hover_from_mouse(screen_pos: Variant = null) -> void:
	var pos: Vector2 = screen_pos if screen_pos != null else view.get_viewport().get_mouse_position()
	_hover = TowerGrid.world_to_cell(view.get_viewport().get_canvas_transform().affine_inverse() * pos)
	_has_hover = true


## Utility view: pulls `_hover` to a port socket or open line end within 48 screen px of `screen_pos`.
func _snap_hover_to_port(screen_pos: Vector2) -> void:
	if not utility_view or utilities == null or camera == null:
		return
	var world: Vector2 = view.get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	var c: Vector2i = LinesStroke.snap_to_port(utilities.snap_cells(lines_utility), world, LinesStroke.SNAP_RADIUS_PX, camera.zoom.x)
	if c != LinesStroke.NO_SNAP:
		_hover = c


func _left_pressed(screen_pos: Vector2) -> void:
	if _over_ui:
		return
	_update_hover_from_mouse(screen_pos)
	match tool:
		Tool.PAN:
			_panning = true
		Tool.INSPECT:
			_inspect(_hover)
		Tool.MOVE:
			if _move_uid == 0:
				_pick_up_at(_hover)
			else:
				_try_move()
		Tool.PLACE:
			var def := catalog.get_def(def_id)
			if def.is_structure():
				_dragging = true
				_drag_start = _hover
				_refresh_preview()
			elif _is_run_def(def):
				_dragging = true
				_vrun = true
				_run_col = _facility_cell(def, _hover).x
				_run_from = _hover.y
				_run_to = _hover.y
				_refresh_preview()
			else:
				var r := model.place(def_id, _facility_cell(def, _hover))
				_report_place(def, r, 1 if r == TowerModel.Result.OK else 0, _facility_cell(def, _hover))
		Tool.BULLDOZE:
			_dragging = true
			_drag_start = _hover
			_refresh_preview()
		Tool.LINES:
			if not _touch():  # mouse path; touch strokes start in _on_touch_drag_started
				_snap_hover_to_port(screen_pos)
				_lines = LinesStroke.new()
				_lines.begin(lines_utility, _hover, screen_pos)
				_refresh_preview(true)


func _finish_drag() -> void:
	if _vrun:
		_finish_run_drag()
		return
	var cells := _drag_cells()
	_dragging = false
	if _wants_pending() and not cells.is_empty():
		_pending_cells = cells  # leave the run as a ghost; Confirm applies it
		_set_pending(true)
		_refresh_preview(true)
		return
	if tool == Tool.PLACE:
		var def := catalog.get_def(def_id)
		if _is_sky_run(def):
			var rs: TowerModel.Result = model.place_sky_run(def_id, cells)
			_report_place(def, rs, cells.size() if rs == TowerModel.Result.OK else 0)
			_refresh_preview()
			return
		var n := model.place_many(def_id, cells)
		var first := model.check_place(def_id, cells[0]) if n == 0 and not cells.is_empty() else TowerModel.Result.OK
		_report_place(def, first, n, cells[0] if not cells.is_empty() else _hover)
	elif tool == Tool.BULLDOZE:
		_apply_bulldoze(cells)
	_refresh_preview()


## Ends a vertical lift/stairs drag: no vertical travel is a plain single-floor click; otherwise the run is placed
## (mouse / Quick build) or left as a ghost for Confirm (touch).
func _finish_run_drag() -> void:
	var def := catalog.get_def(def_id)
	_dragging = false
	_vrun = false
	_run_to = _hover.y
	if _run_to == _run_from:
		if _wants_pending():
			_pending_cells = [_hover]
			_set_pending(true)
			_refresh_preview(true)
			return
		var cell := Vector2i(_run_col, _run_from)
		var r := model.place(def_id, cell)
		_report_place(def, r, 1 if r == TowerModel.Result.OK else 0, cell)
	elif _wants_pending():
		_run_pending = true
		_set_pending(true)
		_refresh_preview(true)
		return
	else:
		var rr := model.place_run(def_id, Vector2i(_run_col, _run_from), _run_to)
		_report_place(def, rr, 1 if rr == TowerModel.Result.OK else 0, Vector2i(_run_col, mini(_run_from, _run_to)))
	_refresh_preview()


## True for lifts and stackable stairs: placed by dragging a vertical run (`TowerModel.place_run`).
func _is_run_def(def: FacilityDef) -> bool:
	return def != null and not def.is_structure() and (def.is_shaft() or def.stackable)


## Definition of the facility whose ghost follows the pointer: the placed item, or the carried one (MOVE).
func _ghost_def() -> FacilityDef:
	if tool == Tool.PLACE:
		return catalog.get_def(def_id)
	if tool == Tool.MOVE and _move_uid != 0:
		var p := model.placement(_move_uid)
		return catalog.get_def(p.def_id) if p != null else null
	return null


## True while the MOVE tool carries a facility.
func is_moving() -> bool:
	return _move_uid != 0


## Uid of the carried placement (0 when none).
func moving_uid() -> int:
	return _move_uid


## Anchor cell (check_place convention) the carried facility would be put on, centred on the hover like a build.
func _move_cell() -> Vector2i:
	var p := model.placement(_move_uid)
	var def := catalog.get_def(p.def_id) if p != null else null
	if def == null:
		return _hover
	return _facility_cell(def, _hover)


## MOVE tool: picks up the movable facility covering `cell`. Returns true when something is now carried.
func _pick_up_at(cell: Vector2i) -> bool:
	var p := model.placement_at(cell)
	if p == null:
		status_changed.emit("Nothing to move here.")
		return false
	var r := model.move_block_reason(p.uid)
	if r != TowerModel.Result.OK:
		build_denied.emit(r)
		placement_rejected.emit(p.def_id, TowerModel.result_text(r))
		status_changed.emit(TowerModel.result_text(r))
		return false
	_move_uid = p.uid
	_sync_touch_mode()
	status_changed.emit("Moving %s. %s" % [catalog.get_def(p.def_id).name,
			"Tap a spot, then Confirm." if _wants_pending() else "Click a spot to put it down, right click to cancel."])
	move_picked_up.emit(p.uid)
	_refresh_preview(true)
	return true


## MOVE tool: puts the carried facility down at the hovered spot. A refusal keeps it carried.
func _try_move() -> bool:
	var p := model.placement(_move_uid)
	if p == null:
		_cancel_move()
		return false
	var uid := _move_uid
	var from_cell := p.cell
	var def := catalog.get_def(p.def_id)
	var r := model.move_placement(uid, _move_cell())
	if r != TowerModel.Result.OK:
		build_denied.emit(r)
		placement_rejected.emit(def.id, TowerModel.result_text(r))
		status_changed.emit(TowerModel.result_text(r))
		return false
	_move_uid = 0
	_sync_touch_mode()
	status_changed.emit("Moved %s." % def.name)
	moved.emit(uid, from_cell, model.placement(uid).cell)
	_refresh_preview()
	return true


## Drops the carried facility without moving it (no-op when nothing is carried).
func _cancel_move() -> void:
	if _move_uid == 0:
		return
	var uid := _move_uid
	_move_uid = 0
	if _pending:
		_set_pending(false)
	_sync_touch_mode()
	move_cancelled.emit(uid)


## True for drag-sized sky lobby runs (placed all-or-nothing via `TowerModel.place_sky_run`).
func _is_sky_run(def: FacilityDef) -> bool:
	return def != null and def.is_structure() and def.floors == "sky"


func _apply_bulldoze(cells: Array[Vector2i]) -> void:
	var first := model.bulldoze_many(cells)
	if first > 0:
		bulldozed.emit(first)
	else:
		build_denied.emit(TowerModel.Result.NOTHING_THERE)
	status_changed.emit("Removed %d item(s)." % first if first > 0 else TowerModel.result_text(TowerModel.Result.NOTHING_THERE))


func _set_pending(on: bool) -> void:
	_pending = on
	if not on:
		_pending_cells = []
		_pending_lines = null
		_run_pending = false
		_handle_drag = RunHandles.Handle.NONE
	_emit_pending()


func _clear_pending() -> void:
	if _pending:
		_set_pending(false)


func _emit_pending() -> void:
	pending_changed.emit(_pending, pending_info())
	_update_handles()


## True when the pending run shows end handles: touch, a structure / bulldoze run, one finger paints.
func _handles_active() -> bool:
	if not _pending or _pending_cells.is_empty() or view == null or camera == null:
		return false
	if not camera.input_mode.is_touch() or not _touch_paints():
		return false
	return tool == Tool.BULLDOZE or (tool == Tool.PLACE and catalog.get_def(def_id).is_structure())


## World points of the pending run's outer edges at mid-row, [left, right].
func _run_edges_world() -> PackedVector2Array:
	var xa := _pending_cells[0].x
	var xb := xa
	for c in _pending_cells:
		xa = mini(xa, c.x)
		xb = maxi(xb, c.x)
	var top := TowerGrid.cell_to_world(Vector2i(xa, _pending_cells[0].y))
	var mid_y := top.y + float(TowerGrid.FLOOR_H) * 0.5
	return PackedVector2Array([Vector2(xa * TowerGrid.CELL_W, mid_y), Vector2((xb + 1) * TowerGrid.CELL_W, mid_y)])


func _run_edges_screen() -> PackedVector2Array:
	var ct := view.get_viewport().get_canvas_transform()
	var w := _run_edges_world()
	return PackedVector2Array([ct * w[0], ct * w[1]])


func _update_handles() -> void:
	if view == null:
		return
	view.handle_limit_x = _handle_limit()
	view.set_run_handles(_run_edges_world() if _handles_active() else PackedVector2Array())


## Handle under a screen point, or NONE (also NONE when handles are not showing).
func _handle_at(screen_pos: Vector2) -> int:
	if not _handles_active():
		return RunHandles.Handle.NONE
	var e := _run_edges_screen()
	return RunHandles.hit_test(screen_pos, e[0], e[1], _handle_limit())


func _handle_limit() -> float:
	return float(handle_limit_provider.call()) if handle_limit_provider.is_valid() else INF


## Moves the grabbed run end to the column nearest the finger (edge kept under the thumb), live.
func _drag_handle_to(pos: Vector2) -> void:
	if _pending_cells.is_empty():
		return
	var inv := view.get_viewport().get_canvas_transform().affine_inverse()
	var edge_w: Vector2 = inv * (pos + _handle_grab)
	# Snap the edge to the nearest column boundary: nudge half a cell inward before flooring.
	var inward := float(TowerGrid.CELL_W) * 0.5 * (1.0 if _handle_drag == RunHandles.Handle.LEFT else -1.0)
	var col := floori((edge_w.x + inward) / TowerGrid.CELL_W)
	var xa := _pending_cells[0].x
	var xb := xa
	for c in _pending_cells:
		xa = mini(xa, c.x)
		xb = maxi(xb, c.x)
	var r := RunHandles.resize(xa, xb, _handle_drag, col, 0, TowerGrid.LOT_CELLS - 1)
	if r == Vector2i(xa, xb):
		return
	_pending_cells = RunHandles.cells(r.x, r.y, _pending_cells[0].y)
	_refresh_preview(true)


func _report_place(def: FacilityDef, r: TowerModel.Result, count: int, cell: Vector2i = Vector2i.ZERO) -> void:
	if count > 0:
		placed.emit(def.id, count, def.kind)
		placement_committed.emit(def.id, cell, cell.y)
		status_changed.emit("Built %s." % def.name if count == 1 else "Built %d x %s." % [count, def.name])
	else:
		build_denied.emit(r)
		placement_rejected.emit(def.id, TowerModel.result_text(r))
		status_changed.emit(TowerModel.result_text(r))


const MISS_STATUS_S := 1.5  ## Seconds the inspect-miss status stays up
var _miss_gen: int = 0


func _inspect(cell: Vector2i) -> void:
	_miss_gen += 1  # any new inspect cancels a pending miss-clear
	var p := model.placement_at(cell)
	_set_selected(p)
	if p != null:
		var def := catalog.get_def(p.def_id)
		status_changed.emit("%s - floor %s - %d m wide - refund %s" % [
			def.name, TowerGrid.floor_label(p.cell.y), p.width, HudFormat.money(catalog.refund_for(def))])
		return
	var kind := model.structure_at(cell)
	if kind == "":
		status_changed.emit("Nothing here.")
		_miss_gen += 1
		var gen := _miss_gen
		if is_inside_tree():  # transient: do not leave the miss text parked beside the build tabs
			get_tree().create_timer(MISS_STATUS_S).timeout.connect(func() -> void:
				if gen == _miss_gen:
					status_changed.emit(""))
	else:
		var sdef := catalog.get_def(kind)
		status_changed.emit("%s - floor %s - refund %s" % [
			sdef.name, TowerGrid.floor_label(cell.y), HudFormat.money(catalog.refund_for(sdef))])


func _set_selected(p: TowerModel.Placement) -> void:
	_selected = p
	view.set_selected(p)
	selection_changed.emit(p)
	shaft_selected.emit(shaft_uid_of(p))


## Shaft uid of a placement, -1 when null or not a shaft.
func shaft_uid_of(p: TowerModel.Placement) -> int:
	if p == null or catalog == null:
		return -1
	var def := catalog.get_def(p.def_id)
	return p.uid if def != null and def.is_shaft() else -1


## True when Esc has something to clear: a pending placement, a drag, a non-INSPECT tool
## (placement ghost) or a selection (inspector panel / lift editor).
func esc_would_consume() -> bool:
	return _pending or _dragging or tool != Tool.INSPECT or _selected != null


## Esc step: cancel pending placement > cancel drag > back to INSPECT tool > clear selection.
## Returns true if it consumed the press (so the pause menu must not open).
func handle_escape() -> bool:
	if _lines != null:  # a stroke in progress: Esc / right click drops it and keeps the Lines tool
		_lines = null
		status_changed.emit("Cancelled.")
		_refresh_preview()
		return true
	if _move_uid != 0:  # carrying: Esc puts the facility back and keeps the MOVE tool
		_cancel_move()
		status_changed.emit("Cancelled.")
		_refresh_preview()
		return true
	if _pending and not _dragging:
		_clear_pending()
		_refresh_preview()
		status_changed.emit("Cancelled.")
		return true
	if _dragging:
		_cancel_drag()
		status_changed.emit("Cancelled.")
		return true
	if utility_view:  # Esc leaves the Utility view
		select_tool(Tool.INSPECT)
		return true
	if tool != Tool.INSPECT:
		select_tool(Tool.INSPECT)
		return true
	if _selected != null:
		_set_selected(null)
		status_changed.emit("Inspect: tap a facility." if _touch() else "Inspect: click a facility.")
		return true
	return false


## LINES tool: chooses the utility the next stroke draws ("power" or "water").
func set_lines_utility(u: String) -> void:
	if not LinesStroke.UTILITIES.has(u) or u == lines_utility:
		return
	lines_utility = u
	lines_utility_changed.emit(u)
	_refresh_preview()


## True while a Lines stroke is being dragged.
## Enters (arming the Lines tool) or leaves (back to Inspect) the Utility view.
func set_utility_view(on: bool) -> void:
	if on == utility_view:
		return
	select_tool(Tool.LINES if on else Tool.INSPECT)


## Key U / second tap on the Lines button.
func toggle_utility_view() -> void:
	set_utility_view(not utility_view)


func _set_utility_view_flag(on: bool) -> void:
	if utility_view == on:
		return
	utility_view = on
	utility_view_changed.emit(on)


func is_lines_stroking() -> bool:
	return _lines != null


## Evidence staging: arms the Lines tool with a stroke from `from` to `to` as if dragged by `screen_delta` px.
func stage_lines_stroke(u: String, from: Vector2i, to: Vector2i, screen_delta: Vector2) -> void:
	select_tool(Tool.LINES)
	set_lines_utility(u)
	_lines = LinesStroke.new()
	_lines.begin(u, from, Vector2.ZERO)
	_lines.update(to, screen_delta)
	set_hover_cell(to)


## Evidence staging: paints a touch stroke from `from` to `to` and lifts the finger (pending ghost, Confirm bar).
func stage_lines_touch_stroke(u: String, from: Vector2i, to: Vector2i) -> void:
	set_lines_utility(u)
	_lines = LinesStroke.new()
	_lines.begin(u, from, Vector2.ZERO)
	_lines.update(to, Vector2(float(absi(to.x - from.x)) * 96.0, 0.0))
	_lines_touch_end()


## Ghost rects for the Lines tool: the stroke (or the hovered cell), red where refused, cost tag and reason on the end cell.
func _lines_rects(report: bool) -> Array[Dictionary]:
	var rects: Array[Dictionary] = []
	var cells: Array[Vector2i] = [_hover]
	var lyr: String = LineNetwork.BRANCH
	var u: String = lines_utility
	var live: LinesStroke = _lines if _lines != null else _pending_lines
	if live != null:
		cells = live.cells()
		lyr = live.layer()
		u = live.utility
	var ev: Dictionary = LinesStroke.evaluate(model, u, lyr, cells)
	var bad: Dictionary = ev["bad"]
	var tag: String = String(ev["text"])
	if String(ev["reason"]) != "":
		tag = "%s - %s" % [tag, ev["reason"]]
	for i in cells.size():
		rects.append({"cell": cells[i], "size": Vector2i(1, 1), "valid": not bad.has(cells[i]),
			"label": tag if i == cells.size() - 1 else ""})
	if report:
		status_changed.emit(tag)
	return rects


## Release: builds the stroke's valid cells as ONE undo step, or reports why nothing was built.
func _finish_lines() -> void:
	var s: LinesStroke = _lines
	_lines = null
	if s == null:
		return
	_build_stroke(s)
	_refresh_preview()


## Builds a stroke's valid cells as one undo step; reports the cost tag, or why nothing was built. True when built.
func _build_stroke(s: LinesStroke) -> bool:
	var lyr: String = s.layer()
	var ev: Dictionary = LinesStroke.evaluate(model, s.utility, lyr, s.cells())
	if bool(ev["valid"]):
		var ok: Array[Vector2i] = []
		ok.assign(ev["ok"])
		var n: int = model.add_line_cells(s.utility, lyr, ok)
		if n > 0:
			lines_built.emit(s.utility, lyr, n)
			status_changed.emit(String(ev["text"]))
			return true
	else:
		status_changed.emit(String(ev["reason"]))
	return false


## Touch: one finger lands on `pos`. The stroke follows the point `ghost_offset_px` above the contact (04-ux 2.3).
## A new stroke replaces a pending one.
func _lines_touch_begin(pos: Vector2) -> void:
	_over_ui = false
	_set_pending(false)
	var at: Vector2 = pos  # the first cell is the one under the finger: an offset would build a floor up (QA round 6)
	_drag_pointer = pos
	_touch_world_pos(at)
	_snap_hover_to_port(at)
	_lines = LinesStroke.new()
	_lines.begin(lines_utility, _hover, pos)
	_refresh_preview(true)


func _lines_touch_move(pos: Vector2) -> void:
	_drag_pointer = pos
	var at: Vector2 = pos
	_touch_world_pos(at)
	if _hover.y != _lines.start.y:  # leaving the start floor (a riser): float the end above the finger
		at = LinesStroke.offset_pos(pos, ghost_offset_px)
		_touch_world_pos(at)
	_snap_hover_to_port(at)
	_lines.update(_hover, pos)
	_refresh_preview(true)


## Touch: the finger lifts. Quick build builds now; otherwise the stroke stays as a pending ghost for Confirm.
func _lines_touch_end() -> void:
	if quick_build:
		_finish_lines()
		return
	_pending_lines = _lines
	_lines = null
	_set_pending(true)
	_refresh_preview(true)


func _cancel_or_exit() -> void:
	handle_escape()


func _cancel_drag() -> void:
	_dragging = false
	_lines = null
	_vrun = false
	_panning = false
	_refresh_preview()


func _on_model_changed() -> void:
	if _move_uid != 0 and model.placement(_move_uid) == null:
		_cancel_move()  # the carried facility was destroyed or removed
	# Selection may refer to a removed placement.
	if _selected != null and model.placement_at(_selected.cell) != _selected:
		_set_selected(null)
	_refresh_preview()


## Cells of the current drag: a left-to-right run on the start floor.
func _drag_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not _dragging:
		return out
	var xa := mini(_drag_start.x, _hover.x)
	var xb := maxi(_drag_start.x, _hover.x)
	for x in range(xa, xb + 1):
		out.append(Vector2i(x, _drag_start.y))
	return out


func _facility_cell(def: FacilityDef, hover: Vector2i) -> Vector2i:
	return Vector2i(hover.x - def.width / 2, hover.y)


func _refresh_preview(report: bool = false) -> void:
	if view == null:
		return
	if _has_hover and _hover.y != _last_hover_floor:
		_last_hover_floor = _hover.y
		hover_floor_changed.emit(_hover.y)
	if not _has_hover or (_over_ui and not _dragging):
		view.clear_preview()
		return
	# Touch has no hover: outside a pending ghost or a live drag nothing is previewed (spec section 3, IDLE).
	if camera != null and camera.input_mode.is_touch() and not _pending and not _dragging and _lines == null and not _hover_pinned:
		view.clear_preview()
		return
	var rects: Array[Dictionary] = []
	if tool == Tool.MOVE and _move_uid != 0:
		var mp := model.placement(_move_uid)
		var mdef := catalog.get_def(mp.def_id) if mp != null else null
		if mdef != null:
			var mc := _facility_cell(mdef, _hover)
			var mr := model.check_move(_move_uid, mc)
			rects.append({"cell": Vector2i(mc.x, EndgameUi.ghost_bottom(mdef, mc.y)), "size": Vector2i(mdef.width, mdef.floors_tall),
				"valid": mr == TowerModel.Result.OK,
				"label": mdef.name if mr == TowerModel.Result.OK else "%s - %s" % [mdef.name, TowerModel.result_text(mr)]})
			if report:
				status_changed.emit(mdef.name + (": ok" if mr == TowerModel.Result.OK else ": " + TowerModel.result_text(mr)))
	elif tool == Tool.PLACE:
		var def := catalog.get_def(def_id)
		if def.is_structure():
			var cells: Array[Vector2i] = [_hover]
			if _dragging:
				cells = _drag_cells()
			elif _pending and not _pending_cells.is_empty():
				cells = _pending_cells
			var run_ok: bool = true
			if _is_sky_run(def) and (_dragging or _pending):
				run_ok = model.check_place_sky_run(def_id, cells) == TowerModel.Result.OK
			for c in cells:
				var r := model.check_place(def_id, c)
				var ok: bool = r == TowerModel.Result.OK and run_ok
				rects.append({"cell": c, "size": Vector2i(1, 1), "valid": ok, "label": ""})
			if not cells.is_empty():
				var first := model.check_place(def_id, _hover)
				if report:
					status_changed.emit(def.name + (": ok" if first == TowerModel.Result.OK else ": " + TowerModel.result_text(first)))
		elif _vrun or _run_pending:
			if _vrun:
				_run_to = _hover.y
			var pv := model.preview_run(def_id, Vector2i(_run_col, _run_from), _run_to)
			var rr: int = pv["result"]
			var n := absi(_run_to - _run_from) + 1
			var label := "%s x%d - %s" % [def.name, n, HudFormat.money(int(pv["cost"]))] if rr == TowerModel.Result.OK \
					else "%s - %s" % [def.name, EndgameUi.ghost_reason(def, rr)]
			rects.append({"cell": Vector2i(_run_col, mini(_run_from, _run_to)), "size": Vector2i(def.width, n),
					"valid": rr == TowerModel.Result.OK, "label": label})
			if report:
				status_changed.emit(label)
		else:
			var c := _facility_cell(def, _hover)
			var r := model.check_place(def_id, c)
			# A `below` facility is anchored at its top floor: its ghost spans down from the hover floor.
			rects.append({"cell": Vector2i(c.x, EndgameUi.ghost_bottom(def, c.y)), "size": Vector2i(def.width, def.floors_tall),
				"valid": r == TowerModel.Result.OK,
				"label": def.name if r == TowerModel.Result.OK else "%s - %s" % [def.name, EndgameUi.ghost_reason(def, r)]})
			if report:
				status_changed.emit(def.name + (": ok" if r == TowerModel.Result.OK else ": " + EndgameUi.ghost_reason(def, r)))
	elif tool == Tool.LINES:
		rects = _lines_rects(report)
	elif tool == Tool.BULLDOZE:
		var cells: Array[Vector2i] = [_hover]
		if _dragging:
			cells = _drag_cells()
		elif _pending and not _pending_cells.is_empty():
			cells = _pending_cells
		for c in cells:
			var p := model.placement_at(c)
			if p != null:
				rects.append({"cell": p.cell, "size": Vector2i(p.width, p.floors_tall), "valid": false, "label": ""})
			elif model.structure_at(c) != "":
				rects.append({"cell": c, "size": Vector2i(1, 1), "valid": false, "label": ""})
	view.set_preview(rects)
	if _pending:
		_emit_pending()
