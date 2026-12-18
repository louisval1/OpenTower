class_name DetailLayer
extends Node2D
## Animated room details drawn on top of the baked room art: wall clocks showing game time and
## monitors that cycle content. Sibling after TowerView, before GlowLayer (glow still lights it).
##
## Implements design/quick-specs/room-detail-animation.md sections 4 and 5 (parts 2 and 3).
## The baked art contains a static clock and blue monitors, so every detail is an opaque patch.
## No work in _process beyond comparing the game minute and the real second; a redraw is queued only
## when the displayed minute changes (clocks, monitor gating), when the real second changes while
## monitors are in view (<= 1/s), on camera move and on model change. Redraws are coalesced to
## MIN_REDRAW_MS. At most MAX_COMMANDS draw commands per redraw, nearest to the camera centre first.

const MAX_COMMANDS := 400
const MIN_REDRAW_MS := 250
const CLOCK_COST := 5
const MONITOR_COST := 8

var _model: TowerModel
var _details: RoomDetails
var _camera: CameraRig
var _time_source: Callable  ## Callable() -> float game minutes
var _real_source: Callable  ## Callable() -> float real seconds
var _present: Callable  ## Callable(placement) -> int people present in the room
var _entries: Array[TowerModel.Placement] = []  ## placements with details (rebuilt on model change)
var _dirty_entries: bool = true
var _shown_minute: int = -1
var _shown_second: int = -1
var _last_redraw_ms: int = -1000000
var _pending: bool = false
var _visible_monitors: bool = false  ## the last draw had a monitor in view
var commands_last: int = 0  ## draw commands issued by the last _draw (perf evidence, tests)
var debug_boxes: bool = false  ## --evidence-details-debug: outline every anchor


## `time_source`: Callable() -> game minutes. `present`: Callable(placement) -> int people inside now.
## `real_source` optional: Callable() -> real seconds (default engine ticks), injected for determinism.
func setup(model: TowerModel, details: RoomDetails, camera: CameraRig, time_source: Callable,
		present: Callable, real_source: Callable = Callable()) -> void:
	_model = model
	_details = details
	_camera = camera
	_time_source = time_source
	_present = present
	_real_source = real_source if real_source.is_valid() else func() -> float: return Time.get_ticks_msec() / 1000.0
	if camera != null:
		camera.moved.connect(_request_redraw)
	model.changed.connect(_on_model_changed)
	_on_model_changed()


func _on_model_changed() -> void:
	_dirty_entries = true
	_request_redraw()


func _request_redraw() -> void:
	_pending = true


func _process(_delta: float) -> void:
	if _model == null:
		return
	var minute: int = int(floor(float(_time_source.call())))
	if minute != _shown_minute:
		_pending = true
	if _visible_monitors:
		var sec: int = int(floor(float(_real_source.call())))
		if sec != _shown_second:
			_pending = true
	if _pending and Time.get_ticks_msec() - _last_redraw_ms >= MIN_REDRAW_MS:
		_pending = false
		_last_redraw_ms = Time.get_ticks_msec()
		queue_redraw()


func _refresh_entries() -> void:
	if not _dirty_entries:
		return
	_dirty_entries = false
	_entries.clear()
	for p: TowerModel.Placement in _model.placements():
		if _details.has_details(p.def_id, p.variant):
			_entries.append(p)


func _draw() -> void:
	if _model == null:
		return
	_refresh_entries()
	var vis: Rect2 = _camera.get_visible_world_rect() if _camera != null \
			else get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var t: float = float(_time_source.call())
	var real_s: float = float(_real_source.call())
	_shown_minute = int(floor(t))
	_shown_second = int(floor(real_s))
	var visible: Array[TowerModel.Placement] = []
	for p: TowerModel.Placement in _entries:
		if _room_rect(p).intersects(vis):
			visible.append(p)
	var centre: Vector2 = vis.get_center()
	if visible.size() > 1:
		visible.sort_custom(func(a: TowerModel.Placement, b: TowerModel.Placement) -> bool:
			return _room_rect(a).get_center().distance_squared_to(centre) < _room_rect(b).get_center().distance_squared_to(centre))
	var budget: int = MAX_COMMANDS
	_visible_monitors = false
	var angles: Vector2 = RoomDetails.hand_angles(t)
	for p: TowerModel.Placement in visible:
		var origin: Vector2 = _room_rect(p).position
		var clock_list: Array = _details.clocks(p.def_id, p.variant)
		var ms: Array = _details.monitors(p.def_id, p.variant)
		# All or nothing per room: a half-patched room mixes baked blue and patched screens.
		var cost: int = clock_list.size() * CLOCK_COST + ms.size() * MONITOR_COST
		if cost > budget:
			continue
		budget -= cost
		for c: Dictionary in clock_list:
			_draw_clock(origin, c, angles)
		if ms.is_empty():
			continue
		var present: int = int(_present.call(p)) if _present.is_valid() else 0
		var seats: int = _details.seat_count(p.def_id, p.variant)
		var mod: int = int(floor(t)) % 1440
		for i in ms.size():
			_visible_monitors = true
			_draw_monitor(p, origin, ms[i], i, seats, present, real_s, mod)
	commands_last = MAX_COMMANDS - budget


