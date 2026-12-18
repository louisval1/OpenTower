class_name LinesOverlay
extends Node2D
## Draws the chosen utility's line cells in the tower view while the Lines tool is armed (design/utilities/04-ux.md
## s2.1, s3.1). Power is amber and solid, water blue and dashed, so colour is never the only cue. Risers are
## vertical strokes, branches horizontal. Redraws only on tool, utility, model and camera changes, never per frame.

const FILL_ALPHA: float = 0.24
const LINE_PX: float = 6.0
const DIM := Color(0.04, 0.04, 0.06, 0.75)  # tower to ~25% in the Utility view
const POWER_COPPER := Color(0.85, 0.47, 0.22)
const WATER_SKY := Color(0.35, 0.72, 0.98)
const LANE_POWER: float = 0.10  ## fraction of the cell height, just under the ceiling
const LANE_WATER: float = 0.22  ## the adjacent sub-lane below it
const RISER_X := {"power": 0.35, "water": 0.65}
const SOCKET_PX: float = 8.0  ## socket ring radius in screen px (~16 px diameter)
const OUTLINE := Color(0.08, 0.06, 0.06, 0.9)

var _model: TowerModel
var _controller: BuildController
var _camera: CameraRig
var _sim: Simulation


## Binds the model, the controller (tool and utility) and the camera (visible rect, zoom).
func setup(model: TowerModel, controller: BuildController, camera: CameraRig) -> void:
	z_index = 1  # above people and facilities (tags and sockets must not be crossed by person dots); the HUD is a CanvasLayer
	_model = model
	_controller = controller
	_camera = camera
	controller.tool_changed.connect(func(_t: int, _d: String) -> void: queue_redraw())
	controller.utility_view_changed.connect(func(_on: bool) -> void: queue_redraw())
	controller.lines_utility_changed.connect(func(_u: String) -> void: queue_redraw())
	model.changed.connect(queue_redraw)
	camera.moved.connect(func() -> void: if _controller.utility_view: queue_redraw())
	queue_redraw()


## Binds the simulation so rooms can show their service state (04-ux s3.2). Redraws on the minute tick, when
## the solve may have changed, but only while the tags are visible.
func bind_simulation(sim: Simulation) -> void:
	_sim = sim
	sim.minute_ticked.connect(func(_m: int) -> void: if _tags_visible(): queue_redraw())
	queue_redraw()


func _tags_visible() -> bool:
	return _sim != null and UtilityTags.should_show(_sim.utilities.cfg.enforce, _controller.utility_view)


## True when line cells are drawn: only in the Utility view. Normal view draws no branch/riser cells.
static func draws_lines(view_on: bool) -> bool:
	return view_on


## Glossy stroke colour of the Utility view (copper power, sky-blue water).
static func stroke_color(u: String) -> Color:
	return WATER_SKY if u == "water" else POWER_COPPER


## Ceiling-lane position (fraction of the cell height) of a utility's branch line.
static func lane_frac(u: String) -> float:
	return LANE_WATER if u == "water" else LANE_POWER


## Socket look for a port: {"filled": bool, "stub": bool, "alert": bool}. Lit ports are filled with a stub to the
## line; unlit ports are an empty ring, drawn with a red rim when the room is unserved (NONE, DEAD, FAULT).
static func socket_style(lit: bool, state: int) -> Dictionary:
	var down: bool = state == UtilityService.NONE or state == UtilityService.DEAD or state == UtilityService.FAULT
	return {"filled": lit, "stub": lit, "alert": (not lit) and down}


## Normal-view badge shape for a room state: "" (served, none), "slashed_bolt", "slashed_drop" or "overload".
static func badge_for_state(state: int, utility: String = "power") -> String:
	match UtilityTags.kind_of(state):
		UtilityTags.Kind.SERVED:
			return ""
		UtilityTags.Kind.SHED:
			return "overload"
	return "slashed_drop" if utility == "water" else "slashed_bolt"


## True when the room tint is dimmed in the normal view (no service at all).
static func dims_room(state: int) -> bool:
	return badge_for_state(state) in ["slashed_bolt", "slashed_drop"]


