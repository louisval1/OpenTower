class_name DayNight
extends RefCounted
## Pure day/night curve: game minute-of-day in, sky colours / ambient tint / darkness / stars /
## sun and moon positions out. No scene access, no randomness, no clock reads.
##
## Implements design/quick-specs/day-night-lighting.md sections 1 and 3. Keys come from
## assets/data/day_night.json (schema, all keys snake_case):
##   minutes_per_day: int (must equal simulation.json minutes_per_day), darkness_steps: int,
##   keyframes: [{hour, sky_top, sky_horizon, tint, tint_strength, darkness, star_alpha}] sorted by hour,
##   bodies: {sun_up_from, sun_up_to, moon_up_from, moon_up_to, x_min, x_max, horizon_y, apex_y,
##            glow_scale_horizon, glow_scale_apex, parallax_y},
##   stars: {twinkle_period_minutes, twinkle_depth},
##   skyline: {far|near: {scroll, day, day_alpha, night}, lit_a|lit_b: {from, to}, zoom_factor},
##   redraw: {sky_minute_step}.
## Between consecutive keys: u = smoothstep(0, 1, (h - h0) / (h1 - h0)); the last key wraps to the
## first key at +24 h, so the 21:00 night key holds until midnight.

## One keyframe (hour in game hours, 0-24).
class Keyframe extends RefCounted:
	var hour: float = 0.0
	var sky_top: Color = Color.BLACK
	var sky_horizon: Color = Color.BLACK
	var tint: Color = Color.WHITE
	var tint_strength: float = 0.0
	var darkness: float = 0.0
	var star_alpha: float = 0.0


## Result of `sample()`. Screen positions are fractions of the viewport (0-1).
class Sample extends RefCounted:
	var sky_top: Color = Color("#7FB6E6")
	var sky_horizon: Color = Color("#9CC9E8")
	var ambient_tint: Color = Color.WHITE
	var ambient_strength: float = 0.0
	## `Color.WHITE.lerp(ambient_tint, ambient_strength)`: the structure self_modulate.
	var ambient: Color = Color.WHITE
	## Darkness d (0 day .. 1 night), quantised to 1/darkness_steps.
	var darkness: float = 0.0
	var star_alpha: float = 0.0
	var sun_up: bool = false
	var sun_pos: Vector2 = Vector2.ZERO
	var sun_glow_scale: float = 1.0
	var moon_up: bool = false
	var moon_pos: Vector2 = Vector2.ZERO
	var moon_glow_scale: float = 1.0

var minutes_per_day: int = 1440
var darkness_steps: int = 32
var sky_minute_step: int = 1
var _keys: Array[Keyframe] = []
var _bodies: Dictionary = {}
var _skyline: Dictionary = {}
var _stars: Dictionary = {}


## Loads from a JSON file; returns an invalid (no keys) instance and logs on failure.
static func load_from_file(path: String) -> DayNight:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("DayNight: cannot read %s" % path)
		return DayNight.new()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("DayNight: invalid JSON in %s" % path)
		return DayNight.new()
	return from_dict(parsed as Dictionary)


## Builds from a parsed dictionary (see the schema above). Keys are sorted by hour; fewer than two
## valid keys leaves the instance invalid.
static func from_dict(d: Dictionary) -> DayNight:
	var dn := DayNight.new()
	dn.minutes_per_day = maxi(1, int(d.get("minutes_per_day", 1440)))
	dn.darkness_steps = maxi(1, int(d.get("darkness_steps", 32)))
	dn._bodies = d.get("bodies", {}) as Dictionary
	dn._skyline = d.get("skyline", {}) as Dictionary
	dn._stars = d.get("stars", {}) as Dictionary
	dn.sky_minute_step = maxi(1, int((d.get("redraw", {}) as Dictionary).get("sky_minute_step", 1)))
	for raw: Variant in d.get("keyframes", []) as Array:
		if not (raw is Dictionary):
			continue
		var r := raw as Dictionary
		var k := Keyframe.new()
		k.hour = float(r.get("hour", 0.0))
		k.sky_top = Color.html(str(r.get("sky_top", "#000000")))
		k.sky_horizon = Color.html(str(r.get("sky_horizon", "#000000")))
		k.tint = Color.html(str(r.get("tint", "#FFFFFF")))
		k.tint_strength = float(r.get("tint_strength", 0.0))
		k.darkness = float(r.get("darkness", 0.0))
		k.star_alpha = float(r.get("star_alpha", 0.0))
		dn._keys.append(k)
	dn._keys.sort_custom(func(a: Keyframe, b: Keyframe) -> bool: return a.hour < b.hour)
	if dn._keys.size() < 2:
		push_error("DayNight: need at least two keyframes")
		dn._keys.clear()
	return dn


## True when keyframes loaded; an invalid instance returns default day samples.
func is_valid() -> bool:
	return _keys.size() >= 2


## Rounds `minute` down to a multiple of `step` (redraw discipline for the sky).
static func quantize_minute(minute: float, step: int) -> float:
	return floorf(minute / float(maxi(1, step))) * float(maxi(1, step))


## Rounds darkness to the nearest 1/steps.
static func quantize_darkness(d: float, steps: int = 32) -> float:
	return roundf(clampf(d, 0.0, 1.0) * float(steps)) / float(steps)


