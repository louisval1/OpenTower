class_name RoomDetails
extends RefCounted
## Anchors for animated room details (wall clocks, monitors) plus the pure math the DetailLayer draws with.
## Implements design/quick-specs/room-detail-animation.md sections 3 and 4.
##
## Data: assets/data/room_details.json, keyed by facility id then variant index (same order as
## room_variants.json `variants`), pixels from the room's top-left. A missing id or variant means no details.

const PATH := "res://assets/data/room_details.json"
const ROOM_H_PX := 256

## Monitor content modes, cycled in this order.
enum Screen { OFF, SPREADSHEET, BROWSER, CHAT, SCREENSAVER }
const CONTENT_MODES := 4  ## spreadsheet, browser, chat, screensaver

var _data: Dictionary = {}


## Loads the JSON at `path`. A missing or malformed file gives an empty set (no details).
static func load_file(path: String = PATH) -> RoomDetails:
	var rd := RoomDetails.new()
	if not FileAccess.file_exists(path):
		return rd
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		rd._data = parsed
	return rd


## Builds from an already parsed dictionary (tests).
static func from_dict(d: Dictionary) -> RoomDetails:
	var rd := RoomDetails.new()
	rd._data = d
	return rd


## Variant entry dictionary for a facility and variant ({} when none).
func entry(def_id: String, variant: int) -> Dictionary:
	var arr: Variant = _data.get(def_id, null)
	if not (arr is Array) or variant < 0 or variant >= (arr as Array).size():
		return {}
	var e: Variant = (arr as Array)[variant]
	return e if e is Dictionary else {}


## True when any facility variant has details.
func has_details(def_id: String, variant: int) -> bool:
	return not entry(def_id, variant).is_empty()


## Clock anchors: Array of {x, y, r} (centre and radius, px).
func clocks(def_id: String, variant: int) -> Array:
	return entry(def_id, variant).get("clock", [])


## Monitor anchors: Array of {x, y, w, h, seat} (screen rect px, seat index).
func monitors(def_id: String, variant: int) -> Array:
	return entry(def_id, variant).get("monitor", [])


## Steam source anchors: Array of {x, y} (px, where wisps leave the machine; they rise from there).
func steams(def_id: String, variant: int) -> Array:
	return entry(def_id, variant).get("steam", [])


## Status LED anchors: Array of {x, y, c} (centre px, `c` optional colour "#rrggbb", `rate` optional blinks/s).
func leds(def_id: String, variant: int) -> Array:
	return entry(def_id, variant).get("led", [])


## Neon sign anchors: Array of {x, y, w, h, text, c} (rect px, label, optional colour). Lit only after dusk.
func neons(def_id: String, variant: int) -> Array:
	return entry(def_id, variant).get("neon", [])


## Candle anchors: Array of {x, y} (px, centre of the baked flame; the flicker is drawn over it).
func candles(def_id: String, variant: int) -> Array:
	return entry(def_id, variant).get("candle", [])


## TV anchors (apartments): Array of {x, y, w, h} (the baked screen's inner rect, px; patched, bezel stays baked).
func tvs(def_id: String, variant: int) -> Array:
	return entry(def_id, variant).get("tv", [])


## Fish tank anchors (wave 5): Array of {x, y, w, h, c} (the baked water rect px, optional water colour "#rrggbb").
## Bubbles and fish are drawn clipped inside this rect, so the glass frame stays baked.
func tanks(def_id: String, variant: int) -> Array:
	return entry(def_id, variant).get("tank", [])


## True when a variant has anything that animates in real time (steam, LED, neon, candles, TV, tanks), not just clocks and monitors.
func has_live(def_id: String, variant: int) -> bool:
	return not (steams(def_id, variant).is_empty() and leds(def_id, variant).is_empty() and neons(def_id, variant).is_empty() \
			and candles(def_id, variant).is_empty() and tvs(def_id, variant).is_empty() and tanks(def_id, variant).is_empty())


## Number of seats a variant's monitors refer to (highest seat index + 1).
func seat_count(def_id: String, variant: int) -> int:
	var n := 0
	for m: Dictionary in monitors(def_id, variant):
		n = maxi(n, int(m.get("seat", 0)) + 1)
	return n


## Tunables for a detail kind ("clock", "monitor"); `fallback` when absent.
func kind_value(kind: String, key: String, fallback: Variant) -> Variant:
	var k: Variant = _data.get("kinds", {})
	if k is Dictionary and (k as Dictionary).get(kind, null) is Dictionary:
		return ((k as Dictionary)[kind] as Dictionary).get(key, fallback)
	return fallback


