class_name EventConfig
extends RefCounted
## Numbers from assets/data/events.json (spec m6-events sections 6 and 8). Every event number lives in
## data; `ev()` reads a per-type value. A config built without data is "disabled" (nothing rolls).

const DEFAULT_PATH: String = "res://assets/data/events.json"

var loaded: bool = false
var grace_quarters: int = 4
var event_rate_scale: float = 1.0  ## 0 turns natural rolls off (sandbox, tests).
var major_gap_days: int = 2
var funds_floor: int = -50000
var p_day_max: float = 0.10
var size_free: float = 1200.0
var size_slope: float = 0.18
var size_mult_max: float = 1.5
var ramp_quarters: int = 2
var min_age_days: int = 2
var stress_excluded_min: int = 120
var auto_slow_on_event: bool = true
var auto_slow_to: int = 3
var auto_brigade_min: int = 0
var roll_minute: int = 360
var roll_span: int = 10000
var rolled: Array[String] = []  ## Rolled types in fixed order; the index is the hash `uid`.
var slot_roll: int = 11
var slot_target: int = 12
var slot_response: int = 13
var slot_schedule: int = 14
var slot_capsule: int = 15
var log_capacity: int = 200
var events: Dictionary = {}  ## type -> Dictionary of that block's values
var feed_capacity: int = 50
var snooze_game_hours: int = 24
var resolved_strike_s: float = 3.0
var severity: Dictionary = {}  ## type -> 1..3


static func load_default() -> EventConfig:
	return load_from_file(DEFAULT_PATH)


static func load_from_file(path: String = DEFAULT_PATH) -> EventConfig:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("EventConfig: cannot read %s" % path)
		return EventConfig.new()
	return from_dict(parsed as Dictionary)


static func from_dict(d: Dictionary) -> EventConfig:
	var c := EventConfig.new()
	c.loaded = true
	var g: Dictionary = d.get("global", {}) as Dictionary
	c.grace_quarters = int(g.get("grace_quarters", c.grace_quarters))
	c.event_rate_scale = float(g.get("event_rate_scale", c.event_rate_scale))
	c.major_gap_days = int(g.get("major_gap_days", c.major_gap_days))
	c.funds_floor = int(g.get("funds_floor", c.funds_floor))
	c.p_day_max = float(g.get("p_day_max", c.p_day_max))
	c.size_free = float(g.get("size_free", c.size_free))
	c.size_slope = float(g.get("size_slope", c.size_slope))
	c.size_mult_max = float(g.get("size_mult_max", c.size_mult_max))
	c.ramp_quarters = int(g.get("ramp_quarters", c.ramp_quarters))
	c.min_age_days = int(g.get("min_age_days", c.min_age_days))
	c.stress_excluded_min = int(g.get("stress_excluded_min", c.stress_excluded_min))
	c.auto_slow_on_event = bool(g.get("auto_slow_on_event", c.auto_slow_on_event))
	c.auto_slow_to = int(g.get("auto_slow_to", c.auto_slow_to))
	c.auto_brigade_min = int(g.get("auto_brigade_min", c.auto_brigade_min))
	c.roll_minute = int(g.get("roll_minute", c.roll_minute))
	c.roll_span = int(g.get("roll_span", c.roll_span))
	for t: Variant in g.get("rolled", []):
		c.rolled.append(str(t))
	var slots: Dictionary = g.get("hash_slots", {}) as Dictionary
	c.slot_roll = int(slots.get("roll", c.slot_roll))
	c.slot_target = int(slots.get("target", c.slot_target))
	c.slot_response = int(slots.get("response", c.slot_response))
	c.slot_schedule = int(slots.get("schedule", c.slot_schedule))
	c.slot_capsule = int(slots.get("capsule", c.slot_capsule))
	c.log_capacity = int(g.get("log_capacity", c.log_capacity))
	c.events = (d.get("events", {}) as Dictionary).duplicate(true)
	var f: Dictionary = d.get("feed", {}) as Dictionary
	c.feed_capacity = int(f.get("capacity", c.feed_capacity))
	c.snooze_game_hours = int(f.get("snooze_game_hours", c.snooze_game_hours))
	c.resolved_strike_s = float(f.get("resolved_strike_s", c.resolved_strike_s))
	c.severity = (f.get("severity", {}) as Dictionary).duplicate()
	return c


## Problems that make the data unusable (empty when fine).
func validate() -> Array[String]:
	var out: Array[String] = []
	for t: String in rolled:
		if not events.has(t):
			out.append("rolled type %s has no block" % t)
	if p_day_max < 0.0 or p_day_max > 1.0:
		out.append("p_day_max out of range")
	if roll_span <= 0:
		out.append("roll_span must be positive")
	if feed_capacity < 1 or log_capacity < 1:
		out.append("capacities must be at least 1")
	return out


func has_type(type: String) -> bool:
	return events.has(type)


## One value of an event block (`fallback` when the type or key is missing).
func ev(type: String, key: String, fallback: Variant = 0) -> Variant:
	var block: Dictionary = events.get(type, {}) as Dictionary
	return block.get(key, fallback)


func ev_int(type: String, key: String, fallback: int = 0) -> int:
	return int(ev(type, key, fallback))


func ev_float(type: String, key: String, fallback: float = 0.0) -> float:
	return float(ev(type, key, fallback))


## True when the type is a major event.
func is_major(type: String) -> bool:
	return str(ev(type, "class", "minor")) == "major"


## Feed severity (3 urgent, 2 warning, 1 info) of the type.
func severity_of(type: String) -> int:
	return int(severity.get(type, 2))