## Twinkle cross-fade weights (x for star set A, y for set B, each 0..1) at `minute`; slow sine,
## so the two sets trade brightness. Multiply by `Sample.star_alpha`.
func star_weights(minute: float) -> Vector2:
	var period := maxf(1.0, float(_stars.get("twinkle_period_minutes", 90.0)))
	var depth := clampf(float(_stars.get("twinkle_depth", 0.4)), 0.0, 1.0)
	var w := 0.5 + 0.5 * sin(TAU * minute / period)
	return Vector2(1.0 - depth * (1.0 - w), 1.0 - depth * w)


## Horizon height as a fraction of viewport height (shared by the gradient and the stars area).
func horizon_y() -> float:
	return float(_bodies.get("horizon_y", 0.68))


## Fraction of the camera's vertical travel that sun and moon follow (spec: 0.05).
func body_parallax() -> float:
	return float(_bodies.get("parallax_y", 0.05))


## Fraction of camera zoom applied to skyline and star scale (spec: 0.5).
func zoom_factor() -> float:
	return float(_skyline.get("zoom_factor", 0.5))


## Skyline layer config {scroll, day, day_alpha, night} for "far" or "near" ({} when missing).
func skyline_layer(layer: String) -> Dictionary:
	return _skyline.get(layer, {}) as Dictionary


## Alpha of lit-window mask "lit_a" or "lit_b" at darkness `d`: smoothstep(from, to, d).
func lit_alpha(mask: String, d: float) -> float:
	var m: Dictionary = _skyline.get(mask, {}) as Dictionary
	if m.is_empty():
		return 0.0
	return smoothstep(float(m.get("from", 0.0)), float(m.get("to", 1.0)), d)


## Skyline modulate for "far" or "near" at darkness `d` (day colour lerped to night colour).
func skyline_color(layer: String, d: float) -> Color:
	var l := skyline_layer(layer)
	if l.is_empty():
		return Color.WHITE
	var day := Color.html(str(l.get("day", "#FFFFFF")))
	day.a = float(l.get("day_alpha", 1.0))
	var night := Color.html(str(l.get("night", "#000000")))
	return day.lerp(night, clampf(d, 0.0, 1.0))


## Evaluates everything at `minute` (game minutes; any value, the day wraps; fractional allowed).
func sample(minute: float) -> Sample:
	var s := Sample.new()
	if not is_valid():
		return s
	var h := fposmod(minute / float(minutes_per_day) * 24.0, 24.0)
	if h < _keys[0].hour:
		h += 24.0
	var i := _keys.size() - 1
	for n in _keys.size() - 1:
		if h < _keys[n + 1].hour:
			i = n
			break
	var a: Keyframe = _keys[i]
	var b: Keyframe = _keys[(i + 1) % _keys.size()]
	var h1 := b.hour if i < _keys.size() - 1 else b.hour + 24.0
	var span := h1 - a.hour
	var u := smoothstep(0.0, 1.0, (h - a.hour) / span) if span > 0.0 else 0.0
	s.sky_top = a.sky_top.lerp(b.sky_top, u)
	s.sky_horizon = a.sky_horizon.lerp(b.sky_horizon, u)
	s.ambient_tint = a.tint.lerp(b.tint, u)
	s.ambient_strength = lerpf(a.tint_strength, b.tint_strength, u)
	s.ambient = Color.WHITE.lerp(s.ambient_tint, s.ambient_strength)
	s.darkness = quantize_darkness(lerpf(a.darkness, b.darkness, u), darkness_steps)
	s.star_alpha = lerpf(a.star_alpha, b.star_alpha, u)
	_fill_bodies(s, fposmod(h, 24.0))
	return s


func _fill_bodies(s: Sample, h: float) -> void:
	if _bodies.is_empty():
		return
	var sun := _arc(h, float(_bodies.get("sun_up_from", 6.0)), float(_bodies.get("sun_up_to", 18.5)))
	s.sun_up = sun >= 0.0
	if s.sun_up:
		s.sun_pos = _arc_pos(sun)
		s.sun_glow_scale = _arc_glow(sun)
	var moon := _arc(h, float(_bodies.get("moon_up_from", 18.5)), float(_bodies.get("moon_up_to", 6.0)))
	s.moon_up = moon >= 0.0
	if s.moon_up:
		s.moon_pos = _arc_pos(moon)
		s.moon_glow_scale = _arc_glow(moon)


## Progress 0..1 along the body's up-interval [from, to) (wrapping midnight), or -1 when down.
func _arc(h: float, from_h: float, to_h: float) -> float:
	var dur := fposmod(to_h - from_h, 24.0)
	if dur <= 0.0:
		return -1.0
	var t := fposmod(h - from_h, 24.0)
	return t / dur if t < dur else -1.0


## Parabola height 0 (horizon) .. 1 (apex) for progress u.
func _arc_height(u: float) -> float:
	return 4.0 * u * (1.0 - u)


func _arc_pos(u: float) -> Vector2:
	var x := lerpf(float(_bodies.get("x_min", 0.1)), float(_bodies.get("x_max", 0.9)), u)
	var y := lerpf(float(_bodies.get("horizon_y", 0.68)), float(_bodies.get("apex_y", 0.18)), _arc_height(u))
	return Vector2(x, y)


func _arc_glow(u: float) -> float:
	return lerpf(float(_bodies.get("glow_scale_horizon", 1.0)), float(_bodies.get("glow_scale_apex", 0.7)), _arc_height(u))
