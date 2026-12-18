class_name SimClock
extends RefCounted
## Game clock. The sim runs in ticks (`ticks_per_minute` per game minute, one lift step each);
## advance() converts real seconds into a capped number of ticks so results never depend on frame
## rate or speed. step() begins the next game minute; `ticks_done` counts the ticks run inside it.

var config: SimConfig
var minute: int = 0  ## Whole game minutes since day 0, 00:00.
var speed: int = 1  ## Starts at config.default_speed (1 when the data has none).
var ticks_per_minute: int = 1  ## Ticks in one game minute (the lift steps per minute; 1 = minute stepping).
var ticks_done: int = 0  ## Ticks run in the current minute, 0..ticks_per_minute (full = minute finished).
var _acc: float = 0.0  ## Fractional ticks not yet run, in [0, 1) after advance().


func _init(p_config: SimConfig) -> void:
	config = p_config
	minute = config.start_minute_of_day
	if config.speeds.has(config.default_speed):
		speed = config.default_speed


## Sets the speed; ignored (returns false) unless it is one of config.speeds.
func set_speed(value: int) -> bool:
	if not config.speeds.has(value):
		return false
	speed = value
	return true


## Game minutes per real second at the current speed (0 when paused).
func minutes_per_real_second() -> float:
	return speed * float(config.minutes_per_day) / config.real_seconds_per_day


## Converts real seconds to whole ticks (at most max_steps_per_frame game minutes of ticks; surplus is
## dropped). The caller then runs that many ticks. With one tick per minute this is whole minutes.
func advance(real_delta: float) -> int:
	if speed == 0 or real_delta <= 0.0:
		return 0
	_acc += real_delta * minutes_per_real_second() * float(ticks_per_minute)
	var steps: int = floori(_acc)
	_acc -= steps
	var cap: int = config.max_steps_per_frame * ticks_per_minute
	if steps > cap:
		steps = cap
	return steps


## Hands `steps` unrun ticks back to the clock (a frame ran out of time budget); they are
## re-issued by later advance() calls. The backlog is bounded by max_steps_per_frame minutes.
func defer_steps(steps: int) -> void:
	_acc = minf(_acc + float(maxi(steps, 0)), float(config.max_steps_per_frame * ticks_per_minute))


## True when the next tick opens a new game minute (no minute in progress).
## Fraction of the next tick already elapsed (0..1), for drawing between ticks.
func sub_fraction() -> float:
	return clampf(_acc, 0.0, 1.0)


func at_minute_start() -> bool:
	return ticks_done == 0 or ticks_done >= ticks_per_minute


## Records one finished tick of the current minute.
func tick_done() -> void:
	ticks_done += 1


## Advances one game minute and resets the tick count. Returns true when the new minute is a quarter boundary.
func step() -> bool:
	minute += 1
	ticks_done = 0
	return is_quarter_boundary(minute)


## True when `m` is minute 0 of a day with day mod days_per_quarter == 0 and day > 0.
func is_quarter_boundary(m: int) -> bool:
	return m > 0 and m % config.minutes_per_day == 0 \
			and (m / config.minutes_per_day) % config.days_per_quarter == 0


## Smooth time for rendering: the minute start plus the ticks run plus the unrun fraction. Monotonic and
## continuous across minute rollover: a finished minute (ticks_done == ticks_per_minute) reads as
## minute + 1 and the next tick's step() lands on that same value, so figures never snap back.
func time_minutes() -> float:
	var tpm: float = float(ticks_per_minute)
	return float(minute) + (float(ticks_done) + minf(_acc, 1.0)) / tpm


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
	# The deferred-step backlog (acc >= 1) is pacing only and is not saved; load_dict requires acc in [0, 1).
	var d: Dictionary = {"minute": minute, "speed": speed, "acc": fposmod(_acc, 1.0) / float(ticks_per_minute)}
	# A finished minute (ticks_done == ticks_per_minute) is saved too: time_minutes() reads it as minute + 1,
	# so dropping it would move the smooth clock back a minute on load and revert people mid-trip.
	if ticks_done != 0:
		d["ticks_done"] = ticks_done
	return d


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
	if d.has("ticks_done") and not _is_num(d["ticks_done"]):
		return false
	var td: int = int(d.get("ticks_done", 0))
	if td < 0 or td > ticks_per_minute:
		return false
	minute = m
	speed = s
	_acc = a * float(ticks_per_minute)
	ticks_done = td
	return true


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
