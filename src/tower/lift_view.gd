class_name LiftView
extends Node2D
## Draws lift shafts, cars, stop markers, queue counts and the wait overlay (placeholder art).
##
## Pure presentation: reads TowerModel (shaft placements) and Simulation.lifts (cars, queues,
## overlay levels), owns no game state. Child of TowerView, added before PeopleView so figures
## draw in front. Riders are drawn as a count badge inside the car (PeopleView skips them).
## Implements design/quick-specs/m3-lifts.md sections 3.1, 3.6 (overlay) and 8 (view).

const SHAFT_WALL := Color("#2B303B")
const SHAFT_STOP := Color("#F2B33D")
const CAR_BODY := Color("#8A8FA3")
const CAR_DOOR := Color("#4A4F60")
const CAR_INSIDE := Color("#1E2229")
const CAR_FILL := Color("#4C8DB5")
const BADGE_BG := Color("#1E2A3F")
const OUTLINE := Color(0.08, 0.1, 0.14, 0.9)
## Overlay colours per LiftSystem.Level (GREY, GREEN, YELLOW, ORANGE, RED), spec 3.6.
const LEVEL_COLORS: Array[Color] = [
	Color("#8C8F96", 0.35), Color("#5FA36A", 0.45), Color("#E8D44D", 0.5), Color("#E8893A", 0.55), Color("#D9534F", 0.6)]
## Colour-blind safe cue per level: letter and hatch spacing in pixels (0 = none).
const LEVEL_LETTERS: Array[String] = ["-", "G", "Y", "O", "R"]
const LEVEL_HATCH: Array[int] = [0, 0, 96, 48, 24]
const MARGIN := 3.0 * TowerGrid.LEGACY_SCALE

var model: TowerModel
var sim: Simulation
var camera: CameraRig:
	set(value):
		camera = value
		if camera != null and not camera.moved.is_connected(queue_redraw):
			camera.moved.connect(queue_redraw)
var overlay_on: bool = false


func setup(p_model: TowerModel, p_sim: Simulation, p_camera: CameraRig) -> void:
	model = p_model
	sim = p_sim
	camera = p_camera
	queue_redraw()


## Turns the wait overlay on or off (connected to Hud.lift_overlay_toggled).
func set_overlay(on: bool) -> void:
	overlay_on = on
	queue_redraw()


func _process(_delta: float) -> void:
	if sim != null:
		queue_redraw()


## World rect of a car at fractional floor `floor_pos` in the shaft whose left cell column is `cell_x`.
static func car_rect(cell_x: int, width: int, floor_pos: float) -> Rect2:
	var wall_h: float = float(TowerGrid.FLOOR_H - TowerGrid.SLAB_H)
	var y: float = -floor_pos * float(TowerGrid.FLOOR_H) - float(TowerGrid.SLAB_H) - wall_h
	return Rect2(float(cell_x * TowerGrid.CELL_W) + MARGIN * 2.0, y + MARGIN,
			float(width * TowerGrid.CELL_W) - MARGIN * 4.0, wall_h - MARGIN * 2.0)


## Door opening 0..1 for a car state; timer counts steps inside the opening/closing phase.
static func door_open_frac(state: int, timer: int, door_steps: int) -> float:
	match state:
		LiftCar.State.LOADING:
			return 1.0
		LiftCar.State.DOORS_OPENING:
			return clampf(float(timer) / float(maxi(door_steps, 1)), 0.0, 1.0)
		LiftCar.State.DOORS_CLOSING:
			return clampf(1.0 - float(timer) / float(maxi(door_steps, 1)), 0.0, 1.0)
	return 0.0


## World rect of one floor row of the shaft column (for walls and stop markers).
static func segment_rect(cell_x: int, width: int, floor_index: int) -> Rect2:
	var wall_h: float = float(TowerGrid.FLOOR_H - TowerGrid.SLAB_H)
	return Rect2(float(cell_x * TowerGrid.CELL_W), -float(floor_index) * float(TowerGrid.FLOOR_H) - float(TowerGrid.SLAB_H) - wall_h,
			float(width * TowerGrid.CELL_W), wall_h)


func _visible_rect() -> Rect2:
	if camera != null:
		return camera.get_visible_world_rect()
	return get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()


func _draw() -> void:
	if model == null or sim == null:
		return
	var vis := _visible_rect().grow(float(TowerGrid.CELL_W) * 2.0)
	var zoom_f := camera.zoom.x if camera != null else 1.0
	var font := ThemeDB.fallback_font
	var fsize := clampi(roundi(14.0 / zoom_f), 12, 26)
	if overlay_on:
		_draw_overlay(vis, font, fsize)
	for p in model.placements():
		var def := model.catalog.get_def(p.def_id)
		if def == null or not def.is_shaft():
			continue
		_draw_shaft(p, vis, font, fsize, zoom_f)


