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
const CANDLE_COST := 3  ## halo, flame tip
const LIVE_HZ := 4  ## real-time ticks per second while a live detail (steam, LED, lit neon) is in view
const TV_COST := 8  ## patch, up to 4 content bands, night glow (2), standby dot
const STEAM_WISPS := 3
const TANK_COST := 14  ## water tint, light shaft, up to 5 fish (1 polygon each, no extra eye command), up to 4 bubbles, plus 2 spare
const TANK_BUBBLES := 4

var _model: TowerModel
var _details: RoomDetails
var _camera: CameraRig
var _time_source: Callable  ## Callable() -> float game minutes
var _real_source: Callable  ## Callable() -> float real seconds
var _darkness: Callable  ## Callable() -> float 0..1 night darkness (invalid = always day, neon never lit)
var _residents: Callable  ## optional Callable(placement) -> PackedInt32Array resident/guest uids (TV standby follows their sleep)
var _present: Callable  ## Callable(placement) -> int people present in the room
var _entries: Array[Dictionary] = []  ## per-room cache (placement, rect, lists, cost, parsed colours), rebuilt on model change
var _st: Dictionary = {}  ## parsed style constants (colours, periods), rebuilt with the entries
var _dirty_entries: bool = true
var _shown_minute: int = -1
var _shown_tick: int = -1
var _hz: int = 0  ## tick rate the last draw needs: 0 none, 1 monitors, LIVE_HZ live details
var _last_redraw_ms: int = -1000000
var _pending: bool = false
var commands_last: int = 0  ## draw commands issued by the last _draw (perf evidence, tests)
var details_enabled: bool = true  ## "Room details" setting; off = hidden, no redraw scheduling, no work in _process
var debug_boxes: bool = false  ## --evidence-details-debug: outline every anchor


## `time_source`: Callable() -> game minutes. `present`: Callable(placement) -> int people inside now.
## `real_source` optional: Callable() -> real seconds (default engine ticks), injected for determinism.
## `darkness` optional: Callable() -> night darkness 0..1 (the DayNight sample), gates the neon signs.
func setup(model: TowerModel, details: RoomDetails, camera: CameraRig, time_source: Callable,
		present: Callable, real_source: Callable = Callable(), darkness: Callable = Callable(),
		residents: Callable = Callable()) -> void:
	_residents = residents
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


## Turns every animated detail on or off live (the "room_details" setting). Off hides the layer and clears its
## draw commands; on queues one redraw. Same rule on desktop and touch devices.
func set_details_enabled(on: bool) -> void:
	if on == details_enabled:
		return
	details_enabled = on
	visible = on
	_pending = on
	_shown_minute = -1
	_shown_tick = -1
	_hz = 0
	if not on:
		commands_last = 0
	queue_redraw()


func _on_model_changed() -> void:
	_dirty_entries = true
	_request_redraw()


func _request_redraw() -> void:
	_pending = details_enabled


func _process(_delta: float) -> void:
	if _model == null or not details_enabled:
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
	_build_style()
	for p: TowerModel.Placement in _model.placements():
		if not _details.has_details(p.def_id, p.variant):
			continue
		var rect: Rect2 = _room_rect(p)
		var clock_list: Array = _details.clocks(p.def_id, p.variant)
		var ms: Array = _details.monitors(p.def_id, p.variant)
		var steam_list: Array = _details.steams(p.def_id, p.variant)
		var led_list: Array = _details.leds(p.def_id, p.variant)
		var neon_list: Array = _details.neons(p.def_id, p.variant)
		var candle_list: Array = _details.candles(p.def_id, p.variant)
		var tv_list: Array = _details.tvs(p.def_id, p.variant)
		var tank_list: Array = _details.tanks(p.def_id, p.variant)
		var led_cols: Array[Color] = []
		for l: Dictionary in led_list:
			led_cols.append(Color(str(l.get("c", _details.kind_value("led", "on", "#46e06a")))))
		var neon_cols: Array[Color] = []
		for n: Dictionary in neon_list:
			neon_cols.append(Color(str(n.get("c", _details.kind_value("neon", "color", "#ff4f8b")))))
		_entries.append({
			"p": p, "rect": rect, "centre": rect.get_center(),
			"clocks": clock_list, "ms": ms, "steams": steam_list, "leds": led_list, "neons": neon_list, "candles": candle_list, "tvs": tv_list, "tanks": tank_list,
			"led_cols": led_cols, "neon_cols": neon_cols,
			"seats": _details.seat_count(p.def_id, p.variant),
			"cost": clock_list.size() * CLOCK_COST + ms.size() * MONITOR_COST + steam_list.size() * STEAM_COST \
					+ led_list.size() * LED_COST + neon_list.size() * NEON_COST + candle_list.size() * CANDLE_COST + tv_list.size() * TV_COST + tank_list.size() * TANK_COST,
		})


