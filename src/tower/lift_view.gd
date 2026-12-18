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
const CAR_FILL := ThemeTokens.LIFT_CAR_FILL
const BADGE_BG := Color("#1E2A3F")
const OUTLINE := Color(0.08, 0.1, 0.14, 0.9)
## Overlay colours per LiftSystem.Level (GREY, GREEN, YELLOW, ORANGE, RED), spec 3.6.
const LEVEL_COLORS: Array[Color] = [
	Color("#8C8F96", 0.35), Color("#5FA36A", 0.45), ThemeTokens.LEVEL_YELLOW * Color(1, 1, 1, 0.5), ThemeTokens.LEVEL_ORANGE * Color(1, 1, 1, 0.55), ThemeTokens.ALERT_RED * Color(1, 1, 1, 0.6)]
## Colour-blind safe cue per level: letter and hatch spacing in pixels (0 = none).
const LEVEL_LETTERS: Array[String] = ["-", "G", "Y", "O", "R"]
const LEVEL_HATCH: Array[int] = [0, 0, 96, 48, 24]
const MARGIN := 3.0 * TowerGrid.LEGACY_SCALE
## Glossy 3D lift art (design/asset-requests/AR-007-glossy-lifts.md). Missing files fall back to the
## procedural drawing below.
const SPRITE_DIR := "res://assets/sprites/glossy/lift/"
const TEX_SHAFT := "env_lift_shaft_256x256.png"
const TEX_CAP_TOP := "env_lift_cap_top_256x128.png"
const TEX_CAP_PIT := "env_lift_cap_pit_256x96.png"
const TEX_DOOR_CLOSED := "env_lift_door_closed_256x256.png"
const TEX_DOOR_OPEN := "env_lift_door_open_0%d_256x256.png"
const TEX_CABS: Array[String] = ["env_lift_cab_empty_224x160.png", "env_lift_cab_pax2_224x160.png",
		"env_lift_cab_pax4_224x160.png", "env_lift_cab_pax6_224x160.png"]
## Service lift (staff only) art: same anchors, different shaft/door/cab set; cab_cart while carrying anyone.
const TEX_SERVICE_SHAFT := "env_servicelift_shaft_256x256.png"
const TEX_SERVICE_DOOR_CLOSED := "env_servicelift_door_closed_256x256.png"
const TEX_SERVICE_DOOR_OPEN := "env_servicelift_door_open_0%d_256x256.png"
const TEX_SERVICE_CABS: Array[String] = ["env_servicelift_cab_empty_224x160.png", "env_servicelift_cab_cart_224x160.png"]
## Express lift (def id express_lift, 6 cells = 384 px wide): same anchors scaled to 384; cab 352 px docks at x 16.
const EXPRESS_ID := "express_lift"
const TEX_EXPRESS_SHAFT := "env_expresslift_shaft_384x256.png"
const TEX_EXPRESS_CAP_TOP := "env_expresslift_cap_top_384x128.png"
const TEX_EXPRESS_CAP_PIT := "env_expresslift_cap_pit_384x96.png"
const TEX_EXPRESS_DOOR_CLOSED := "env_expresslift_door_closed_384x256.png"
const TEX_EXPRESS_DOOR_OPEN := "env_expresslift_door_open_0%d_384x256.png"
const TEX_EXPRESS_CABS: Array[String] = ["env_expresslift_cab_empty_352x160.png", "env_expresslift_cab_pax4_352x160.png",
		"env_expresslift_cab_pax8_352x160.png", "env_expresslift_cab_pax12_352x160.png"]
