class_name StressModel
extends RefCounted
## Spec formulas F1 (trip time), F2 (stress per trip) and F3 (recovery). Pure functions of the config.

enum Tint { CALM, UNEASY, ANGRY }

var _cfg: SimConfig


func _init(config: SimConfig) -> void:
	_cfg = config


## F1: trip minutes = walking + climbing + waiting.
func trip_minutes(distance_cells: float, stair_floors: int, wait_minutes: float) -> float:
	return distance_cells / _cfg.walk_speed + stair_floors * _cfg.climb_minutes_per_floor + wait_minutes


## F2 wait term.
func wait_part(wait_minutes: float) -> float:
	return _cfg.wait_rate * wait_minutes


## F2 long-trip term.
func long_part(trip_minutes_value: float) -> float:
	return _cfg.long_rate * maxf(0.0, trip_minutes_value - _cfg.trip_comfort)


## F2 crowd term (`crowd` is the weighted crowd excess C).
func crowd_part(crowd: float) -> float:
	return _cfg.crowd_rate * crowd


## FL2 lift wait term (`lift_wait_minutes` measured in the queue).
func lift_wait_part(lift_wait_minutes: float) -> float:
	return _cfg.lifts.lift_wait_rate * lift_wait_minutes


## FL2 ride term for one ride: `load` is the car load fraction after boarding (0-1).
func ride_part(ride_minutes: float, load: float) -> float:
	var lc: LiftConfig = _cfg.lifts
	var span: float = maxf(1.0 - lc.car_comfort, 0.000001)
	var crowded: float = 1.0 + lc.ride_crowd_mult * maxf(0.0, load - lc.car_comfort) / span
	return lc.ride_rate * ride_minutes * crowded


## F2/FL2: stress added by one trip. `wait_minutes` is the non-lift wait (W_o); `lift_wait_minutes`
## and `ride_stress` (sum of ride_part over the rides) are zero for stairs-only trips. A failed trip
## adds only the wait terms and the flat penalty.
func trip_stress(wait_minutes: float, trip_minutes_value: float, crowd: float, failed: bool,
		lift_wait_minutes: float = 0.0, ride_stress: float = 0.0) -> float:
	if failed:
		return wait_part(wait_minutes) + lift_wait_part(lift_wait_minutes) + _cfg.unreachable_stress
	return wait_part(wait_minutes) + lift_wait_part(lift_wait_minutes) + long_part(trip_minutes_value) \
			+ crowd_part(crowd) + ride_stress


## Clamps to the 0-100 stress range.
func clamp_stress(value: float) -> float:
	return clampf(value, 0.0, 100.0)


## F3: stress after `elapsed_minutes` at `rate_per_hour` recovery (applied lazily by callers).
func recover(stress: float, rate_per_hour: float, elapsed_minutes: float) -> float:
	return clamp_stress(stress - rate_per_hour * elapsed_minutes / 60.0)


## Tint bucket for a stress value.
func tint(stress: float) -> Tint:
	if stress >= _cfg.tint_angry:
		return Tint.ANGRY
	if stress >= _cfg.tint_uneasy:
		return Tint.UNEASY
	return Tint.CALM
