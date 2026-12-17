class_name BuildController
extends Node
## Translates mouse and keyboard input into TowerModel build commands.
##
## Implements: design/GDD.md section 11 (tools, ghost placement, undo) for milestone 1.
## Structure and bulldoze tools drag along one floor row and apply on release; facilities
## place on click, centred horizontally on the cursor. Right click or Esc cancels an
## active drag; with no drag active it returns to the inspect tool.

enum Tool { INSPECT, PLACE, BULLDOZE, PAN }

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

var model: TowerModel
var view: TowerView
var camera: CameraRig
var catalog: FacilityCatalog

var tool: int = Tool.INSPECT
var def_id: String = ""

var _over_ui: bool = false
var _hover: Vector2i = Vector2i.ZERO
var _has_hover: bool = false
var _hover_pinned: bool = false
var _dragging: bool = false
var _drag_start: Vector2i
var _panning: bool = false
var _last_mouse: Vector2 = Vector2(-1.0, -1.0)
var _last_cam_pos: Vector2 = Vector2.INF
var _last_zoom: Vector2 = Vector2.ZERO
var _selected: TowerModel.Placement


## Wires the controller to the model, view, camera and catalog.
func setup(m: TowerModel, v: TowerView, cam: CameraRig, cat: FacilityCatalog) -> void:
	model = m
	view = v
	camera = cam
	catalog = cat
	model.changed.connect(_on_model_changed)


## Chooses the active tool; `id` is the facility id when `t` is Tool.PLACE.
func select_tool(t: int, id: String = "") -> void:
	if t == Tool.PLACE and (catalog == null or catalog.get_def(id) == null):
		t = Tool.INSPECT
		id = ""
	tool = t
	def_id = id if t == Tool.PLACE else ""
	_cancel_drag()
	_set_selected(null)
	tool_changed.emit(tool, def_id)
	match tool:
		Tool.PLACE:
			status_changed.emit("Placing %s. Click to build, right click to stop." % catalog.get_def(def_id).name)
		Tool.BULLDOZE:
			status_changed.emit("Bulldoze: click or drag along a floor.")
		Tool.PAN:
			status_changed.emit("Drag to pan the view.")
		_:
			status_changed.emit("Inspect: click a facility.")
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


## Undoes the last placement.
func undo() -> void:
	if model.undo():
		status_changed.emit("Undid last placement.")
	else:
		status_changed.emit("Nothing to undo.")


func _process(_delta: float) -> void:
	if _hover_pinned or _over_ui or view == null:
		return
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
	if event is InputEventMouseMotion:
		_hover_pinned = false
		if _panning:
			camera.pan_by_screen(-(event as InputEventMouseMotion).relative)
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
		elif k.keycode == KEY_Z and (k.ctrl_pressed or k.meta_pressed):
			undo()


## Releases are read in _input so a release over the HUD still ends the drag.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_panning = false
			if _dragging:
				_finish_drag()


func _update_hover_from_mouse(screen_pos: Variant = null) -> void:
	var pos: Vector2 = screen_pos if screen_pos != null else view.get_viewport().get_mouse_position()
	_hover = TowerGrid.world_to_cell(view.get_viewport().get_canvas_transform().affine_inverse() * pos)
	_has_hover = true


func _left_pressed(screen_pos: Vector2) -> void:
	if _over_ui:
		return
	_update_hover_from_mouse(screen_pos)
	match tool:
		Tool.PAN:
			_panning = true
		Tool.INSPECT:
			_inspect(_hover)
		Tool.PLACE:
			var def := catalog.get_def(def_id)
			if def.is_structure():
				_dragging = true
				_drag_start = _hover
				_refresh_preview()
			else:
				var r := model.place(def_id, _facility_cell(def, _hover))
				_report_place(def, r, 1 if r == TowerModel.Result.OK else 0)
		Tool.BULLDOZE:
			_dragging = true
			_drag_start = _hover
			_refresh_preview()