## Facility ids that have at least one entry (everything but "kinds" and "_comment").
func facility_ids() -> Array[String]:
	var out: Array[String] = []
	for k: String in _data.keys():
		if _data[k] is Array:
			out.append(k)
	return out


## Validation problems against a room width in px (empty array = valid). `width_px` is the room width
## for the variant; anchors must lie inside it and inside `height_px` (256 for ordinary rooms; cinema, sky garden and transit hub are taller).
func validate(def_id: String, variant: int, width_px: int, height_px: int = ROOM_H_PX) -> Array[String]:
	var errs: Array[String] = []
	for c: Dictionary in clocks(def_id, variant):
		var r: float = float(c.get("r", 0))
		if r <= 0 or float(c["x"]) - r < 0 or float(c["x"]) + r > width_px or float(c["y"]) - r < 0 or float(c["y"]) + r > height_px:
			errs.append("%s[%d] clock out of range" % [def_id, variant])
	for m: Dictionary in monitors(def_id, variant):
		if float(m["w"]) <= 0 or float(m["h"]) <= 0 or float(m["x"]) < 0 or float(m["y"]) < 0 \
				or float(m["x"]) + float(m["w"]) > width_px or float(m["y"]) + float(m["h"]) > height_px:
			errs.append("%s[%d] monitor out of range" % [def_id, variant])
	for st: Dictionary in steams(def_id, variant):
		if float(st["x"]) < 0 or float(st["x"]) > width_px or float(st["y"]) < 0 or float(st["y"]) > height_px:
			errs.append("%s[%d] steam out of range" % [def_id, variant])
	for l: Dictionary in leds(def_id, variant):
		if float(l["x"]) < 0 or float(l["x"]) > width_px or float(l["y"]) < 0 or float(l["y"]) > height_px:
			errs.append("%s[%d] led out of range" % [def_id, variant])
	for n: Dictionary in neons(def_id, variant):
		if float(n["w"]) <= 0 or float(n["h"]) <= 0 or float(n["x"]) < 0 or float(n["y"]) < 0 \
				or float(n["x"]) + float(n["w"]) > width_px or float(n["y"]) + float(n["h"]) > height_px:
			errs.append("%s[%d] neon out of range" % [def_id, variant])
	for cd: Dictionary in candles(def_id, variant):
		if float(cd["x"]) < 0 or float(cd["x"]) > width_px or float(cd["y"]) < 0 or float(cd["y"]) > height_px:
			errs.append("%s[%d] candle out of range" % [def_id, variant])
	for tv: Dictionary in tvs(def_id, variant):
		if float(tv["w"]) <= 0 or float(tv["h"]) <= 0 or float(tv["x"]) < 0 or float(tv["y"]) < 0 \
				or float(tv["x"]) + float(tv["w"]) > width_px or float(tv["y"]) + float(tv["h"]) > height_px:
			errs.append("%s[%d] tv out of range" % [def_id, variant])
	for tk: Dictionary in tanks(def_id, variant):
		if float(tk["w"]) <= 0 or float(tk["h"]) <= 0 or float(tk["x"]) < 0 or float(tk["y"]) < 0 \
				or float(tk["x"]) + float(tk["w"]) > width_px or float(tk["y"]) + float(tk["h"]) > height_px:
			errs.append("%s[%d] tank out of range" % [def_id, variant])
	return errs


## Clock hand angles in radians, clockwise from 12 o'clock, for `minutes` of game time (any float, wraps by itself).
## Returns Vector2(hour_angle, minute_angle). Example: 03:00 -> (PI / 2, 0).
static func hand_angles(minutes: float) -> Vector2:
	var m: float = fposmod(minutes, 1440.0)
	return Vector2(fposmod(m, 720.0) / 720.0 * TAU, fposmod(m, 60.0) / 60.0 * TAU)


## Screen-space unit direction for a clock angle (0 = up, clockwise).
static func hand_dir(angle: float) -> Vector2:
	return Vector2(sin(angle), -cos(angle))


## Stable per-monitor phase in 0..CONTENT_MODES-1 so neighbouring screens differ.
static func seat_phase(uid: int, seat: int, index: int) -> int:
	var h: int = (uid * 73856093) ^ (seat * 19349663) ^ (index * 83492791)
	return posmod(h >> 4, CONTENT_MODES)


## Rank order of seat `seat` among `seats` for a room: seat i is occupied when its rank is below the present count.
static func seat_occupied(uid: int, seat: int, seats: int, present: int) -> bool:
	if seats <= 0:
		return false
	return posmod(seat + uid, seats) < present


