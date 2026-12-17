class_name EventsOverlay
extends Node2D
## Placeholder drawing for M6 events (spec m6 section 10, B2): flame glyph plus red tint on burning and scorched
## facilities, hatching on closed floors, bug glyph plus tint on infested rooms, package marker on the scare
## floor, star marker on the critic's suite. Colour is never the only cue (each has a glyph or hatch). Draws only
## while an event or closure is active; redraws on minute ticks and event signals, never per frame.
## Power-cut dimming is not drawn here: Main multiplies the day-night ambient and glow by `sim.power_dim_factor()`.

const FIRE := Color(0.95, 0.25, 0.1, 0.38)
const FLAME := Color(1.0, 0.62, 0.1, 1.0)
const FLAME_CORE := Color(1.0, 0.92, 0.4, 1.0)
const SCORCH := Color(0.05, 0.04, 0.04, 0.45)
const HATCH := Color(0.9, 0.8, 0.2, 0.55)
const CLOSED := Color(0.1, 0.1, 0.12, 0.35)
const PEST := Color(0.5, 0.8, 0.2, 0.3)
const PEST_GLYPH := Color(0.15, 0.3, 0.05, 1.0)
const BOX := Color(0.85, 0.65, 0.35, 1.0)
const STAR := Color(1.0, 0.85, 0.2, 1.0)
const OUTLINE := Color(0.08, 0.06, 0.06, 1.0)

var _sim: Simulation
var _camera: CameraRig
var _dirty: bool = true
var _active: bool = false
var _flame := PackedVector2Array()


## Binds the simulation and camera (zoom keeps glyphs readable).
func setup(sim: Simulation, camera: CameraRig) -> void:
	_sim = sim
	_camera = camera
	sim.minute_ticked.connect(func(_m: int) -> void: _refresh())
	sim.event_started.connect(func(_r: EventRecord) -> void: _refresh())
	sim.event_ended.connect(func(_r: EventRecord) -> void: _refresh())
	sim.event_phase_changed.connect(func(_r: EventRecord, _a: int, _b: int) -> void: _refresh())
	camera.moved.connect(func() -> void: if _active: queue_redraw())
	_flame = PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.85, 0.45), Vector2(0.75, 1.0),
			Vector2(0.25, 1.0), Vector2(0.15, 0.45), Vector2(0.35, 0.6)])
	_refresh()


## Re-evaluates whether anything needs drawing and requests one redraw. Public so a capture can force it.
func _refresh() -> void:
	var was := _active
	_active = not _sim.events.active().is_empty() or not _sim.closed_floor_list().is_empty() \
			or not _sim.infested_rooms.is_empty()
	if _active or was:
		queue_redraw()


func _draw() -> void:
	if _sim == null or not _active:
		return
	var z: float = _camera.zoom.x if _camera != null else 1.0
	var vis: Rect2 = _camera.get_visible_world_rect() if _camera != null else Rect2(-1e6, -1e6, 2e6, 2e6)
	var lot_w := float(TowerGrid.LOT_CELLS * TowerGrid.CELL_W)
	for f in _sim.closed_floor_list():
		var r := Rect2(0.0, -(f + 1) * TowerGrid.FLOOR_H, lot_w, TowerGrid.FLOOR_H)
		if r.intersects(vis):
			_hatch(r, z)
	for uid: int in _sim.infested_rooms.keys():
		var p: TowerModel.Placement = _sim.model.placement(uid)
		if p != null and _rect(p).intersects(vis):
			var r2 := _rect(p)
			draw_rect(r2, PEST)
			_bug(r2, z)
	for rec: EventRecord in _sim.events.active():
		if rec is FireEvent:
			_draw_fire(rec as FireEvent, vis, z)
		elif rec.type == ScareEvent.TYPE:
			_draw_scare(rec, vis, z)
		elif rec is CriticEvent:
			var cp: TowerModel.Placement = _sim.model.placement(rec.target_uid)
			if cp != null and _rect(cp).intersects(vis):
				_star(_rect(cp), z)


