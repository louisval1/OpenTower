class_name LiftConfig
extends RefCounted
## Lift numbers from the "lifts" section of assets/data/simulation.json (spec m3-lifts section 8).
## Times in the data are seconds; steps are `step_seconds` long (12 per game minute by default).

const MODE_NORMAL: String = "normal"
const MODE_UP_PEAK: String = "up_peak"
const MODE_DOWN_PEAK: String = "down_peak"
const MODES: Array[String] = ["normal", "up_peak", "down_peak"]

## One time block of the day that selects a default mode. `from > to` wraps past midnight.
class Block extends RefCounted:
	var id: String = ""
	var day: String = "weekday"  ## "weekday" or "weekend"
	var from_minute: int = 0
	var to_minute: int = 0
	var mode: String = "normal"
	var peak: bool = false  ## counts for lift_wait_peak_avg_s

	## True when the minute of day lies inside the block.
	func contains(minute_of_day: int) -> bool:
		if from_minute <= to_minute:
			return minute_of_day >= from_minute and minute_of_day < to_minute
		return minute_of_day >= from_minute or minute_of_day < to_minute

var loaded: bool = false
var step_seconds: int = 0
var floor_steps: int = 0  ## Derived: steps per floor (rounded up); motion itself uses fixed-point progress.
var door_steps: int = 0
var board_per_step: int = 0  ## Whole boardings per step (legacy step-count data; at least 1 in seconds data).
var alight_per_step: int = 0
## Milli-boardings (and milli-alightings) gained per step, the fixed-point boarding rate: 1000 = one person per
## step, 260 at step_seconds 5 and board_s 19.2. Derived from board_s, or board_per_step * 1000 for legacy data.
var board_milli: int = 0
var alight_milli: int = 0
## Seconds per floor (local), per floor (express shafts; 0 = floor_seconds / speed_mult), to open or close
## the doors, and per boarding or alighting passenger. Data keys floor_s, express_floor_s, door_s, board_s.
var floor_seconds: float = 0.0
var express_floor_seconds: float = 0.0
var door_seconds: float = 0.0
var board_seconds: float = 0.0
var car_capacity: int = 0
var default_depart_wait_s: int = 0
var peak_depart_wait_s: int = 0
var stop_prob: float = 0.0
## Planning only (wait estimate): fraction of the intermediate stops a car really makes per one-way trip. 1.0 = every
## served floor (legacy RT formula); shipping data uses a measured fraction (see design/quick-specs/m3-lifts.md FL1).
## Optional key `wait_stop_frac`, default 1.0.
var wait_stop_frac: float = 1.0
var max_lift_legs: int = 0
var transfer_bias_min: float = 0.0  ## Planner tie-break minutes per lift leg beyond the first (FP1).
var route_alternatives: int = 0
var lift_giveup_minutes: int = 0
var lift_wait_rate: float = 0.0
var ride_rate: float = 0.0
var car_comfort: float = 0.0
var ride_crowd_mult: float = 0.0
var bin_minutes: int = 0
var bins: int = 0
var wait_s: Array[float] = []
var queue_draw_max: int = 0
var blocks: Array[Block] = []
var _missing: Array[String] = []

const _KEYS: Array[String] = ["step_seconds", "car_capacity", "default_depart_wait_s", "peak_depart_wait_s", "stop_prob",
		"max_lift_legs", "route_alternatives", "lift_giveup_minutes", "stress", "overlay", "blocks"]


const _LEGACY: Dictionary = {"floor_s": "floor_steps", "door_s": "door_steps", "board_s": "board_per_step"}


## Reads the motion numbers: seconds keys (floor_s, express_floor_s, door_s, board_s) or, for the old
## calibration, step counts (floor_steps, door_steps, board_per_step, alight_per_step).
func _read_motion(d: Dictionary) -> void:
	var st: float = float(step_seconds)
	if d.has("floor_s"):
		floor_seconds = float(d["floor_s"])
		express_floor_seconds = float(d.get("express_floor_s", 0.0))
		door_seconds = float(d.get("door_s", 0.0))
		board_seconds = float(d.get("board_s", 0.0))
		floor_steps = maxi(1, roundi(floor_seconds / st)) if st > 0.0 else 0
		door_steps = maxi(1, roundi(door_seconds / st)) if st > 0.0 else 0
		board_per_step = maxi(1, floori(st / board_seconds + 0.000001)) if board_seconds > 0.0 else 0
		alight_per_step = board_per_step
		board_milli = maxi(1, roundi(1000.0 * st / board_seconds)) if board_seconds > 0.0 and st > 0.0 else 0
		alight_milli = board_milli
	else:
		floor_steps = int(d.get("floor_steps", 0))
		door_steps = int(d.get("door_steps", 0))
		board_per_step = int(d.get("board_per_step", 0))
		alight_per_step = int(d.get("alight_per_step", 0))
		floor_seconds = float(floor_steps) * st
		door_seconds = float(door_steps) * st
		board_seconds = st / float(board_per_step) if board_per_step > 0 else 0.0
		board_milli = board_per_step * 1000
		alight_milli = alight_per_step * 1000
		express_floor_seconds = 0.0