## Parses every style value the draw path reads, once per model change instead of once per draw command.
func _build_style() -> void:
	_st = {
		"clock_pad": float(_details.kind_value("clock", "patch_pad", 1)),
		"clock_rim": _col("clock", "rim", "#8a6a3a"), "clock_face": _col("clock", "face", "#f3ead6"),
		"clock_hand": _col("clock", "hand", "#2a2a2a"),
		"steam_period": float(_details.kind_value("steam", "period_seconds", 3.0)),
		"steam_rise": float(_details.kind_value("steam", "rise_px", 22.0)),
		"steam_col": _col("steam", "color", "#ffffff"),
		"led_rate": float(_details.kind_value("led", "rate", 1.5)), "led_off": _col("led", "off", "#1d3a26"),
		"neon_window": float(_details.kind_value("neon", "window_seconds", 3.0)),
		"neon_burst": float(_details.kind_value("neon", "burst_seconds", 0.75)),
		"candle_rate": float(_details.kind_value("candle", "rate", 6.0)),
		"candle_halo": float(_details.kind_value("candle", "halo_px", 8.0)),
		"candle_col": _col("candle", "color", "#ffb347"), "candle_core": _col("candle", "core", "#fff1c2"),
		"neon_on": float(_details.kind_value("neon", "on_darkness", 0.35)),
		"tank_fish_min": int(_details.kind_value("tank", "fish_min", 3)),
		"tank_fish_max": int(_details.kind_value("tank", "fish_max", 5)),
		"tank_speed": float(_details.kind_value("tank", "fish_speed_px", 7.0)),
		"tank_bubble_period": float(_details.kind_value("tank", "bubble_seconds", 3.5)),
		"tank_fish_col": _col("tank", "fish", "#04323f"), "tank_bubble_col": _col("tank", "bubble", "#bfeeff"),
		"tank_floor": float(_details.kind_value("tank", "floor_px", 7.0)),
		"tank_tint": float(_details.kind_value("tank", "tint_alpha", 0.18)),
		"tv_cycle": float(_details.kind_value("tv", "cycle_seconds", 6.0)),
		"tv_rate": float(_details.kind_value("tv", "flicker_rate", 4.0)),
		"tv_evening": int(_details.kind_value("tv", "evening_start", 1080)),
		"tv_morning_start": int(_details.kind_value("tv", "morning_start", 420)),
		"tv_morning_end": int(_details.kind_value("tv", "morning_end", 540)),
		"tv_share": float(_details.kind_value("tv", "morning_share", 0.35)),
		"tv_glow_dark": float(_details.kind_value("tv", "glow_darkness", 0.3)),
		"tv_standby": _col("tv", "standby", "#c23a2e"), "tv_off": _col("tv", "off", "#0d1114"),
		"sleep_bed": _details_sleep("bed_minute", PeopleView.SLEEP_BED_MIN),
		"sleep_wake": _details_sleep("wake_minute", PeopleView.SLEEP_WAKE_MIN),
		"sleep_offset": _details_sleep("offset_minutes", PeopleView.SLEEP_OFFSET_MIN),
		"mon_pad": float(_details.kind_value("monitor", "patch_pad", 1)),
		"mon_cycle": float(_details.kind_value("monitor", "cycle_seconds", 5.0)),
		"mon_off": _col("monitor", "off", "#0e141b"),
		"mon_start": int(_details.kind_value("monitor", "work_start", 480)),
		"mon_end": int(_details.kind_value("monitor", "work_end", 1080)),
	}


func _details_sleep(key: String, fallback: float) -> float:
	return PeopleView.sleep_setting(_model.variants, key, fallback) if _model.variants != null else fallback