## Extra x of the right-anchored lamps and badge on the 384 px express module (256 px module + 128).
const EXPRESS_RIGHT_SHIFT := 128.0
const TEX_LAMP_CALL := {1: "ui_lift_lamp_call_up_16x32.png", -1: "ui_lift_lamp_call_down_16x32.png", 0: "ui_lift_lamp_call_off_16x32.png"}
const TEX_LAMP_STRIP := "ui_lift_lamp_strip_%d_48x12.png"
## Pixel anchors inside one 256 px floor module (AR-007 delivery note: cab docks at (16, 64)).
const CAB_OFFSET := Vector2(16.0, 64.0)
const DOOR_FRAMES := 4
const LAMP_UP_POS := Vector2(184.0, 148.0)
const LAMP_DOWN_POS := Vector2(184.0, 184.0)
const STRIP_POS := Vector2(104.0, 66.0)
## Closed door drawn over a cab that is passing the floor: translucent so the car reads as moving behind glass.
const PASSING_DOOR_ALPHA := 0.4
## Queue count label: small text on a dark plate, readable on the light steel shaft tile.
const QUEUE_FONT_BASE := 13.0
const QUEUE_FONT_MIN := 12
const QUEUE_FONT_MAX := 32
const QUEUE_PLATE_BG := Color(0.07, 0.09, 0.13, 0.85)
const QUEUE_PLATE_PAD := Vector2(4.0, 2.0)
const QUEUE_TEXT := Color("#FFE9A8")

var model: TowerModel
var sim: Simulation
var camera: CameraRig:
	set(value):
		camera = value
		if camera != null and not camera.moved.is_connected(queue_redraw):
			camera.moved.connect(queue_redraw)
var overlay_on: bool = false
var _textures: Dictionary = {}  ## file name -> Texture2D or null (missing)


func setup(p_model: TowerModel, p_sim: Simulation, p_camera: CameraRig) -> void:
	model = p_model
	sim = p_sim
	camera = p_camera
	# Lift steps run once per sim tick (60 per game minute), and car_floor_pos() interpolates between ticks,
	# so the view must redraw every frame while the sim runs (_process); minute_ticked alone made cars
	# jump once per game minute (realtime-pace-architecture R10 bug). Redraw on minute ticks too (paused edits).
	set_process(true)
	if not sim.minute_ticked.is_connected(_on_sim_changed):
		sim.minute_ticked.connect(_on_sim_changed)
	if not model.changed.is_connected(queue_redraw):
		model.changed.connect(queue_redraw)
	queue_redraw()


## True when the sim is running and the view must redraw every frame so cars glide between floors.
static func wants_frame_redraw(sim_speed: int) -> bool:
	return sim_speed > 0


func _process(_delta: float) -> void:
	if sim != null and wants_frame_redraw(sim.speed()):
		queue_redraw()


## Turns the wait overlay on or off (connected to Hud.lift_overlay_toggled).
func set_overlay(on: bool) -> void:
	overlay_on = on
	queue_redraw()


func _on_sim_changed(_minute: int) -> void:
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


## Cab sprite variant for a load: 0 empty, 1 pax2, 2 pax4, 3 pax6. Thirds of `capacity`, so a
## 6-person car shows 1-2 / 3-4 / 5-6 riders.
static func cab_variant(riders: int, capacity: int) -> int:
	if riders <= 0:
		return 0
	var frac := float(riders) / float(maxi(capacity, 1))
	if frac <= 1.0 / 3.0 + 0.0001:
		return 1
	if frac <= 2.0 / 3.0 + 0.0001:
		return 2
	return 3


## Express cab sprite: 0 empty, 1 pax4, 2 pax8, 3 pax12 by thirds of capacity (16: 1-5, 6-10, 11+).
static func express_cab_variant(riders: int, capacity: int) -> int:
	return cab_variant(riders, capacity)


## True when a shaft def id uses the express art set.
static func is_express_def(def_id: String) -> bool:
	return def_id == EXPRESS_ID


## Service cab sprite: 0 empty, 1 cart when carrying anyone.
static func service_cab_variant(riders: int) -> int:
	return 1 if riders > 0 else 0


## Door sprite frame for an opening fraction: 0 closed, 1..DOOR_FRAMES open_01..open_04.
static func door_frame(open_frac: float) -> int:
	if open_frac <= 0.0:
		return 0
	return clampi(ceili(open_frac * float(DOOR_FRAMES)), 1, DOOR_FRAMES)


## Door modulate alpha: translucent while a moving car passes the floor, opaque otherwise.
static func door_alpha(passing: bool) -> float:
	return PASSING_DOOR_ALPHA if passing else 1.0