## What a monitor shows. `real_seconds` is real time; the content advances every `cycle_seconds`.
## OFF when nobody sits at the seat or `minute_of_day` is outside [work_start, work_end).
static func screen_mode(phase: int, real_seconds: float, cycle_seconds: float, occupied: bool,
		minute_of_day: int, work_start: int, work_end: int) -> int:
	if not occupied or minute_of_day < work_start or minute_of_day >= work_end:
		return Screen.OFF
	var step: int = int(floor(real_seconds / maxf(0.25, cycle_seconds)))
	return 1 + posmod(step + phase, CONTENT_MODES)


## Whole-second stagger (0..cycle-1) so screens in one room do not all change on the same second.
static func stagger_seconds(uid: int, seat: int, index: int, cycle_seconds: float) -> int:
	var h: int = (uid * 2654435 + seat * 40503 + index * 9973) >> 3
	return posmod(h, maxi(1, int(cycle_seconds)))


## Steam wisp state for wisp `k` of `count` at real time `real_s` (cycle `period` seconds): Vector3(x sway px,
## rise px, alpha 0..1). Phase 0 starts at the source with alpha 0, fades in, then out at `rise_px`.
static func steam_wisp(real_s: float, uid: int, index: int, k: int, count: int, period: float, rise_px: float) -> Vector3:
	var ph: float = fposmod(real_s / maxf(0.25, period) + float(k) / float(maxi(1, count)) + float((uid * 7 + index * 3) % 10) * 0.1, 1.0)
	var sway: float = sin(ph * TAU * 1.5 + float(k) * 2.1) * 2.5 * ph
	return Vector3(sway, ph * rise_px, sin(ph * PI) * 0.55)


## LED state at `real_s`: true = lit. `rate` blinks per second; a stable per-LED offset desyncs neighbours.
## Duty is 50%, with an occasional double flash (every 4th beat) so it reads as activity, not a metronome.
static func led_on(real_s: float, uid: int, index: int, rate: float) -> bool:
	var t: float = real_s * maxf(0.1, rate) + float((uid * 5 + index * 3) % 8) * 0.125
	var beat: int = int(floor(t))
	var f: float = t - float(beat)
	if posmod(beat, 4) == 3:
		return f < 0.25 or (f >= 0.5 and f < 0.75)
	return f < 0.5


## Neon brightness 0..1. 0 while `darkness` < `on_darkness` (daytime: unlit). After dusk it is 1 with an irregular
## flicker: in each `window` seconds a short burst (first `burst` seconds) drops to 0.25 on a hash of the
## quarter-second step, in about 1 window in 3. Deterministic for a given (real_s, uid, index).
static func neon_level(real_s: float, uid: int, index: int, darkness: float, on_darkness: float, window: float, burst: float) -> float:
	if darkness < on_darkness:
		return 0.0
	var w: float = maxf(0.5, window)
	var shifted: float = real_s + float((uid * 3 + index * 5) % 7)
	var win: int = int(floor(shifted / w))
	var into: float = shifted - float(win) * w
	var h: int = ((win * 73856093) ^ (uid * 19349663) ^ (index * 83492791)) >> 3
	if posmod(h, 3) != 0 or into >= burst:
		return 1.0
	var step: int = int(floor(into * 4.0))
	return 0.25 if posmod((h >> 5) + step, 2) == 0 else 1.0


## Candle flame state at `real_s` for candle `index` of room `uid`, sampled at `rate` steps per second (4 Hz ticks
## alias it to a lively flicker): Vector3(x sway px -1..1, height scale 0.8..1.25, glow 0.55..1). Deterministic,
## desynchronised per candle by a hash of (uid, index).
static func candle_flicker(real_s: float, uid: int, index: int, rate: float) -> Vector3:
	var step: int = int(floor(real_s * maxf(0.5, rate)))
	var h: int = ((step * 73856093) ^ (uid * 19349663) ^ (index * 83492791)) >> 3
	var a: float = float(posmod(h, 256)) / 255.0
	var b: float = float(posmod(h >> 8, 256)) / 255.0
	return Vector3(a * 2.0 - 1.0, 0.8 + 0.45 * b, 0.55 + 0.45 * (1.0 - absf(a - b)))


## TV states.
enum Tv { STANDBY, ON }
const TV_PROGRAMS := 3  ## news, show, film