func _draw() -> void:
	if _model == null or not details_enabled:
		commands_last = 0
		return
	_refresh_entries()
	var vis: Rect2 = _camera.get_visible_world_rect() if _camera != null \
			else get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var t: float = float(_time_source.call())
	var real_s: float = float(_real_source.call())
	_shown_minute = int(floor(t))
	var centre: Vector2 = vis.get_center()
	var keyed: Array = []  ## [distance_sq, entry], sorted nearest first (keys computed once, not per compare)
	for e: Dictionary in _entries:
		if (e["rect"] as Rect2).intersects(vis):
			keyed.append([(e["centre"] as Vector2).distance_squared_to(centre), e])
	if keyed.size() > 1:
		keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var budget: int = MAX_COMMANDS
	var dark: float = float(_darkness.call()) if _darkness.is_valid() else 0.0
	var neon_on: float = _st["neon_on"]
	var live: bool = false
	var monitors_seen: bool = false
	var angles: Vector2 = RoomDetails.hand_angles(t)
	var mod: int = int(floor(t)) % 1440
	for k: Array in keyed:
		var e: Dictionary = k[1]
		var cost: int = e["cost"]
		# All or nothing per room: a half-patched room mixes baked blue and patched screens.
		if cost > budget:
			continue
		budget -= cost
		var p: TowerModel.Placement = e["p"]
		var origin: Vector2 = (e["rect"] as Rect2).position
		for c: Dictionary in e["clocks"]:
			_draw_clock(origin, c, angles)
		var steam_list: Array = e["steams"]
		var led_list: Array = e["leds"]
		var neon_list: Array = e["neons"]
		var candle_list: Array = e["candles"]
		if not (steam_list.is_empty() and led_list.is_empty() and neon_list.is_empty() and candle_list.is_empty()):
			_draw_live(p, origin, e, real_s, dark, neon_on)
		var tank_list: Array = e["tanks"]
		if not tank_list.is_empty():
			_draw_tanks(p, origin, e, real_s, dark)
		var tv_list: Array = e["tvs"]
		if not tv_list.is_empty():
			live = _draw_tvs(p, origin, tv_list, t, real_s, dark) or live
		live = live or not steam_list.is_empty() or not led_list.is_empty() or not candle_list.is_empty() or not tank_list.is_empty() \
				or (not neon_list.is_empty() and dark >= neon_on)
		var ms: Array = e["ms"]
		if ms.is_empty():
			continue
		var present: int = int(_present.call(p)) if _present.is_valid() else 0
		var seats: int = e["seats"]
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
	var r: float = float(c["r"]) + float(_st["clock_pad"])
	draw_circle(centre, r, _st["clock_rim"])
	draw_circle(centre, r - 2.0, _st["clock_face"])
	var hand: Color = _st["clock_hand"]
	draw_line(centre, centre + RoomDetails.hand_dir(angles.x) * (r * 0.5), hand, 2.5, true)
	draw_line(centre, centre + RoomDetails.hand_dir(angles.y) * (r * 0.78), hand, 1.5, true)
	if debug_boxes:
		draw_rect(Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), Color.MAGENTA, false, 1.0)