## Socket rings and stubs for the rooms on screen that draw utility `u`.
func _draw_sockets(u: String, vis: Rect2, zoom_f: float, lane: float) -> void:
	if _sim == null:
		return
	var svc: UtilityService = _sim.utilities
	var inv: float = 1.0 / zoom_f
	var cw: float = float(TowerGrid.CELL_W)
	var fh: float = float(TowerGrid.FLOOR_H)
	var col: Color = stroke_color(u)
	var red := Color(0.85, 0.2, 0.18)
	for p: TowerModel.Placement in _model.placements_cached():
		if not svc.draws(p.uid, u):
			continue
		var tl: Vector2 = TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + p.floors_tall - 1))
		if not vis.intersects(Rect2(tl, Vector2(float(p.width) * cw, float(p.floors_tall) * fh))):
			continue
		var pr: Dictionary = svc.ports(p.uid, u)
		var lit: Array = pr["lit"]
		var st: int = int(pr["state"])
		for c: Vector2i in pr["cells"]:
			var o: Vector2 = TowerGrid.cell_to_world(c)
			if not vis.has_point(o):
				continue
			var style: Dictionary = socket_style(lit.has(c), st)
			var y: float = o.y + fh * lane
			var x: float = o.x + cw * 0.5
			if c.x < p.cell.x:
				x = o.x + cw  # wall edge facing the room
			elif c.x >= p.cell.x + p.width:
				x = o.x
			var pos := Vector2(x, y)
			if bool(style["stub"]):
				draw_line(pos, Vector2(o.x + cw * 0.5, y), col, 3.0 * inv)
			var r: float = SOCKET_PX * inv
			if bool(style["filled"]):
				draw_circle(pos, r, col)
				draw_arc(pos, r, 0.0, TAU, 16, OUTLINE, 1.5 * inv)
			else:
				draw_circle(pos, r, Color(0.04, 0.04, 0.06, 0.8))
				draw_arc(pos, r, 0.0, TAU, 16, red if bool(style["alert"]) else col, 2.0 * inv)


## Open end caps: a small flat cap with a ring, so a line that stops mid-room visibly does not connect.
func _draw_end_caps(u: String, vis: Rect2, zoom_f: float, lane: float) -> void:
	if _sim == null:
		return
	var inv: float = 1.0 / zoom_f
	var col: Color = stroke_color(u)
	for c: Vector2i in _sim.utilities.open_ends(u):
		var o: Vector2 = TowerGrid.cell_to_world(c)
		if not vis.has_point(o):
			continue
		var pos := Vector2(o.x + float(TowerGrid.CELL_W) * 0.5, o.y + float(TowerGrid.FLOOR_H) * lane)
		draw_arc(pos, 5.0 * inv, 0.0, TAU, 12, col, 2.0 * inv)
		draw_line(pos + Vector2(0.0, -7.0 * inv), pos + Vector2(0.0, 7.0 * inv), OUTLINE, 3.0 * inv)
		draw_line(pos + Vector2(0.0, -6.0 * inv), pos + Vector2(0.0, 6.0 * inv), col, 1.5 * inv)