## Whether a living-room TV is on (wave 4, apartments). Needs someone home (`present` > 0) and awake (`asleep` false, from the same
## bed and wake times the residents use). On in the evening [evening_start, midnight) and on a deterministic ~`morning_share`
## of mornings in [morning_start, morning_end); standby otherwise. `game_minutes` is absolute, so the morning pick changes by day.
static func tv_state(uid: int, game_minutes: float, present: int, asleep: bool, evening_start: int, morning_start: int,
		morning_end: int, morning_share: float) -> int:
	if present <= 0 or asleep:
		return Tv.STANDBY
	var m: int = int(floor(fposmod(game_minutes, 1440.0)))
	if m >= evening_start:
		return Tv.ON
	if m >= morning_start and m < morning_end:
		var day: int = int(floor(game_minutes / 1440.0))
		var h: int = ((day * 73856093) ^ (uid * 19349663)) >> 5
		return Tv.ON if float(posmod(h, 100)) < morning_share * 100.0 else Tv.STANDBY
	return Tv.STANDBY


## Program on a TV (0 news, 1 show, 2 film): changes every `cycle_seconds` of real time, staggered per TV by (uid, index).
static func tv_program(real_s: float, uid: int, index: int, cycle_seconds: float) -> int:
	var shifted: float = real_s + float((uid * 5 + index * 3) % 7) * 0.9
	var step: int = int(floor(shifted / maxf(0.5, cycle_seconds)))
	var h: int = ((step * 73856093) ^ (uid * 19349663) ^ (index * 83492791)) >> 4
	return posmod(h, TV_PROGRAMS)


## Screen brightness flicker 0.82..1 at `rate` steps per second (deterministic per (uid, index)).
static func tv_flicker(real_s: float, uid: int, index: int, rate: float) -> float:
	var step: int = int(floor(real_s * maxf(0.5, rate)))
	var h: int = ((step * 2654435) ^ (uid * 40503) ^ (index * 9973)) >> 3
	return 0.82 + 0.18 * float(posmod(h, 256)) / 255.0


## Colour band index 0..2 selector of a program at flicker step: bands drift one slot every `drift_seconds`.
static func tv_band_shift(real_s: float, uid: int, drift_seconds: float) -> int:
	return posmod(int(floor(real_s / maxf(0.5, drift_seconds))) + uid, 3)


## Fish count 3..5 of tank `index` in room `uid` (deterministic).
static func tank_fish_count(uid: int, index: int, min_fish: int = 3, max_fish: int = 5) -> int:
	var lo: int = maxi(0, min_fish)
	var hi: int = maxi(lo, max_fish)
	var h: int = ((uid * 19349663) ^ (index * 83492791)) >> 4
	return lo + posmod(h, hi - lo + 1)


## Fish `k` of a tank: Vector3(x 0..1, y 0..1, facing -1 or 1) as fractions of the swimmable span (the caller keeps the fish
## body inside the rect). Slow ping-pong along x at `speed_px` px/s over `span_px`, a gentle vertical bob around a per-fish
## depth. Phase and depth are hashed from (uid, index, k), so every tank differs and a given time always gives the same pose.
static func tank_fish(real_s: float, uid: int, index: int, k: int, span_px: float, speed_px: float) -> Vector3:
	var h: int = ((uid * 73856093) ^ (index * 19349663) ^ (k * 83492791)) >> 3
	var off: float = float(posmod(h, 1000)) / 1000.0
	var depth: float = 0.2 + 0.6 * float(posmod(h >> 10, 1000)) / 1000.0
	var spd: float = speed_px * (0.7 + 0.6 * float(posmod(h >> 20, 100)) / 100.0)
	var ph: float = fposmod(real_s * spd / maxf(1.0, span_px) * 0.5 + off, 1.0) * 2.0
	var x: float = ph if ph < 1.0 else 2.0 - ph
	var y: float = clampf(depth + 0.06 * sin(real_s * 0.9 + float(k) * 1.7 + off * TAU), 0.0, 1.0)
	return Vector3(x, y, 1.0 if ph < 1.0 else -1.0)


## Bubble `k` of `count` in a tank: Vector2(x 0..1 across the rect, rise 0..1 from bottom to top), one rise per
## `period` seconds, evenly spread in phase with a per-tank offset and a fixed x column per bubble (small sway added by the caller).
static func tank_bubble(real_s: float, uid: int, index: int, k: int, count: int, period: float) -> Vector2:
	var h: int = ((uid * 2654435) ^ (index * 40503) ^ (k * 9973)) >> 3
	var ph: float = fposmod(real_s / maxf(0.5, period) + float(k) / float(maxi(1, count)) + float(posmod(uid * 3 + index, 10)) * 0.1, 1.0)
	return Vector2(0.1 + 0.8 * float(posmod(h, 1000)) / 1000.0, ph)
