class_name SimClock
extends RefCounted
## Game clock. Time advances only in whole game minutes (step()); advance() converts real
## seconds into a capped number of minute steps so results never depend on frame rate or speed.

var config: SimConfig
var minute: int = 0  ## Whole game minutes since day 0, 00:00.
var speed: int = 1
var _acc: float = 0.0  ## Fractional game minutes not yet stepped, in [0, 1).


func _init(p_config: SimConfig) -> void:
	config = p_config
	minute = config.start_minute_of_day


## Sets the speed; ignored (returns false) unless it is one of config.speeds.
func set_speed(value: int) -> bool:
	if not config.speeds.has(value):
		return false
	speed = value
	return true


## Game minutes per real second at the current speed (0 when paused).
func minutes_per_real_second() -> float:
	return speed * float(config.minutes_per_day) / config.real_seconds_per_day


## Converts real seconds to whole minute steps (at most max_steps_per_frame; surplus is dropped).
## The caller then calls step() that many times.
func advance(real_delta: float) -> int:
	if speed == 0 or real_delta <= 0.0:
		return 0
	_acc += real_delta * minutes_per_real_second()
	var steps: int = floori(_acc)
	_acc -= steps
	if steps > config.max_steps_per_frame:
		steps = config.max_steps_per_frame
	return steps


## Advances one game minute. Returns true when the new minute is a quarter boundary.
func step() -> bool:
	minute += 1
	return is_quarter_boundary(minute)


## True when `m` is minute 0 of a day with day mod days_per_quarter == 0 and day > 0.
func is_quarter_boundary(m: int) -> bool:
	return m > 0 and m % config.minutes_per_day == 0 \
			and (m / config.minutes_per_day) % config.days_per_quarter == 0


## Smooth time for rendering: whole minutes plus the unstepped fraction.
func time_minutes() -> float:
	return float(minute) + _acc


func day() -> int:
	return minute / config.minutes_per_day


func minute_of_day() -> int:
	return minute % config.minutes_per_day


## Day within the quarter, 0-based.
func day_of_quarter() -> int:
	return day() % config.days_per_quarter


func quarter() -> int:
	return day() / config.days_per_quarter


func is_weekend() -> bool:
	return config.is_weekend(day())


## "Day 3  06:00" style text.
func time_text() -> String:
	var mod: int = minute_of_day()
	return "Day %d  %02d:%02d" % [day(), mod / 60, mod % 60]


## Save state as JSON-safe data: {minute, speed, acc}.
func to_dict() -> Dictionary:
	return {"minute": minute, "speed": speed, "acc": _acc}


## Restores `to_dict()` data. Returns false and changes nothing on malformed data
## (non-numeric fields, negative minute, speed not in config.speeds, acc outside [0, 1)).
func load_dict(d: Dictionary) -> bool:
	for key: String in ["minute", "speed", "acc"]:
		if not _is_num(d.get(key)):
			return false
	var m: int = int(d["minute"])
	var s: int = int(d["speed"])
	var a: float = float(d["acc"])
	if m < 0 or not config.speeds.has(s) or a < 0.0 or a >= 1.0:
		return false
	minute = m
	speed = s
	_acc = a
	return true


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
