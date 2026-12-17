class_name PeopleView
extends Node2D
## Draws the simulation's people as placeholder figures (capsule body + head) in the walking
## band of each floor, in front of facility art. Child of TowerView so it draws after it.
##
## Pure presentation: reads Simulation.people_view_rows() (culled, no per-person allocation), owns no game state, one canvas item for
## every person (no node per person). Off-camera people are culled. Art-agnostic: swap
## _draw_figure for sprite drawing when the M2 people sheet lands.
## Implements design/quick-specs/m2-people-and-time.md section 3.2 (walking band, lanes) and 8 (view).

## Placeholder figure, scaled from the old 32 px prototype (about 44 px tall) until the people art lands (AR-006, 112 px).
const BODY_W := 8.0 * TowerGrid.LEGACY_SCALE
const BODY_H := 14.0 * TowerGrid.LEGACY_SCALE
const HEAD_R := 4.0 * TowerGrid.LEGACY_SCALE
const CALM := Color("#4C8DB5")
const UNEASY := Color("#F2B33D")
const ANGRY := Color("#D9534F")
const OUTLINE := Color(0.08, 0.1, 0.14, 0.9)

var sim: Simulation
var _rows := PackedFloat32Array()  ## reused row buffer for Simulation.people_view_rows
## Camera used for culling; if null the viewport canvas transform is used.
var camera: CameraRig:
	set(value):
		camera = value
		if camera != null and not camera.moved.is_connected(queue_redraw):
			camera.moved.connect(queue_redraw)


## Binds the simulation to draw.
func setup(p_sim: Simulation, p_camera: CameraRig) -> void:
	sim = p_sim
	camera = p_camera
	queue_redraw()


func _process(_delta: float) -> void:
	if sim != null:
		queue_redraw()


## Foot position (world) of a person: inside the walking band of the floor, lane 0 nearest the
## viewer (lowest on screen). `band_frac` and `lane_count` come from SimConfig.
static func foot_position(x_cells: float, floor_pos: float, lane: int, band_frac: float, lane_count: int) -> Vector2:
	var band_h: float = band_frac * float(TowerGrid.FLOOR_H)
	var slab_top: float = -floor_pos * float(TowerGrid.FLOOR_H) - float(TowerGrid.SLAB_H)
	var depth: float = (float(lane % maxi(lane_count, 1)) + 0.5) / float(maxi(lane_count, 1))
	return Vector2(x_cells * float(TowerGrid.CELL_W), slab_top - depth * band_h)


## Tint colour for a stress tint.
static func tint_color(t: StressModel.Tint) -> Color:
	match t:
		StressModel.Tint.UNEASY:
			return UNEASY
		StressModel.Tint.ANGRY:
			return ANGRY
	return CALM


func _visible_rect() -> Rect2:
	if camera != null:
		return camera.get_visible_world_rect()
	return get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()


func _draw() -> void:
	if sim == null:
		return
	var vis := _visible_rect().grow(float(TowerGrid.CELL_W))
	var cfg := sim.config
	# Visible world rect -> cell space (x cells, y floors up), one floor and one cell of margin.
	var cw := float(TowerGrid.CELL_W)
	var fh := float(TowerGrid.FLOOR_H)
	var cells := Rect2(vis.position.x / cw - 1.0, -vis.end.y / fh - 1.0, vis.size.x / cw + 2.0, vis.size.y / fh + 2.0)
	var n := sim.people_view_rows(cells, _rows)
	# Far lanes first so nearer lanes overlap them.
	for li in range(cfg.lane_count - 1, -1, -1):
		for i in n:
			var o := i * Simulation.VIEW_ROW_STRIDE
			var lane := int(_rows[o + 2])
			if lane % cfg.lane_count != li:
				continue
			var foot := foot_position(_rows[o], _rows[o + 1], lane, cfg.band_height_frac, cfg.lane_count)
			if not vis.has_point(foot):
				continue
			_draw_figure(foot, tint_color(int(_rows[o + 3]) as StressModel.Tint), li)


func _draw_figure(foot: Vector2, col: Color, lane: int) -> void:
	var shade := 1.0 - 0.06 * float(lane)
	var c := Color(col.r * shade, col.g * shade, col.b * shade)
	var body := Rect2(foot.x - BODY_W * 0.5, foot.y - BODY_H, BODY_W, BODY_H)
	draw_rect(body.grow(TowerGrid.LEGACY_SCALE), OUTLINE)
	draw_rect(body, c)
	var head := Vector2(foot.x, foot.y - BODY_H - HEAD_R + TowerGrid.LEGACY_SCALE)
	draw_circle(head, HEAD_R + TowerGrid.LEGACY_SCALE, OUTLINE)
	draw_circle(head, HEAD_R, Color("#E8C9A0"))