static func _room_rect(p: TowerModel.Placement) -> Rect2:
	return GlowLayer.room_rect(p)


func _col(kind: String, key: String, fallback: String) -> Color:
	return Color(str(_details.kind_value(kind, key, fallback)))


func _draw_clock(origin: Vector2, c: Dictionary, angles: Vector2) -> void:
	var centre: Vector2 = origin + Vector2(float(c["x"]), float(c["y"]))
	var r: float = float(c["r"]) + float(_details.kind_value("clock", "patch_pad", 1))
	draw_circle(centre, r, _col("clock", "rim", "#8a6a3a"))
	draw_circle(centre, r - 2.0, _col("clock", "face", "#f3ead6"))
	var hand: Color = _col("clock", "hand", "#2a2a2a")
	draw_line(centre, centre + RoomDetails.hand_dir(angles.x) * (r * 0.5), hand, 2.5, true)
	draw_line(centre, centre + RoomDetails.hand_dir(angles.y) * (r * 0.78), hand, 1.5, true)
	if debug_boxes:
		draw_rect(Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), Color.MAGENTA, false, 1.0)


func _draw_monitor(p: TowerModel.Placement, origin: Vector2, m: Dictionary, index: int, seats: int,
		present: int, real_s: float, minute_of_day: int) -> void:
	var pad: float = float(_details.kind_value("monitor", "patch_pad", 1))
	var rect := Rect2(origin + Vector2(float(m["x"]), float(m["y"])), Vector2(float(m["w"]), float(m["h"]))).grow(pad)
	var seat: int = int(m.get("seat", 0))
	var cycle: float = float(_details.kind_value("monitor", "cycle_seconds", 5.0))
	var mode: int = RoomDetails.screen_mode(RoomDetails.seat_phase(p.uid, seat, index),
			real_s + float(RoomDetails.stagger_seconds(p.uid, seat, index, cycle)), cycle,
			RoomDetails.seat_occupied(p.uid, seat, seats, present), minute_of_day,
			int(_details.kind_value("monitor", "work_start", 480)), int(_details.kind_value("monitor", "work_end", 1080)))
	draw_rect(rect, _col("monitor", "off", "#0e141b"))
	var inner := rect.grow(-1.0)
	match mode:
		RoomDetails.Screen.SPREADSHEET:
			draw_rect(inner, Color("#f4f6f2"))
			var rows: int = maxi(2, int(inner.size.y / 5.0))
			for k in range(1, rows):
				var y: float = inner.position.y + k * inner.size.y / rows
				draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), Color("#9fb8a4"), 1.0)
			draw_line(Vector2(inner.position.x + inner.size.x * 0.25, inner.position.y), Vector2(inner.position.x + inner.size.x * 0.25, inner.end.y), Color("#9fb8a4"), 1.0)
			draw_rect(Rect2(inner.position, Vector2(inner.size.x, maxf(2.0, inner.size.y / rows))), Color("#3f8f5a"))
		RoomDetails.Screen.BROWSER:
			draw_rect(inner, Color("#e9eef5"))
			draw_rect(Rect2(inner.position, Vector2(inner.size.x, 3.0)), Color("#3b6fb5"))
			draw_rect(Rect2(inner.position + Vector2(2, 5), Vector2(inner.size.x * 0.45, inner.size.y * 0.4)), Color("#c9a24a"))
			draw_rect(Rect2(inner.position + Vector2(inner.size.x * 0.55, 5), Vector2(inner.size.x * 0.4, 2)), Color("#7d8794"))
			draw_rect(Rect2(inner.position + Vector2(inner.size.x * 0.55, 9), Vector2(inner.size.x * 0.3, 2)), Color("#7d8794"))
		RoomDetails.Screen.CHAT:
			draw_rect(inner, Color("#243447"))
			draw_rect(Rect2(inner.position + Vector2(2, 2), Vector2(inner.size.x * 0.6, 4)), Color("#4fa3e0"))
			draw_rect(Rect2(inner.position + Vector2(inner.size.x * 0.35, 8), Vector2(inner.size.x * 0.6 - 2, 4)), Color("#8bd17c"))
			draw_rect(Rect2(inner.position + Vector2(2, 14), Vector2(inner.size.x * 0.5, 4)), Color("#4fa3e0"))
		RoomDetails.Screen.SCREENSAVER:
			draw_rect(inner, Color("#0b1030"))
			var ph: float = fposmod(real_s * 0.5 + float(p.uid * 7 + index * 3), 1.0)
			var bx: float = inner.position.x + 2.0 + ph * maxf(1.0, inner.size.x - 8.0)
			draw_rect(Rect2(Vector2(bx, inner.position.y + inner.size.y * (0.2 + 0.5 * absf(2.0 * ph - 1.0))), Vector2(5, 3)), Color("#7fd6ff"))
	if debug_boxes:
		draw_rect(rect, Color.CYAN, false, 1.0)
