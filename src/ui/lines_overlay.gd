class_name LinesOverlay
extends Node2D
## Draws the chosen utility's line cells in the tower view while the Lines tool is armed (design/utilities/04-ux.md
## s2.1, s3.1). Power is amber and solid, water blue and dashed, so colour is never the only cue. Risers are
## vertical strokes, branches horizontal. Redraws only on tool, utility, model and camera changes, never per frame.

const FILL_ALPHA: float = 0.24
const LINE_PX: float = 6.0
const OUTLINE := Color(0.08, 0.06, 0.06, 0.9)

var _model: TowerModel
var _controller: BuildController
var _camera: CameraRig


## Binds the model, the controller (tool and utility) and the camera (visible rect, zoom).
func setup(model: TowerModel, controller: BuildController, camera: CameraRig) -> void:
	_model = model
	_controller = controller
	_camera = camera
	controller.tool_changed.connect(func(_t: int, _d: String) -> void: queue_redraw())
	controller.lines_utility_changed.connect(func(_u: String) -> void: queue_redraw())
	model.changed.connect(queue_redraw)
	camera.moved.connect(func() -> void: if _controller.tool == BuildController.Tool.LINES: queue_redraw())
	queue_redraw()


func _draw() -> void:
	if _model == null or _controller.tool != BuildController.Tool.LINES:
		return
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