## Steam wisps, LEDs and neon signs of one room (translucent or tiny, no opaque patches except the LED dot).
func _draw_live(p: TowerModel.Placement, origin: Vector2, e: Dictionary, real_s: float, dark: float, neon_on: float) -> void:
	var steam_list: Array = e["steams"]
	var led_list: Array = e["leds"]
	var neon_list: Array = e["neons"]
	var period: float = _st["steam_period"]
	var rise: float = _st["steam_rise"]
	var steam_col: Color = _st["steam_col"]
	for i in steam_list.size():
		var src: Vector2 = origin + Vector2(float(steam_list[i]["x"]), float(steam_list[i]["y"]))
		for k in STEAM_WISPS:
			var w: Vector3 = RoomDetails.steam_wisp(real_s, p.uid, i, k, STEAM_WISPS, period, rise)
			var base: Vector2 = src + Vector2(float(k - 1) * 3.0 + w.x, -w.y)
			var col: Color = steam_col
			col.a *= w.z
			draw_polyline(PackedVector2Array([base, base + Vector2(2.0, -4.0), base + Vector2(-1.0, -8.0), base + Vector2(1.5, -12.0)]), col, 2.5, true)
		if debug_boxes:
			draw_circle(src, 2.0, Color.MAGENTA)
	var led_rate: float = _st["led_rate"]
	var led_off: Color = _st["led_off"]
	var led_cols: Array = e["led_cols"]
	for i in led_list.size():
		var l: Dictionary = led_list[i]
		var c := Vector2(float(l["x"]), float(l["y"])) + origin
		var on: bool = RoomDetails.led_on(real_s, p.uid, i, float(l.get("rate", led_rate)))
		var lc: Color = led_cols[i]
		draw_circle(c, 2.0, lc if on else led_off)
		if on:
			draw_circle(c, 3.5, Color(lc, 0.28))
		if debug_boxes:
			draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), Color.CYAN, false, 1.0)
	_draw_candles(p, origin, e["candles"], real_s, dark)
	if neon_list.is_empty():
		return
	var window: float = _st["neon_window"]
	var burst: float = _st["neon_burst"]
	var neon_cols: Array = e["neon_cols"]
	var font: Font = ThemeDB.fallback_font
	for i in neon_list.size():
		var n: Dictionary = neon_list[i]
		var rect := Rect2(origin + Vector2(float(n["x"]), float(n["y"])), Vector2(float(n["w"]), float(n["h"])))
		if debug_boxes:
			draw_rect(rect, Color.YELLOW, false, 1.0)
		var level: float = RoomDetails.neon_level(real_s, p.uid, i, dark, neon_on, window, burst)
		if level <= 0.0:
			continue
		var nc: Color = neon_cols[i]
		if not bool(n.get("plate", true)):
			# Baked tubes on a baked dark panel (wave 5): no patch, no text; the tubes' own colour glows over the art.
			draw_rect(rect.grow(4.0), Color(nc, 0.10 * level))
			draw_rect(rect, Color(nc.lightened(0.35), 0.30 * level))
			draw_rect(rect.grow(-1.0), Color(nc.lightened(0.5), 0.6 * level), false, 1.5)
			continue
		draw_rect(rect.grow(3.0), Color(nc, 0.16 * level))
		draw_rect(rect, Color(0.05, 0.03, 0.07, 0.8))
		draw_rect(rect.grow(-1.0), Color(nc, level), false, 1.5)
		var fs: int = maxi(6, int(rect.size.y * 0.55))
		draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + fs * 0.36), str(n.get("text", "OPEN")),
				HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, Color(nc.lerp(Color.WHITE, 0.45), level))


## Fish tanks (wave 5): translucent water tint and a soft light shaft, rising bubbles and 3..5 slow fish silhouettes.
## Everything is laid out inside the anchor rect (fish ping-pong between the walls, bubbles wrap at the surface), so nothing
## needs a clip and nothing spills onto the baked frame. Water dims a little after dark (the room light drops, the tank stays).
func _draw_tanks(p: TowerModel.Placement, origin: Vector2, e: Dictionary, real_s: float, dark: float) -> void:
	var list: Array = e["tanks"]
	var fish_col: Color = _st["tank_fish_col"]
	var bub_col: Color = _st["tank_bubble_col"]
	var tint: float = _st["tank_tint"]
	for i in list.size():
		var tk: Dictionary = list[i]
		var rect := Rect2(origin + Vector2(float(tk["x"]), float(tk["y"])), Vector2(float(tk["w"]), float(tk["h"])))
		var water := Color(str(tk.get("c", "#08546A")))
		draw_rect(rect, Color(water.lightened(0.25), tint * (1.0 - 0.4 * dark)))
		# One soft light shaft that drifts slowly across the top.
		var sx: float = rect.position.x + rect.size.x * (0.2 + 0.5 * (0.5 + 0.5 * sin(real_s * 0.25 + float(p.uid))))
		draw_rect(Rect2(sx, rect.position.y, rect.size.x * 0.12, rect.size.y), Color(1, 1, 1, 0.035 * (1.0 - 0.5 * dark)))
		var n: int = RoomDetails.tank_fish_count(p.uid, i, _st["tank_fish_min"], _st["tank_fish_max"])
		var fl: float = clampf(rect.size.x * 0.16, 9.0, 18.0)  ## body length
		var fh: float = fl * 0.42
		var span: float = maxf(1.0, rect.size.x - fl - 2.0)
		var floor_px: float = _st["tank_floor"]  ## gravel strip at the bottom of the baked tank, fish and bubbles stay above it
		var vspan: float = maxf(1.0, rect.size.y - floor_px - fh - 2.0)
		for k in n:
			var f: Vector3 = RoomDetails.tank_fish(real_s, p.uid, i, k, span, _st["tank_speed"])
			var cx: float = rect.position.x + 1.0 + fl * 0.5 + f.x * span
			var cy: float = rect.position.y + 1.0 + fh * 0.5 + f.y * vspan
			var d: float = f.z
			var tail: float = fl * 0.5
			draw_colored_polygon(PackedVector2Array([
					Vector2(cx + d * fl * 0.5, cy), Vector2(cx, cy - fh * 0.5), Vector2(cx - d * fl * 0.25, cy - fh * 0.15),
					Vector2(cx - d * (fl * 0.5 + tail * 0.3), cy - fh * 0.5), Vector2(cx - d * (fl * 0.5 + tail * 0.3), cy + fh * 0.5),
					Vector2(cx - d * fl * 0.25, cy + fh * 0.15), Vector2(cx, cy + fh * 0.5)]), fish_col)
		for k in TANK_BUBBLES:
			var b: Vector2 = RoomDetails.tank_bubble(real_s, p.uid, i, k, TANK_BUBBLES, _st["tank_bubble_period"])
			var bx: float = rect.position.x + 2.0 + b.x * (rect.size.x - 4.0) + sin(b.y * 9.0 + float(k)) * 1.5
			var by: float = rect.end.y - floor_px - b.y * (rect.size.y - floor_px - 2.0)
			draw_circle(Vector2(clampf(bx, rect.position.x + 2.0, rect.end.x - 2.0), by), 1.2 + 0.8 * float(k % 2), Color(bub_col, 0.55 * sin(b.y * PI)))
		if debug_boxes:
			draw_rect(rect, Color.LIME, false, 1.0)