## Copy of the "lifts" dictionary with the motion keys derived from a "pace" block (screen seconds at the
## default speed times `g` game seconds per real second). Keys absent from the pace block keep the lifts
## value. depart waits round to whole seconds.
static func apply_pace(lifts: Dictionary, pace: Dictionary, g: float) -> Dictionary:
	var out: Dictionary = lifts.duplicate(true)
	if g <= 0.0:
		return out
	var map: Dictionary = {"lift_floor_s": "floor_s", "lift_express_floor_s": "express_floor_s",
			"door_s": "door_s", "board_s": "board_s"}
	for pk: String in map:
		if pace.has(pk):
			out[map[pk]] = float(pace[pk]) * g
	if pace.has("depart_wait_s"):
		out["default_depart_wait_s"] = roundi(float(pace["depart_wait_s"]) * g)
	if pace.has("depart_wait_peak_s"):
		out["peak_depart_wait_s"] = roundi(float(pace["depart_wait_peak_s"]) * g)
	return out


## Builds from the parsed "lifts" dictionary.
static func from_dict(d: Dictionary) -> LiftConfig:
	var c := LiftConfig.new()
	c.loaded = true
	for key: String in _KEYS:
		if not d.has(key):
			c._missing.append("missing key 'lifts.%s'" % key)
	c.step_seconds = int(d.get("step_seconds", 0))
	c._read_motion(d)
	for key2: String in ["floor_s", "door_s", "board_s"]:
		if not d.has(key2) and not d.has(_LEGACY[key2]):
			c._missing.append("missing key 'lifts.%s'" % key2)
	c.car_capacity = int(d.get("car_capacity", 0))
	c.default_depart_wait_s = int(d.get("default_depart_wait_s", 0))
	c.peak_depart_wait_s = int(d.get("peak_depart_wait_s", 0))
	c.stop_prob = float(d.get("stop_prob", 0.0))
	c.wait_stop_frac = clampf(float(d.get("wait_stop_frac", 1.0)), 0.0, 1.0)
	c.max_lift_legs = int(d.get("max_lift_legs", 0))
	c.transfer_bias_min = float(d.get("transfer_bias_min", 0.0))
	c.route_alternatives = int(d.get("route_alternatives", 0))
	c.lift_giveup_minutes = int(d.get("lift_giveup_minutes", 0))
	var st: Dictionary = d.get("stress", {}) as Dictionary
	c.lift_wait_rate = float(st.get("lift_wait_rate", 0.0))
	c.ride_rate = float(st.get("ride_rate", 0.0))
	c.car_comfort = float(st.get("car_comfort", 0.0))
	c.ride_crowd_mult = float(st.get("ride_crowd_mult", 0.0))
	var ov: Dictionary = d.get("overlay", {}) as Dictionary
	c.bin_minutes = int(ov.get("bin_minutes", 0))
	c.bins = int(ov.get("bins", 0))
	c.queue_draw_max = int(ov.get("queue_draw_max", 0))
	for w: Variant in ov.get("wait_s", []):
		c.wait_s.append(float(w))
	for item: Variant in d.get("blocks", []):
		if item is Dictionary:
			var it: Dictionary = item as Dictionary
			var b := Block.new()
			b.id = str(it.get("id", ""))
			b.day = str(it.get("day", "weekday"))
			b.from_minute = int(it.get("from", 0))
			b.to_minute = int(it.get("to", 0))
			b.mode = str(it.get("mode", "normal"))
			b.peak = bool(it.get("peak", false))
			c.blocks.append(b)
	return c


## Problems with the loaded numbers (empty when usable). Blocks must tile each day type exactly.
func validate(minutes_per_day: int) -> Array[String]:
	var out: Array[String] = _missing.duplicate()
	if not out.is_empty():
		return out
	if step_seconds <= 0 or 60 % step_seconds != 0:
		out.append("lifts.step_seconds must divide 60")
	if floor_steps <= 0 or door_steps <= 0 or board_per_step <= 0 or alight_per_step <= 0 or car_capacity <= 0:
		out.append("lifts step counts and car_capacity must be positive")
	if bin_minutes <= 0 or bins <= 0 or wait_s.size() != 3:
		out.append("lifts.overlay needs positive bin_minutes, bins and three wait_s thresholds")
	if out.is_empty():
		for day_type: String in ["weekday", "weekend"]:
			for m: int in range(minutes_per_day):
				var n: int = 0
				for b: Block in blocks:
					if b.day == day_type and b.contains(m):
						n += 1
				if n != 1:
					out.append("lifts.blocks: %s minute %d is covered %d times" % [day_type, m, n])
					break
	for b2: Block in blocks:
		if not MODES.has(b2.mode):
			out.append("lifts.blocks %s has unknown mode %s" % [b2.id, b2.mode])
	return out