## Queue label font size in world px for a camera zoom (smaller than the general UI size; grows
## when zoomed out so it stays about the same on screen).
static func queue_font_size(zoom_f: float) -> int:
	return clampi(roundi(QUEUE_FONT_BASE / maxf(zoom_f, 0.01)), QUEUE_FONT_MIN, QUEUE_FONT_MAX)


## Queue label text: the count, or "N+" when only `shown` of `q` waiting people are drawn.
static func queue_text(q: int, queue_draw_max: int) -> String:
	var shown := mini(q, queue_draw_max) if queue_draw_max > 0 else q
	return str(q) if q == shown else "%d+" % q


## Load indicator strip index 0..4 (dot N lit) for riders against capacity.
static func strip_index(riders: int, capacity: int) -> int:
	if riders <= 0:
		return 0
	return clampi(roundi(4.0 * float(riders) / float(maxi(capacity, 1))), 1, 4)


## World position of the cab sprite for a car at fractional floor `floor_pos`.
static func cab_origin(cell_x: int, floor_pos: float) -> Vector2:
	return Vector2(float(cell_x * TowerGrid.CELL_W), -floor_pos * float(TowerGrid.FLOOR_H) - float(TowerGrid.FLOOR_H)) + CAB_OFFSET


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
	for p in model.placements_cached():
		var def := model.catalog.get_def(p.def_id)
		if def == null or not def.is_shaft():
			continue
		_draw_shaft(p, vis, font, fsize, zoom_f)


## Cached texture from the glossy lift folder, or null when the file is missing.
func _tex(file: String) -> Texture2D:
	if not _textures.has(file):
		var path := SPRITE_DIR + file
		_textures[file] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[file]


## True when every core glossy texture is present (otherwise the procedural look is used).
func _glossy_ready() -> bool:
	if not (_tex(TEX_SHAFT) != null and _tex(TEX_CAP_TOP) != null and _tex(TEX_CAP_PIT) != null
			and _tex(TEX_DOOR_CLOSED) != null):
		return false
	for f in TEX_CABS:
		if _tex(f) == null:
			return false
	for i in range(1, DOOR_FRAMES + 1):
		if _tex(TEX_DOOR_OPEN % i) == null:
			return false
	return true


## True when the service-lift art set is complete (else service shafts use the passenger set).
func _service_ready() -> bool:
	for f in [TEX_SERVICE_SHAFT, TEX_SERVICE_DOOR_CLOSED, TEX_SERVICE_CABS[0], TEX_SERVICE_CABS[1]]:
		if _tex(f) == null:
			return false
	for i in range(1, DOOR_FRAMES + 1):
		if _tex(TEX_SERVICE_DOOR_OPEN % i) == null:
			return false
	return true


## True when the express art set is complete (else express shafts use the passenger set).
func _express_ready() -> bool:
	for f in [TEX_EXPRESS_SHAFT, TEX_EXPRESS_CAP_TOP, TEX_EXPRESS_CAP_PIT, TEX_EXPRESS_DOOR_CLOSED] + TEX_EXPRESS_CABS:
		if _tex(f) == null:
			return false
	for i in range(1, DOOR_FRAMES + 1):
		if _tex(TEX_EXPRESS_DOOR_OPEN % i) == null:
			return false
	return true


## The glossy art is drawn for one shaft width (read from the shaft tile texture, not hardcoded). Express
## shafts (6 wide) use the express art set when it is complete; any other shaft that does not fit uses the
## generic procedural drawing, tinted by the def colour.
func _glossy_fits(p: TowerModel.Placement) -> bool:
	if is_express_def(p.def_id):
		return _express_ready()
	return _tex(TEX_SHAFT).get_width() == p.width * TowerGrid.CELL_W