## Candle flicker over the baked flames: a warm halo that pulses (stronger after dusk) and a small bright flame tip
## that sways. Translucent, no patch, so the baked candle stays underneath.
func _draw_candles(p: TowerModel.Placement, origin: Vector2, list: Array, real_s: float, dark: float) -> void:
	var halo: float = _st["candle_halo"]
	var col: Color = _st["candle_col"]
	var core: Color = _st["candle_core"]
	var rate: float = _st["candle_rate"]
	var boost: float = 1.0 + dark
	for i in list.size():
		var c: Vector2 = origin + Vector2(float(list[i]["x"]), float(list[i]["y"]))
		var f: Vector3 = RoomDetails.candle_flicker(real_s, p.uid, i, rate)
		draw_circle(c, halo * (0.7 + 0.3 * f.z), Color(col, 0.10 * f.z * boost))
		draw_circle(c + Vector2(f.x * 0.5, 0.0), halo * 0.45 * f.z, Color(col, 0.16 * f.z * boost))
		var tip := Vector2(c.x + f.x * 1.2, c.y - 5.0 * f.y)
		draw_line(c + Vector2(0.0, 2.0), tip, Color(core, 0.85), 2.0, true)
		if debug_boxes:
			draw_rect(Rect2(c - Vector2(4, 8), Vector2(8, 12)), Color.ORANGE, false, 1.0)


## TV standby test: true when every resident/guest of the room is inside the PeopleView sleep window (same helper as the
## room lights). Without any resident (evidence towers) it falls back to the placement uid's own window.
static func tv_residents_asleep(uids: PackedInt32Array, placement_uid: int, t: float, bed: float, wake: float, offset: float) -> bool:
	if uids.is_empty():
		return PeopleView.is_asleep_time(placement_uid, t, 1440.0, bed, wake, offset)
	return PeopleView.all_asleep_time(uids, t, 1440.0, bed, wake, offset)


## Living-room TVs (wave 4). On: flickering light content (news, show or film bands, a new programme every few seconds)
## and, after dusk, a soft tinted wash around the set. Standby (nobody home, asleep, or off hours): dark glass and a red dot.
## Returns true when any TV is on (the layer then redraws at LIVE_HZ for the flicker).
func _draw_tvs(p: TowerModel.Placement, origin: Vector2, list: Array, t: float, real_s: float, dark: float) -> bool:
	var present: int = int(_present.call(p)) if _present.is_valid() else 0
	var asleep: bool = tv_residents_asleep(_residents.call(p) as PackedInt32Array if _residents.is_valid() else PackedInt32Array(),
			p.uid, t, _st["sleep_bed"], _st["sleep_wake"], _st["sleep_offset"])
	var state: int = RoomDetails.tv_state(p.uid, t, present, asleep, _st["tv_evening"], _st["tv_morning_start"],
			_st["tv_morning_end"], _st["tv_share"])
	var any_on: bool = false
	for i in list.size():
		var tv: Dictionary = list[i]
		var rect := Rect2(origin + Vector2(float(tv["x"]), float(tv["y"])), Vector2(float(tv["w"]), float(tv["h"])))
		if state != RoomDetails.Tv.ON:
			draw_rect(rect, _st["tv_off"])
			draw_circle(Vector2(rect.end.x - 4.0, rect.end.y - 3.5), 1.6, _st["tv_standby"])
		else:
			any_on = true
			_draw_tv_content(rect, RoomDetails.tv_program(real_s, p.uid, i, _st["tv_cycle"]),
					RoomDetails.tv_flicker(real_s, p.uid, i, _st["tv_rate"]), RoomDetails.tv_band_shift(real_s, p.uid, _st["tv_cycle"]), dark)
		if debug_boxes:
			draw_rect(rect, Color.LIME, false, 1.0)
	return any_on


