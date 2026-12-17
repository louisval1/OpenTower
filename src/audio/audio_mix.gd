class_name AudioMix
extends RefCounted
## Pure mixing maths: slider (0..1) to bus dB and mute resolution. No engine state touched.

const MUTE_DB: float = -80.0  ## Volume written to a bus whose slider is at 0 (the bus is also muted).


## bus_dB = default_db + linear_to_db(v). v <= 0 returns MUTE_DB (the caller mutes the bus).
static func volume_to_db(default_db: float, v: float) -> float:
	if is_silent(v):
		return MUTE_DB
	return default_db + linear_to_db(clampf(v, 0.0, 1.0))


## True when slider value `v` mutes its bus.
static func is_silent(v: float) -> bool:
	return v <= 0.0


## Master is muted by the mute switch, or by mute-when-unfocused while the window lacks focus.
static func master_muted(mute: bool, mute_unfocused: bool, focused: bool) -> bool:
	return mute or (mute_unfocused and not focused)


## Coerces a settings value to a 0..1 float; anything non-numeric (or NaN) gives `fallback`.
static func sanitize_volume(value: Variant, fallback: float) -> float:
	if value is float or value is int:
		var f: float = float(value)
		if is_nan(f):
			return fallback
		return clampf(f, 0.0, 1.0)
	return fallback


## Coerces a settings value to bool; non-bool gives `fallback`.
static func sanitize_bool(value: Variant, fallback: bool) -> bool:
	return bool(value) if value is bool else fallback


## Hum gain for a tower of `floors` floors: min_db at 0 floors rising linearly to 0 dB at `full`.
static func hum_gain_db(floors: int, min_db: float, full: int) -> float:
	if full <= 0:
		return 0.0
	return lerpf(min_db, 0.0, clampf(float(floors) / float(full), 0.0, 1.0))