func _draw() -> void:
	if _model == null:
		return
	if not draws_lines(_controller.utility_view):
		_draw_tags(false)  # enforce on, overlay off: problem badges only
		return
	var dim_rect: Rect2 = _camera.get_visible_world_rect().grow(float(TowerGrid.CELL_W)) if _camera != null else Rect2(-1e6, -1e6, 2e6, 2e6)
	draw_rect(dim_rect, DIM)  # flat X-ray backdrop; room nodes are untouched
	var u: String = _controller.lines_utility
	var col: Color = stroke_color(u)
	var lane: float = lane_frac(u)
	var segs: Array[Vector2] = LinesStroke.segments(LinesStroke.is_dashed(u))
	var zoom_f: float = _camera.zoom.x if _camera != null else 1.0
	var w: float = LINE_PX / zoom_f
	var vis: Rect2 = _camera.get_visible_world_rect().grow(float(TowerGrid.CELL_W)) if _camera != null else Rect2(-1e6, -1e6, 2e6, 2e6)
	var cw: float = float(TowerGrid.CELL_W)
	var fh: float = float(TowerGrid.FLOOR_H)
	var shine: Color = col.lightened(0.55)
	for lyr: String in [LineNetwork.BRANCH, LineNetwork.RISER]:
		for c: Vector2i in _model.lines.cells(u, lyr):
			var o: Vector2 = TowerGrid.cell_to_world(c)
			if not vis.has_point(o):
				continue
			draw_rect(Rect2(o, Vector2(cw, fh)), Color(col.r, col.g, col.b, FILL_ALPHA))
			for s: Vector2 in segs:
				var a: Vector2
				var b: Vector2
				if lyr == LineNetwork.RISER:
					a = o + Vector2(cw * RISER_X.get(u, 0.35), fh * s.x)
					b = o + Vector2(cw * RISER_X.get(u, 0.35), fh * s.y)
				else:
					a = o + Vector2(cw * s.x, fh * lane)
					b = o + Vector2(cw * s.y, fh * lane)
				draw_line(a, b, OUTLINE, w + 2.0 / zoom_f)
				draw_line(a, b, col, w)
				draw_line(a + Vector2(0.0, -w * 0.22), b + Vector2(0.0, -w * 0.22), shine, w * 0.28)  # gloss streak
	_draw_sockets(u, vis, zoom_f, lane)
	_draw_end_caps(u, vis, zoom_f, lane)
	_draw_tags(true)


## Room service tags. Overlay on: every room that draws the chosen utility (tick, or hatch + glyph + label).
## Overlay off (enforce on only): a small glyph badge on rooms that lack a utility, nothing for served rooms.
func _draw_tags(overlay_on: bool) -> void:
	if _sim == null or not UtilityTags.should_show(_sim.utilities.cfg.enforce, overlay_on):
		return
	var svc: UtilityService = _sim.utilities
	var zoom_f: float = _camera.zoom.x if _camera != null else 1.0
	var inv: float = 1.0 / zoom_f
	var vis: Rect2 = _camera.get_visible_world_rect().grow(float(TowerGrid.CELL_W) * 4.0) if _camera != null else Rect2(-1e6, -1e6, 2e6, 2e6)
	var font: Font = ThemeDB.fallback_font
	for p: TowerModel.Placement in _model.placements_cached():
		var util: String = ""
		var st: int = UtilityService.OK
		for u: String in svc.cfg.utilities:
			if not svc.draws(p.uid, u):
				continue
			if overlay_on:
				if u == _controller.lines_utility:
					util = u
					st = svc.state(p.uid, u)
			elif svc.is_down(p.uid, u):
				util = u
				st = svc.state(p.uid, u)
				break
		if util == "":
			continue
		var tl: Vector2 = TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + p.floors_tall - 1))
		var rect := Rect2(tl, Vector2(float(p.width * TowerGrid.CELL_W), float(p.floors_tall * TowerGrid.FLOOR_H)))
		if not vis.intersects(rect):
			continue
		var tg: Dictionary = UtilityTags.tag(st, util)
		var col: Color = tg["color"] as Color
		var pat: String = String(tg["pattern"])
		if pat != UtilityTags.PATTERN_NONE:
			var inner: Rect2 = rect.grow(-2.0 * inv)
			var segs: PackedVector2Array = UtilityTags.hatch_segments(inner, UtilityTags.spacing_of(pat) * inv, pat == UtilityTags.PATTERN_HATCH_BACK)
			for i: int in range(0, segs.size(), 2):
				draw_line(segs[i], segs[i + 1], Color(col.r, col.g, col.b, 0.5), 1.5 * inv)
			draw_rect(inner, col, false, 3.0 * inv)
		# Glyph badge and label in screen-pixel units anchored at the room's top-right corner.
		draw_set_transform(tl + Vector2(rect.size.x, 0.0), 0.0, Vector2(inv, inv))
		var gc := Vector2(-14.0, 14.0)
		draw_circle(gc, 11.0, Color(0.08, 0.06, 0.06, 0.92))
		draw_arc(gc, 11.0, 0.0, TAU, 20, col, 2.0)
		_draw_glyph(String(tg["glyph"]), gc, col)
		var label: String = String(tg["label"]) if overlay_on else ""
		if label != "" and rect.size.x * zoom_f >= 90.0:
			var fs: int = 13
			var tw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var lx: float = -rect.size.x * zoom_f + 8.0 if tw + 40.0 > rect.size.x * zoom_f else -(tw + 34.0)
			var pad := Rect2(Vector2(lx - 4.0, 5.0), Vector2(tw + 8.0, 18.0))
			draw_rect(pad, Color(0.08, 0.06, 0.06, 0.88))
			draw_string(font, Vector2(lx, 19.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.96))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Glyph primitives at `c` (screen-pixel units): tick, plug with a cross, warning triangle, slashed circle.
