class_name DetailLayer
extends Node2D
## Animated room details drawn on top of the baked room art: wall clocks showing game time and
## monitors that cycle content, plus (wave 2, non-apartment rooms) steam wisps over coffee machines, blinking
## status LEDs and neon signs that flicker once it is dark. Sibling after TowerView, before GlowLayer (glow still lights it).
##
## Implements design/quick-specs/room-detail-animation.md sections 4 and 5 (parts 2 and 3).
## The baked art contains a static clock and blue monitors, so every detail is an opaque patch.
## No work in _process beyond comparing the game minute and a quantised real-time tick; a redraw is queued only
## when the displayed minute changes (clocks, monitor gating), when the tick changes (1/s while only monitors are
## in view, LIVE_HZ = 4/s while steam, LEDs or a lit neon sign are in view), on camera move and on model change. Redraws are coalesced to
## MIN_REDRAW_MS. At most MAX_COMMANDS draw commands per redraw, nearest to the camera centre first.

const MAX_COMMANDS := 400
const MIN_REDRAW_MS := 250
const CLOCK_COST := 5
const MONITOR_COST := 8
const STEAM_COST := 4  ## per source (3 wisps)
const LED_COST := 3  ## dot plus halo
const NEON_COST := 6  ## plate, glow, frame, text
const LIVE_HZ := 4  ## real-time ticks per second while a live detail (steam, LED, lit neon) is in view
const STEAM_WISPS := 3

var _model: TowerModel
var _details: RoomDetails
var _camera: CameraRig
var _time_source: Callable  ## Callable() -> float game minutes
var _real_source: Callable  ## Callable() -> float real seconds
var _darkness: Callable  ## Callable() -> float 0..1 night darkness (invalid = always day, neon never lit)
var _present: Callable  ## Callable(placement) -> int people present in the room
var _entries: Array[TowerModel.Placement] = []  ## placements with details (rebuilt on model change)
var _dirty_entries: bool = true
var _shown_minute: int = -1
var _shown_tick: int = -1
var _hz: int = 0  ## tick rate the last draw needs: 0 none, 1 monitors, LIVE_HZ live details
var _last_redraw_ms: int = -1000000
var _pending: bool = false
var commands_last: int = 0  ## draw commands issued by the last _draw (perf evidence, tests)
var debug_boxes: bool = false  ## --evidence-details-debug: outline every anchor


## `time_source`: Callable() -> game minutes. `present`: Callable(placement) -> int people inside now.
## `real_source` optional: Callable() -> real seconds (default engine ticks), injected for determinism.
## `darkness` optional: Callable() -> night darkness 0..1 (the DayNight sample), gates the neon signs.
func setup(model: TowerModel, details: RoomDetails, camera: CameraRig, time_source: Callable,
		present: Callable, real_source: Callable = Callable(), darkness: Callable = Callable()) -> void:
	_model = model
	_details = details
	_camera = camera
	_time_source = time_source
	_present = present
	_darkness = darkness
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
	if _hz > 0 and int(floor(float(_real_source.call()) * _hz)) != _shown_tick:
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
	var visible: Array[TowerModel.Placement] = []
	for p: TowerModel.Placement in _entries:
		if _room_rect(p).intersects(vis):
			visible.append(p)
	var centre: Vector2 = vis.get_center()
	if visible.size() > 1:
		visible.sort_custom(func(a: TowerModel.Placement, b: TowerModel.Placement) -> bool:
			return _room_rect(a).get_center().distance_squared_to(centre) < _room_rect(b).get_center().distance_squared_to(centre))
	var budget: int = MAX_COMMANDS
	var dark: float = float(_darkness.call()) if _darkness.is_valid() else 0.0
	var neon_on: float = float(_details.kind_value("neon", "on_darkness", 0.35))
	var live: bool = false
	var monitors_seen: bool = false
	var angles: Vector2 = RoomDetails.hand_angles(t)
	for p: TowerModel.Placement in visible:
		var origin: Vector2 = _room_rect(p).position
		var clock_list: Array = _details.clocks(p.def_id, p.variant)
		var ms: Array = _details.monitors(p.def_id, p.variant)
		var steam_list: Array = _details.steams(p.def_id, p.variant)
		var led_list: Array = _details.leds(p.def_id, p.variant)
		var neon_list: Array = _details.neons(p.def_id, p.variant)
		# All or nothing per room: a half-patched room mixes baked blue and patched screens.
		var cost: int = clock_list.size() * CLOCK_COST + ms.size() * MONITOR_COST \
				+ steam_list.size() * STEAM_COST + led_list.size() * LED_COST + neon_list.size() * NEON_COST
		if cost > budget:
			continue
		budget -= cost
		for c: Dictionary in clock_list:
			_draw_clock(origin, c, angles)
		_draw_live(p, origin, steam_list, led_list, neon_list, real_s, dark, neon_on)
		live = live or not steam_list.is_empty() or not led_list.is_empty() \
				or (not neon_list.is_empty() and dark >= neon_on)
		if ms.is_empty():
			continue
		var present: int = int(_present.call(p)) if _present.is_valid() else 0
		var seats: int = _details.seat_count(p.def_id, p.variant)
		var mod: int = int(floor(t)) % 1440
		for i in ms.size():
			monitors_seen = true
			_draw_monitor(p, origin, ms[i], i, seats, present, real_s, mod)
	commands_last = MAX_COMMANDS - budget
	_hz = LIVE_HZ if live else (1 if monitors_seen else 0)
	_shown_tick = int(floor(real_s * _hz))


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