func _draw_fire(fe: FireEvent, vis: Rect2, z: float) -> void:
	for uid: int in fe.scorched:
		var sp: TowerModel.Placement = _sim.model.placement(uid)
		if sp != null and _rect(sp).intersects(vis):
			draw_rect(_rect(sp), SCORCH)
	for uid: int in fe.burning:
		var p: TowerModel.Placement = _sim.model.placement(uid)
		if p == null or not _rect(p).intersects(vis):
			continue
		var r := _rect(p)
		draw_rect(r, FIRE)
		_hatch(r, z, Color(FLAME.r, FLAME.g, FLAME.b, 0.7))
		var n := clampi(int(r.size.x / (TowerGrid.CELL_W * 3.0)), 1, 6)
		var sz := minf(r.size.y * 0.8, r.size.x / float(n) * 0.9)
		sz = maxf(sz, 22.0 / z)
		for i in n:
			var c := Vector2(r.position.x + r.size.x * (float(i) + 0.5) / float(n) - sz * 0.5, r.end.y - sz - 2.0)
			_flame_at(c, sz)


func _draw_scare(rec: EventRecord, vis: Rect2, z: float) -> void:
	var tp: TowerModel.Placement = _sim.model.placement(rec.target_uid)
	if tp == null:
		return
	var r := _rect(tp)
	if not r.intersects(vis):
		return
	var s := maxf(minf(r.size.y * 0.5, 40.0), 18.0 / z)
	var b := Rect2(r.position.x + r.size.x * 0.5 - s * 0.5, r.end.y - s - 2.0, s, s)
	draw_rect(b, BOX)
	draw_rect(b, OUTLINE, false, maxf(2.0 / z, 1.0))
	draw_line(b.position + Vector2(s * 0.5, 0.0), b.position + Vector2(s * 0.5, s), OUTLINE, maxf(1.5 / z, 1.0))
	draw_string(ThemeDB.fallback_font, b.position + Vector2(s * 0.2, s * 0.85), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 0.7), OUTLINE)


func _flame_at(pos: Vector2, sz: float) -> void:
	var pts := PackedVector2Array()
	for v: Vector2 in _flame:
		pts.append(pos + v * sz)
	draw_colored_polygon(pts, FLAME)
	var core := PackedVector2Array()
	for v: Vector2 in _flame:
		core.append(pos + Vector2(0.5, 0.75) * sz + (v - Vector2(0.5, 0.75)) * sz * 0.45)
	draw_colored_polygon(core, FLAME_CORE)
	pts.append(pts[0])
	draw_polyline(pts, OUTLINE, 1.5)


func _bug(r: Rect2, z: float) -> void:
	var s := maxf(minf(r.size.y * 0.3, 18.0), 10.0 / z)
	var c := Vector2(r.end.x - s * 1.2, r.end.y - s * 1.2)
	draw_circle(c, s * 0.5, PEST_GLYPH)
	for i in 3:
		var y := (float(i) - 1.0) * s * 0.4
		draw_line(c + Vector2(-s * 0.8, y), c + Vector2(s * 0.8, y), PEST_GLYPH, maxf(1.5 / z, 1.0))


func _star(r: Rect2, z: float) -> void:
	var c := Vector2(r.end.x - 24.0, r.position.y + 24.0)
	var rad := maxf(14.0, 18.0 / z)
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + float(i) * PI / 5.0
		var rr := rad if i % 2 == 0 else rad * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, STAR)
	pts.append(pts[0])
	draw_polyline(pts, OUTLINE, 1.5)


func _hatch(r: Rect2, z: float, col: Color = HATCH) -> void:
	if col == HATCH:
		draw_rect(r, CLOSED)
	var step := maxf(24.0, 12.0 / z)
	var w := maxf(2.0 / z, 1.0)
	var x := -r.size.y
	while x < r.size.x:
		var a := Vector2(maxf(x, 0.0), r.size.y - maxf(-x, 0.0))
		var b := Vector2(minf(x + r.size.y, r.size.x), maxf(r.size.y - (r.size.x - x), 0.0))
		if x + r.size.y > 0.0:
			draw_line(r.position + a, r.position + b, col, w)
		x += step
	draw_rect(r, col, false, w)


func _rect(p: TowerModel.Placement) -> Rect2:
	return Rect2(TowerGrid.cell_to_world(Vector2i(p.cell.x, p.cell.y + p.floors_tall - 1)),
			Vector2(p.width * TowerGrid.CELL_W, p.floors_tall * TowerGrid.FLOOR_H - TowerGrid.SLAB_H))