func _draw_glyph(glyph: String, c: Vector2, col: Color) -> void:
	match glyph:
		UtilityTags.GLYPH_TICK:
			draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5.5, -4)]), col, 2.5)
		UtilityTags.GLYPH_PLUG_CROSS:
			draw_line(c + Vector2(-3, -6), c + Vector2(-3, -2), col, 2.0)  # plug prongs
			draw_line(c + Vector2(3, -6), c + Vector2(3, -2), col, 2.0)
			draw_rect(Rect2(c + Vector2(-5, -2), Vector2(10, 5)), col, true)  # plug body
			draw_line(c + Vector2(-6, 6), c + Vector2(6, -6), Color(1, 1, 1, 0.95), 1.8)  # cross strokes
			draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), Color(1, 1, 1, 0.95), 1.8)
		UtilityTags.GLYPH_TRIANGLE:
			draw_polyline(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 5), c + Vector2(-6, 5), c + Vector2(0, -6)]), col, 2.0)
			draw_line(c + Vector2(0, -2), c + Vector2(0, 1.5), col, 2.0)
			draw_circle(c + Vector2(0, 3.6), 1.0, col)
		UtilityTags.GLYPH_SLASH:
			draw_arc(c, 5.5, 0.0, TAU, 14, col, 2.0)
			draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), col, 2.2)


## Normal-view badge at `c` (screen-pixel units): shape carries the meaning, no text. No service is a slashed bolt or
## drop with a red rim; overloaded is a triangle with a bar in warm white with a copper edge.
func _draw_badge(kind: String, c: Vector2) -> void:
	var red := Color(0.85, 0.2, 0.18)
	var warm := Color(1.0, 0.96, 0.86)
	match kind:
		"slashed_bolt", "slashed_drop":
			draw_circle(c, 11.0, Color(0.08, 0.06, 0.06, 0.92))
			draw_arc(c, 11.0, 0.0, TAU, 20, red, 2.5)
			if kind == "slashed_bolt":
				draw_colored_polygon(PackedVector2Array([c + Vector2(1, -7), c + Vector2(-4, 1), c + Vector2(0, 1), c + Vector2(-1, 7), c + Vector2(4, -1), c + Vector2(0, -1)]), warm)
			else:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(-4.5, 1), c + Vector2(-3, 5), c + Vector2(0, 6.5), c + Vector2(3, 5), c + Vector2(4.5, 1)]), warm)
			draw_line(c + Vector2(-7, 7), c + Vector2(7, -7), red, 2.4)
		"overload":
			var tri := PackedVector2Array([c + Vector2(0, -10), c + Vector2(10, 8), c + Vector2(-10, 8)])
			draw_colored_polygon(tri, warm)
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), POWER_COPPER, 2.4)
			draw_line(c + Vector2(0, -4), c + Vector2(0, 1.5), Color(0.25, 0.12, 0.06), 2.2)
			draw_circle(c + Vector2(0, 4.6), 1.2, Color(0.25, 0.12, 0.06))