## Steam wisps, LEDs and neon signs of one room (translucent or tiny, no opaque patches except the LED dot).
func _draw_live(p: TowerModel.Placement, origin: Vector2, steam_list: Array, led_list: Array, neon_list: Array,
		real_s: float, dark: float, neon_on: float) -> void:
	var period: float = float(_details.kind_value("steam", "period_seconds", 3.0))
	var rise: float = float(_details.kind_value("steam", "rise_px", 22.0))
	for i in steam_list.size():
		var src: Vector2 = origin + Vector2(float(steam_list[i]["x"]), float(steam_list[i]["y"]))
		for k in STEAM_WISPS:
			var w: Vector3 = RoomDetails.steam_wisp(real_s, p.uid, i, k, STEAM_WISPS, period, rise)
			var base: Vector2 = src + Vector2(float(k - 1) * 3.0 + w.x, -w.y)
			var col: Color = _col("steam", "color", "#ffffff")
			col.a *= w.z
			draw_polyline(PackedVector2Array([base, base + Vector2(2.0, -4.0), base + Vector2(-1.0, -8.0), base + Vector2(1.5, -12.0)]), col, 2.5, true)
		if debug_boxes:
			draw_circle(src, 2.0, Color.MAGENTA)
	var led_rate: float = float(_details.kind_value("led", "rate", 1.5))
	for i in led_list.size():
		var l: Dictionary = led_list[i]
		var c := Vector2(float(l["x"]), float(l["y"])) + origin
		var on: bool = RoomDetails.led_on(real_s, p.uid, i, float(l.get("rate", led_rate)))
		var lc := Color(str(l.get("c", _details.kind_value("led", "on", "#46e06a"))))
		draw_circle(c, 2.0, lc if on else _col("led", "off", "#1d3a26"))
		if on:
			draw_circle(c, 3.5, Color(lc, 0.28))
		if debug_boxes:
			draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), Color.CYAN, false, 1.0)
	var window: float = float(_details.kind_value("neon", "window_seconds", 3.0))
	var burst: float = float(_details.kind_value("neon", "burst_seconds", 0.75))
	for i in neon_list.size():
		var n: Dictionary = neon_list[i]
		var rect := Rect2(origin + Vector2(float(n["x"]), float(n["y"])), Vector2(float(n["w"]), float(n["h"])))
		if debug_boxes:
			draw_rect(rect, Color.YELLOW, false, 1.0)
		var level: float = RoomDetails.neon_level(real_s, p.uid, i, dark, neon_on, window, burst)
		if level <= 0.0:
			continue
		var nc := Color(str(n.get("c", _details.kind_value("neon", "color", "#ff4f8b"))))
		draw_rect(rect.grow(3.0), Color(nc, 0.16 * level))
		draw_rect(rect, Color(0.05, 0.03, 0.07, 0.8))
		draw_rect(rect.grow(-1.0), Color(nc, level), false, 1.5)
		var font: Font = ThemeDB.fallback_font
		var fs: int = maxi(6, int(rect.size.y * 0.55))
		draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + fs * 0.36), str(n.get("text", "OPEN")),
				HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, Color(nc.lerp(Color.WHITE, 0.45), level))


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
