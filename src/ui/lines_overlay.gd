class_name LinesOverlay
extends Node2D
## Draws the chosen utility's line cells in the tower view while the Lines tool is armed (design/utilities/04-ux.md
## s2.1, s3.1). Power is amber and solid, water blue and dashed, so colour is never the only cue. Risers are
## vertical strokes, branches horizontal. Redraws only on tool, utility, model and camera changes, never per frame.

const FILL_ALPHA: float = 0.24
const LINE_PX: float = 6.0
const DIM := Color(0.04, 0.04, 0.06, 0.75)  # tower to ~25% in the Utility view
const OUTLINE := Color(0.08, 0.06, 0.06, 0.9)

var _model: TowerModel
var _controller: BuildController
var _camera: CameraRig
var _sim: Simulation


## Binds the model, the controller (tool and utility) and the camera (visible rect, zoom).
func setup(model: TowerModel, controller: BuildController, camera: CameraRig) -> void:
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


func _draw() -> void:
	if _model == null:
		return
	if not draws_lines(_controller.utility_view):
		_draw_tags(false)  # enforce on, overlay off: problem badges only
		return
	var dim_rect: Rect2 = _camera.get_visible_world_rect().grow(float(TowerGrid.CELL_W)) if _camera != null else Rect2(-1e6, -1e6, 2e6, 2e6)
	draw_rect(dim_rect, DIM)  # flat X-ray backdrop; room nodes are untouched
	var u: String = _controller.lines_utility
	var col: Color = LinesStroke.color_of(u)
	var frac: float = 0.65 if u == "water" else 0.35  # the two utilities sit on different sub-lanes of a cell
	var segs: Array[Vector2] = LinesStroke.segments(LinesStroke.is_dashed(u))
	var zoom_f: float = _camera.zoom.x if _camera != null else 1.0
	var w: float = LINE_PX / zoom_f
	var vis: Rect2 = _camera.get_visible_world_rect().grow(float(TowerGrid.CELL_W)) if _camera != null else Rect2(-1e6, -1e6, 2e6, 2e6)
	var cw: float = float(TowerGrid.CELL_W)
	var fh: float = float(TowerGrid.FLOOR_H)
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
					a = o + Vector2(cw * frac, fh * s.x)
					b = o + Vector2(cw * frac, fh * s.y)
				else:
					a = o + Vector2(cw * s.x, fh * frac)
					b = o + Vector2(cw * s.y, fh * frac)
				draw_line(a, b, OUTLINE, w + 2.0 / zoom_f)
				draw_line(a, b, col, w)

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