func _draw_shaft(p: TowerModel.Placement, vis: Rect2, font: Font, fsize: int, zoom_f: float) -> void:
	var sh: LiftShaft = sim.lifts.shaft(p.uid)
	if sh != null and _glossy_ready() and _glossy_fits(p):
		_draw_shaft_glossy(p, sh, vis, font, fsize, zoom_f)
		return
	var k := TowerGrid.LEGACY_SCALE
	var def := model.catalog.get_def(p.def_id)
	var wall_col := SHAFT_WALL if def == null else SHAFT_WALL.lerp(def.color, 0.35)
	for f in range(p.cell.y, p.cell.y + p.floors_tall):
		var r := segment_rect(p.cell.x, p.width, f)
		if not r.intersects(vis):
			continue
		draw_rect(r, wall_col)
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


## Glossy path: shaft tiles per floor, caps, cabs, then doors and lamps per stop (AR-007 order).
## On floors a moving car overlaps the closed door is drawn translucent over the cab.
func _draw_shaft_glossy(p: TowerModel.Placement, sh: LiftShaft, vis: Rect2, font: Font, fsize: int, zoom_f: float) -> void:
	var lc: LiftConfig = sim.config.lifts
	var w := float(p.width * TowerGrid.CELL_W)
	var x0 := float(p.cell.x * TowerGrid.CELL_W)
	var top_f := p.cell.y + p.floors_tall - 1
	var svc: bool = sh.staff_only and _service_ready()
	var use_express: bool = is_express_def(p.def_id) and _express_ready()
	var t_shaft := TEX_SERVICE_SHAFT if svc else TEX_SHAFT
	var t_closed := TEX_SERVICE_DOOR_CLOSED if svc else TEX_DOOR_CLOSED
	var t_open := TEX_SERVICE_DOOR_OPEN if svc else TEX_DOOR_OPEN
	var t_top := TEX_CAP_TOP
	var t_pit := TEX_CAP_PIT
	var cabs := TEX_CABS
	var shift := 0.0
	if use_express:
		t_shaft = TEX_EXPRESS_SHAFT
		t_closed = TEX_EXPRESS_DOOR_CLOSED
		t_open = TEX_EXPRESS_DOOR_OPEN
		t_top = TEX_EXPRESS_CAP_TOP
		t_pit = TEX_EXPRESS_CAP_PIT
		cabs = TEX_EXPRESS_CABS
		shift = EXPRESS_RIGHT_SHIFT
	var cap: int = sh.car_capacity if sh.car_capacity > 0 else lc.car_capacity
	for f in range(p.cell.y, top_f + 1):
		var pos := Vector2(x0, -float(f + 1) * float(TowerGrid.FLOOR_H))
		if Rect2(pos, Vector2(w, TowerGrid.FLOOR_H)).intersects(vis):
			draw_texture_rect(_tex(t_shaft), Rect2(pos, Vector2(w, TowerGrid.FLOOR_H)), false)
	var top_pos := Vector2(x0, -float(top_f + 1) * float(TowerGrid.FLOOR_H) - 128.0)
	draw_texture_rect(_tex(t_top), Rect2(top_pos, Vector2(w, 128.0)), false)
	var pit_pos := Vector2(x0, -float(p.cell.y) * float(TowerGrid.FLOOR_H))
	draw_texture_rect(_tex(t_pit), Rect2(pit_pos, Vector2(w, 96.0)), false)
	var docked: Dictionary = {}  ## floor -> car with doors in a door phase there
	var passing: Dictionary = {}  ## floor -> true while a moving car overlaps it
	for car: LiftCar in sh.cars:
		var fp := sim.lifts.car_floor_pos(car, sim.clock.sub_fraction())
		var origin := cab_origin(p.cell.x, fp)
		var cab_tex := _tex(cabs[cab_variant(car.riders.size(), cap)])
		draw_texture(cab_tex, origin.round())
		if car.state == LiftCar.State.MOVING:
			for f in [floori(fp), ceili(fp)]:
				passing[f] = true
		else:
			docked[car.floor] = car
		_draw_car_marks(car, origin, font, fsize, shift)
	for f in range(p.cell.y, top_f + 1):
		var pos := Vector2(x0, -float(f + 1) * float(TowerGrid.FLOOR_H))
		var r := Rect2(pos, Vector2(w, TowerGrid.FLOOR_H))
		if not r.intersects(vis):
			continue
		var q_up := sh.queue_length(f, 1)
		var q_down := sh.queue_length(f, -1)
		if sh.is_stop(f):
			var car: LiftCar = docked.get(f, null) as LiftCar
			var open := 0.0
			if car != null:
				open = door_open_frac(car.state, car.timer, lc.door_steps)
			if not passing.has(f) or car != null:
				var frame := door_frame(open)
				draw_texture(_tex(t_closed if frame == 0 else t_open % frame), pos.round())
			var load_idx := strip_index(car.riders.size(), cap) if car != null else 0
			draw_texture(_tex(TEX_LAMP_STRIP % load_idx), (pos + STRIP_POS + Vector2(shift * 0.5, 0.0)).round())
			draw_texture(_tex(TEX_LAMP_CALL[1 if q_up > 0 else 0]), (pos + LAMP_UP_POS + Vector2(shift, 0.0)).round())
			draw_texture(_tex(TEX_LAMP_CALL[-1 if q_down > 0 else 0]), (pos + LAMP_DOWN_POS + Vector2(shift, 0.0)).round())
		var q := q_up + q_down
		if q > 0:
			_draw_queue_label(font, Vector2(r.position.x + 22.0, r.position.y + 96.0),
					queue_text(q, lc.queue_draw_max), queue_font_size(zoom_f))