func _finish_drag() -> void:
	var cells := _drag_cells()
	_dragging = false
	if tool == Tool.PLACE:
		var def := catalog.get_def(def_id)
		if _is_sky_run(def):
			var rs: TowerModel.Result = model.place_sky_run(def_id, cells)
			_report_place(def, rs, cells.size() if rs == TowerModel.Result.OK else 0)
			_refresh_preview()
			return
		var n := model.place_many(def_id, cells)
		var first := model.check_place(def_id, cells[0]) if n == 0 and not cells.is_empty() else TowerModel.Result.OK
		_report_place(def, first, n)
	elif tool == Tool.BULLDOZE:
		var first := model.bulldoze_many(cells)
		if first > 0:
			bulldozed.emit(first)
		else:
			build_denied.emit(TowerModel.Result.NOTHING_THERE)
		status_changed.emit("Removed %d item(s)." % first if first > 0 else TowerModel.result_text(TowerModel.Result.NOTHING_THERE))
	_refresh_preview()


## True for drag-sized sky lobby runs (placed all-or-nothing via `TowerModel.place_sky_run`).
func _is_sky_run(def: FacilityDef) -> bool:
	return def != null and def.is_structure() and def.floors == "sky"


func _report_place(def: FacilityDef, r: TowerModel.Result, count: int) -> void:
	if count > 0:
		placed.emit(def.id, count, def.kind)
		status_changed.emit("Built %s." % def.name if count == 1 else "Built %d x %s." % [count, def.name])
	else:
		build_denied.emit(r)
		status_changed.emit(TowerModel.result_text(r))


func _inspect(cell: Vector2i) -> void:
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


## True when Esc has something to clear: a drag, a non-INSPECT tool (placement ghost) or a
## selection (inspector panel / lift editor).
func esc_would_consume() -> bool:
	return _dragging or tool != Tool.INSPECT or _selected != null


## Esc step: cancel drag > back to INSPECT tool > clear selection. Returns true if it consumed
## the press (so the pause menu must not open), false if nothing was left to clear.
func handle_escape() -> bool:
	if _dragging:
		_cancel_drag()
		status_changed.emit("Cancelled.")
		return true
	if tool != Tool.INSPECT:
		select_tool(Tool.INSPECT)
		return true
	if _selected != null:
		_set_selected(null)
		status_changed.emit("Inspect: click a facility.")
		return true
	return false


func _cancel_or_exit() -> void:
	handle_escape()


func _cancel_drag() -> void:
	_dragging = false
	_panning = false
	_refresh_preview()


func _on_model_changed() -> void:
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
	if not _has_hover or (_over_ui and not _dragging):
		view.clear_preview()
		return
	var rects: Array[Dictionary] = []
	if tool == Tool.PLACE:
		var def := catalog.get_def(def_id)
		if def.is_structure():
			var cells: Array[Vector2i] = [_hover]
			if _dragging:
				cells = _drag_cells()
			var run_ok: bool = true
			if _is_sky_run(def) and _dragging:
				run_ok = model.check_place_sky_run(def_id, cells) == TowerModel.Result.OK
			for c in cells:
				var r := model.check_place(def_id, c)
				var ok: bool = r == TowerModel.Result.OK and run_ok
				rects.append({"cell": c, "size": Vector2i(1, 1), "valid": ok, "label": ""})
			if not cells.is_empty():
				var first := model.check_place(def_id, _hover)
				if report:
					status_changed.emit(def.name + (": ok" if first == TowerModel.Result.OK else ": " + TowerModel.result_text(first)))
		else:
			var c := _facility_cell(def, _hover)
			var r := model.check_place(def_id, c)
			rects.append({"cell": c, "size": Vector2i(def.width, def.floors_tall), "valid": r == TowerModel.Result.OK,
				"label": def.name if r == TowerModel.Result.OK else "%s - %s" % [def.name, TowerModel.result_text(r)]})
			if report:
				status_changed.emit(def.name + (": ok" if r == TowerModel.Result.OK else ": " + TowerModel.result_text(r)))
	elif tool == Tool.BULLDOZE:
		var cells: Array[Vector2i] = [_hover]
		if _dragging:
			cells = _drag_cells()
		for c in cells:
			var p := model.placement_at(c)
			if p != null:
				rects.append({"cell": p.cell, "size": Vector2i(p.width, p.floors_tall), "valid": false, "label": ""})
			elif model.structure_at(c) != "":
				rects.append({"cell": c, "size": Vector2i(1, 1), "valid": false, "label": ""})
	view.set_preview(rects)