## Steps per game minute.
func steps_per_minute() -> int:
	return 60 / step_seconds


## Seconds converted to steps, rounded up.
func seconds_to_steps(seconds: float) -> int:
	return ceili(seconds / float(step_seconds))


## Seconds converted to ticks, rounded to the nearest tick (two-clock pace R2; depart 192 s at 5 s -> 38).
func seconds_to_ticks(seconds: float) -> int:
	return roundi(seconds / float(step_seconds))


## Block that covers a minute of day, or null.
func block_for(minute_of_day: int, weekend: bool) -> Block:
	var day_type: String = "weekend" if weekend else "weekday"
	for b: Block in blocks:
		if b.day == day_type and b.contains(minute_of_day):
			return b
	return null


## Default mode for a minute of day ("normal" when no block covers it).
func mode_for(minute_of_day: int, weekend: bool) -> String:
	var b: Block = block_for(minute_of_day, weekend)
	return b.mode if b != null else MODE_NORMAL


## Seconds per floor of travel.
func floor_s() -> float:
	return floor_seconds


## Seconds to open or close the doors.
func door_s() -> float:
	return door_seconds


const _COPY_KEYS: Array[String] = ["loaded", "step_seconds", "floor_seconds", "express_floor_seconds",
		"door_seconds", "board_seconds", "floor_steps", "door_steps", "board_per_step",
		"alight_per_step", "board_milli", "alight_milli", "car_capacity", "default_depart_wait_s", "peak_depart_wait_s", "stop_prob", "wait_stop_frac",
		"max_lift_legs", "route_alternatives", "lift_giveup_minutes", "lift_wait_rate", "ride_rate",
		"car_comfort", "ride_crowd_mult", "bin_minutes", "bins", "queue_draw_max"]


## Save data (JSON safe) in the same shape `from_dict` reads (the "lifts" section of simulation.json).
func to_dict() -> Dictionary:
	var bl: Array = []
	for b: Block in blocks:
		bl.append({"id": b.id, "day": b.day, "from": b.from_minute, "to": b.to_minute, "mode": b.mode,
				"peak": b.peak})
	var ws: Array = []
	for w: float in wait_s:
		ws.append(w)
	return {"step_seconds": step_seconds, "floor_s": floor_seconds, "express_floor_s": express_floor_seconds,
			"door_s": door_seconds, "board_s": board_seconds, "car_capacity": car_capacity,
			"default_depart_wait_s": default_depart_wait_s, "peak_depart_wait_s": peak_depart_wait_s,
			"stop_prob": stop_prob, "wait_stop_frac": wait_stop_frac, "max_lift_legs": max_lift_legs, "route_alternatives": route_alternatives,
			"lift_giveup_minutes": lift_giveup_minutes,
			"stress": {"lift_wait_rate": lift_wait_rate, "ride_rate": ride_rate, "car_comfort": car_comfort,
					"ride_crowd_mult": ride_crowd_mult},
			"overlay": {"bin_minutes": bin_minutes, "bins": bins, "wait_s": ws, "queue_draw_max": queue_draw_max},
			"blocks": bl}


## Replaces the numbers from `to_dict()` data. False and unchanged when a key is missing or mistyped.
func load_dict(d: Dictionary) -> bool:
	for k: String in _KEYS:
		if not d.has(k):
			return false
	var motion_keys: Array = ["floor_s", "door_s", "board_s"] if d.has("floor_s") \
			else ["floor_steps", "door_steps", "board_per_step", "alight_per_step"]
	if not StateIO.nums(d, motion_keys) or not StateIO.nums(d, ["step_seconds",
			"car_capacity", "default_depart_wait_s", "peak_depart_wait_s", "stop_prob", "max_lift_legs",
			"route_alternatives", "lift_giveup_minutes"]) or not StateIO.has_dict(d, "stress") \
			or not StateIO.has_dict(d, "overlay") or not StateIO.has_arr(d, "blocks"):
		return false
	var st: Dictionary = d["stress"]
	var ov: Dictionary = d["overlay"]
	if not StateIO.nums(st, ["lift_wait_rate", "ride_rate", "car_comfort", "ride_crowd_mult"]) \
			or not StateIO.nums(ov, ["bin_minutes", "bins", "queue_draw_max"]) or not StateIO.has_arr(ov, "wait_s"):
		return false
	for w: Variant in ov["wait_s"]:
		if not StateIO.is_num(w):
			return false
	for item: Variant in d["blocks"]:
		if not (item is Dictionary) or not StateIO.nums(item, ["from", "to"]) \
				or not StateIO.has_str(item, "id") or not StateIO.has_str(item, "day") \
				or not StateIO.has_str(item, "mode") or not StateIO.has_bool(item, "peak"):
			return false
	var c: LiftConfig = LiftConfig.from_dict(d)
	for k: String in _COPY_KEYS:
		set(k, c.get(k))
	wait_s = c.wait_s
	blocks = c.blocks
	_missing = c._missing
	return true