func _draw_shaft(p: TowerModel.Placement, vis: Rect2, font: Font, fsize: int, zoom_f: float) -> void:
	var sh: LiftShaft = sim.lifts.shaft(p.uid)
	var k := TowerGrid.LEGACY_SCALE
	for f in range(p.cell.y, p.cell.y + p.floors_tall):
		var r := segment_rect(p.cell.x, p.width, f)
		if not r.intersects(vis):
			continue
		draw_rect(r, SHAFT_WALL)
		draw_rect(r.grow(-1.0), Color(0, 0, 0, 0), false, 1.0 / zoom_f)
		var is_stop := sh == null or sh.is_stop(f)
		if is_stop:  # stop marker: amber landing bar and call lamp
			draw_rect(Rect2(r.position.x + 2.0 * k, r.end.y - 5.0 * k, r.size.x - 4.0 * k, 4.0 * k), SHAFT_STOP)
			var lamp := Vector2(r.end.x - 7.0 * k, r.position.y + r.size.y * 0.45)
			draw_circle(lamp, 3.0 * k, SHAFT_STOP if sh != null and sh.queue_length(f) > 0 else CAR_DOOR)
		if sh != null:
			var q := sh.queue_length(f)
			if q > 0:
				var shown := mini(q, sim.config.lifts.queue_draw_max) if sim.config.lifts.queue_draw_max > 0 else q
				var txt := str(q) if q == shown else "%d+" % q
				draw_string(font, Vector2(r.position.x + 3.0 * k, r.position.y + float(fsize) + 1.0), txt,
						HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)
	if sh == null:  # lone segment: no cars run yet
		var r0 := segment_rect(p.cell.x, p.width, p.cell.y)
		draw_string(font, r0.position + Vector2(4.0, r0.size.y * 0.5), "Lift (needs 2+ floors)",
				HORIZONTAL_ALIGNMENT_LEFT, r0.size.x - 6.0, maxi(fsize - 4, 9), Color.WHITE)
		return
	for car: LiftCar in sh.cars:
		_draw_car(p, car, font, fsize)


func _draw_car(p: TowerModel.Placement, car: LiftCar, font: Font, fsize: int) -> void:
	var lc: LiftConfig = sim.config.lifts
	var k := TowerGrid.LEGACY_SCALE
	var r := car_rect(p.cell.x, p.width, sim.lifts.car_floor_pos(car))
	draw_rect(r.grow(1.0), OUTLINE)
	draw_rect(r, CAR_BODY)
	var open := door_open_frac(car.state, car.timer, lc.door_steps)
	# Interior shows through the doorway; doors slide to the sides as they open.
	var gap := r.size.x * 0.7 * open
	if open > 0.0:
		draw_rect(Rect2(r.get_center().x - gap * 0.5, r.position.y + 4.0 * k, gap, r.size.y - 4.0 * k), CAR_INSIDE)
	var door_w := (r.size.x - gap) * 0.5
	draw_rect(Rect2(r.position.x, r.position.y + 4.0 * k, door_w, r.size.y - 4.0 * k), CAR_DOOR)
	draw_rect(Rect2(r.end.x - door_w, r.position.y + 4.0 * k, door_w, r.size.y - 4.0 * k), CAR_DOOR)
	# Occupancy bar along the bottom of the car and a count badge.
	var n := car.riders.size()
	var frac := clampf(float(n) / float(maxi(lc.car_capacity, 1)), 0.0, 1.0)
	draw_rect(Rect2(r.position.x, r.end.y - 5.0 * k, r.size.x, 5.0 * k), OUTLINE)
	draw_rect(Rect2(r.position.x, r.end.y - 5.0 * k, r.size.x * frac, 5.0 * k), CAR_FILL if n < lc.car_capacity else Color("#D9534F"))
	if n > 0:
		var c := Vector2(r.end.x - 11.0 * k, r.position.y + 13.0 * k)
		draw_circle(c, 11.0 * k, BADGE_BG)
		draw_string(font, c + Vector2(-10.0, fsize * 0.35), str(n), HORIZONTAL_ALIGNMENT_CENTER, 20.0, fsize, Color.WHITE)
	# Direction arrow.
	if car.dir != 0:
		var m := Vector2(r.position.x + 9.0 * k, r.position.y + 10.0 * k)
		var d := -float(car.dir)
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, 5.0 * d * k), m + Vector2(-5.0 * k, -3.0 * d * k), m + Vector2(5.0 * k, -3.0 * d * k)]), Color.WHITE)


func _draw_overlay(vis: Rect2, font: Font, fsize: int) -> void:
	var f_lo := maxi(TowerGrid.MIN_FLOOR, ceili(-vis.end.y / TowerGrid.FLOOR_H) - 1)
	var f_hi := mini(model.top_floor(), ceili(-vis.position.y / TowerGrid.FLOOR_H) - 1)
	for f in range(f_lo, f_hi + 1):
		var level: int = sim.lift_overlay_level(f)
		var col := LEVEL_COLORS[level]
		var run_start := -1
		for x in range(0, TowerGrid.LOT_CELLS + 1):
			var has := x < TowerGrid.LOT_CELLS and model.structure_at(Vector2i(x, f)) != ""
			if has and run_start < 0:
				run_start = x
			elif not has and run_start >= 0:
				_overlay_run(run_start, x, f, level, col)
				run_start = -1
	# Letter next to each floor label column (left of the lot).
	for f in range(f_lo, f_hi + 1):
		var level: int = sim.lift_overlay_level(f)
		var y := float(-f * TowerGrid.FLOOR_H) - 40.0 * TowerGrid.LEGACY_SCALE
		draw_string(font, Vector2(-30.0 * TowerGrid.LEGACY_SCALE, y), LEVEL_LETTERS[level], HORIZONTAL_ALIGNMENT_CENTER, 24.0, fsize + 6, LEVEL_COLORS[level].lightened(0.3) if level > 0 else Color.WHITE)


func _overlay_run(xa: int, xb: int, f: int, level: int, col: Color) -> void:
	var r := segment_rect(xa, xb - xa, f)
	draw_rect(r, col)
	draw_string(ThemeDB.fallback_font, r.position + Vector2(10.0, 26.0), LEVEL_LETTERS[level], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.05, 0.05, 0.08, 0.85))
	var step := LEVEL_HATCH[level]
	if step > 0:  # hatching: tighter lines for worse levels
		var x := r.position.x
		while x < r.end.x:
			draw_line(Vector2(x, r.end.y), Vector2(minf(x + r.size.y, r.end.x), r.end.y - minf(r.size.y, r.end.x - x)), Color(0, 0, 0, 0.35), 2.0)
			x += float(step)