const _TV_NEWS: Array[Color] = [Color("#cfdcec"), Color("#2f5d9c"), Color("#d8453a")]
const _TV_SHOW: Array[Color] = [Color("#f4c04e"), Color("#ee7a4b"), Color("#86cfae")]
const _TV_FILM: Array[Color] = [Color("#5fb3b8"), Color("#d98b4f"), Color("#1f3d4a")]


func _draw_tv_content(rect: Rect2, program: int, level: float, shift: int, dark: float) -> void:
	var pal: Array[Color] = _TV_NEWS if program == 0 else (_TV_SHOW if program == 1 else _TV_FILM)
	var lit := func(c: Color) -> Color: return Color(c.r * level, c.g * level, c.b * level, 1.0)
	var w: float = rect.size.x
	var h: float = rect.size.y
	match program:
		0:  # news: studio backdrop, presenter block, red lower third with a white ticker
			draw_rect(rect, lit.call(pal[0]))
			draw_rect(Rect2(rect.position + Vector2(w * (0.12 + 0.1 * shift), h * 0.15), Vector2(w * 0.22, h * 0.55)), lit.call(pal[1]))
			draw_rect(Rect2(rect.position + Vector2(0.0, h * 0.72), Vector2(w, h * 0.16)), lit.call(pal[2]))
			draw_rect(Rect2(rect.position + Vector2(w * 0.05, h * 0.9), Vector2(w * 0.9, h * 0.06)), lit.call(Color.WHITE))
		1:  # show: three warm colour bands that rotate
			for b in 3:
				draw_rect(Rect2(rect.position + Vector2(w * float(b) / 3.0, 0.0), Vector2(w / 3.0 + 1.0, h)), lit.call(pal[(b + shift) % 3]))
		_:  # film: letterbox, teal sky over an orange horizon
			draw_rect(rect, lit.call(Color.BLACK))
			var bar: float = h * 0.14
			draw_rect(Rect2(rect.position + Vector2(0.0, bar), Vector2(w, (h - 2.0 * bar) * 0.55)), lit.call(pal[0]))
			draw_rect(Rect2(rect.position + Vector2(0.0, bar + (h - 2.0 * bar) * 0.55), Vector2(w, (h - 2.0 * bar) * 0.45)), lit.call(pal[1 if shift != 2 else 2]))
	if dark >= float(_st["tv_glow_dark"]):
		var tint: Color = pal[1]
		var a: float = clampf((dark - float(_st["tv_glow_dark"])) / 0.4, 0.0, 1.0) * level
		draw_rect(rect.grow(12.0), Color(tint, 0.05 * a))
		draw_rect(rect.grow(5.0), Color(tint, 0.09 * a))


func _draw_monitor(p: TowerModel.Placement, origin: Vector2, m: Dictionary, index: int, seats: int,
		present: int, real_s: float, minute_of_day: int) -> void:
	var pad: float = _st["mon_pad"]
	var rect := Rect2(origin + Vector2(float(m["x"]), float(m["y"])), Vector2(float(m["w"]), float(m["h"]))).grow(pad)
	var seat: int = int(m.get("seat", 0))
	var cycle: float = _st["mon_cycle"]
	var mode: int = RoomDetails.screen_mode(RoomDetails.seat_phase(p.uid, seat, index),
			real_s + float(RoomDetails.stagger_seconds(p.uid, seat, index, cycle)), cycle,
			RoomDetails.seat_occupied(p.uid, seat, seats, present), minute_of_day,
			int(_st["mon_start"]), int(_st["mon_end"]))
	draw_rect(rect, _st["mon_off"])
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