## Queue count on a dark plate with light text; `top_left` is the plate's top-left corner.
func _draw_queue_label(font: Font, top_left: Vector2, txt: String, size: int) -> void:
	var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var plate := Rect2(top_left, ts + QUEUE_PLATE_PAD * 2.0)
	draw_rect(plate, QUEUE_PLATE_BG)
	draw_rect(plate, OUTLINE, false, 1.0)
	draw_string(font, top_left + QUEUE_PLATE_PAD + Vector2(0.0, font.get_ascent(size)), txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, size, QUEUE_TEXT)


## Rider count badge and direction arrow on a glossy cab (kept from the placeholder view).
func _draw_car_marks(car: LiftCar, origin: Vector2, font: Font, fsize: int, right_shift: float = 0.0) -> void:
	var n := car.riders.size()
	if n > 0:
		var c := origin + Vector2(196.0 + right_shift, 22.0)
		draw_circle(c, 16.0, BADGE_BG)
		draw_string(font, c + Vector2(-14.0, fsize * 0.35), str(n), HORIZONTAL_ALIGNMENT_CENTER, 28.0, fsize, Color.WHITE)
	if car.dir != 0:
		var m := origin + Vector2(20.0, 20.0)
		var d := -float(car.dir)
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, 10.0 * d), m + Vector2(-10.0, -6.0 * d), m + Vector2(10.0, -6.0 * d)]), Color.WHITE)


func _draw_car(p: TowerModel.Placement, car: LiftCar, font: Font, fsize: int) -> void:
	var lc: LiftConfig = sim.config.lifts
	var k := TowerGrid.LEGACY_SCALE
	var r := car_rect(p.cell.x, p.width, sim.lifts.car_floor_pos(car, sim.clock.sub_fraction()))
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
	# Rider figures standing in the car (up to car_capacity), drawn over the interior.
	var shown := mini(n, lc.car_capacity)
	if shown > 0 and open > 0.0:
		var slot_w := r.size.x / float(maxi(lc.car_capacity, 1))
		for i in range(shown):
			var fx := r.position.x + slot_w * (float(i) + 0.5)
			draw_circle(Vector2(fx, r.end.y - 14.0 * k), maxf(slot_w * 0.3, 2.0 * k), Color("#3A3A4A"))
	var frac := clampf(float(n) / float(maxi(lc.car_capacity, 1)), 0.0, 1.0)
	draw_rect(Rect2(r.position.x, r.end.y - 5.0 * k, r.size.x, 5.0 * k), OUTLINE)
	draw_rect(Rect2(r.position.x, r.end.y - 5.0 * k, r.size.x * frac, 5.0 * k), CAR_FILL if n < lc.car_capacity else ThemeTokens.ALERT_RED)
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
