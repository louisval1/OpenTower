class_name LiftSystem
extends RefCounted
## All lift shafts of a tower: syncs them with the TowerModel, runs the 5-second sub-steps nested
## inside the Simulation's minute step, and is the API the route planner and Person layer use.
##
## Per-minute call order (Simulation does this): sync() -> request_ride() for events due this
## minute -> run_minute(minute) -> drain_events(). Results depend only on the step counter and uids.

enum Level { GREY, GREEN, YELLOW, ORANGE, RED }

var model: TowerModel
var config: SimConfig
var cfg: LiftConfig

## Weekday windows (from, to) minute of day whose boardings count for lift_wait_peak_avg_s; the
## Simulation fills them from PrestigeConfig. Empty counts nothing.
var peak_windows: Array[Vector2i] = []

var _shafts: Dictionary = {}  ## placement uid -> LiftShaft (iterated in ascending uid)
var _events: Array[LiftEvent] = []
var _pending: Dictionary = {}  ## join step -> Array of [person uid, shaft uid, from, to]
var _ride_shaft: Dictionary = {}  ## person uid -> shaft uid (pending, waiting or riding)
var _next_step: int = 0
var _seen_version: int = -1
var _mode_minute: int = -1
## Optional (person uid, base minutes) -> float: a person's give-up limit in minutes (the patience rule).
var giveup_minutes: Callable
var offline: bool = false  ## Power cut: cars frozen, riders stay inside, the planner sees no lift edges.
## Presentation only (not in state_hash / to_dict): car instance id -> {"start": float, "samples": Array[float]} for the
## last minute run. samples[i] = floor position after sub-step i. See car_visual_floor_pos.
var _visual: Dictionary = {}
var closed_floors: Dictionary = {}  ## floor -> true; cars skip these stops (spec m6 edge 6). The ground floor never closes.


func _init(p_model: TowerModel, p_config: SimConfig) -> void:
	model = p_model
	config = p_config
	cfg = p_config.lifts
	model.sky_lobby_every = config.sky_lobby_every
	model.sky_lobby_min_width = config.sky_lobby_min_width
	for b: LiftConfig.Block in cfg.blocks:
		if not model.lift_block_ids.has(b.id):
			model.lift_block_ids.append(b.id)
	sync()


## Replaces the closed-floor set (the Simulation owns it) and re-syncs the stops on the next sync().
func set_offline(value: bool) -> void:
	offline = value


func set_closed_floors(set: Dictionary) -> void:
	closed_floors = set.duplicate()
	_seen_version = -2


# --- sync with the tower ---------------------------------------------------------------

## Picks up tower edits (new, removed or reconfigured shafts). Cheap when nothing changed.
func sync() -> void:
	if not cfg.loaded or _seen_version == model.version:
		return
	_seen_version = model.version
	var live: Dictionary = {}
	for p: TowerModel.Placement in model.placements():
		if model.shaft(p.uid) == null or unusable_reason(p) != "":
			continue  # a lone segment, or an express shaft without a valid stop at an end, is not usable
		live[p.uid] = p
		var sh: LiftShaft = _shafts.get(p.uid, null) as LiftShaft
		if sh != null and (sh.bottom != p.cell.y or sh.top != p.cell.y + p.floors_tall - 1):
			sh.abort_all(_next_step)  # merged or split: the shaft is rebuilt
			_shafts.erase(p.uid)
			_abort_pending_for(p.uid)
			sh = null
		var sdef: FacilityDef = model.catalog.get_def(p.def_id)
		var fs: FacilitySim = FacilitySim.from_def(sdef)
		if sh == null:
			sh = LiftShaft.new(p.uid, p.cell.y, p.floors_tall, float(p.cell.x) + p.width / 2.0, cfg, _events, _release)
			sh.giveup_minutes = _giveup_for
			_shafts[p.uid] = sh
			_mode_minute = -1
		sh.staff_only = sdef != null and sdef.staff_only
		sh.speed_mult = maxf(fs.speed_mult, 0.1)
		if fs.car_capacity > 0:
			sh.car_capacity = fs.car_capacity
		if fs.default_depart_wait_s >= 0:
			sh.default_depart_wait_s = fs.default_depart_wait_s
		var conf: Dictionary = p.config.duplicate(true)
		if not fs.stop_floor_kind.is_empty():
			var valid: Array[int] = []
			for f: Variant in conf.get("stops", []):
				if stop_floor_valid(p, int(f)):
					valid.append(int(f))
			conf["stops"] = valid
		if not closed_floors.is_empty() or sh.stops.size() != p.floors_tall:
			var base: Array = conf["stops"] if conf.has("stops") else range(p.cell.y, p.cell.y + p.floors_tall)
			var open_stops: Array[int] = []
			for f2: Variant in base:
				if int(f2) == 0 or not closed_floors.has(int(f2)):
					open_stops.append(int(f2))
			conf["stops"] = open_stops
		sh.apply_config(conf)
	for uid: int in _sorted_keys(_shafts):
		if not live.has(uid):
			(_shafts[uid] as LiftShaft).abort_all(_next_step)
			_shafts.erase(uid)
			_abort_pending_for(uid)
	_shafts = _sorted_dict(_shafts)


## True when floor `f` may be a stop of shaft placement `p`: every cell of the segment on that floor holds one
## of the shaft type's `stop_floor_kind` structures (any floor when the type has none; spec 3.2).
func stop_floor_valid(p: TowerModel.Placement, f: int) -> bool:
	return model.stop_floor_valid(p, f)


## Why a shaft placement cannot run: "too_short" (under 2 floors or the type's floors_min), "no_stop_at_end"
## (express shaft whose lowest or highest floor is not a valid stop), or "" when usable.
func unusable_reason(p: TowerModel.Placement) -> String:
	var def: FacilityDef = model.catalog.get_def(p.def_id)
	if def == null or not def.is_shaft():
		return "not_a_shaft"
	if p.floors_tall < maxi(2, def.floors_min):
		return "too_short"
	if not stop_floor_valid(p, p.cell.y) or not stop_floor_valid(p, p.cell.y + p.floors_tall - 1):
		return "no_stop_at_end"
	return ""


## Same as unusable_reason for a placement uid ("not_a_shaft" for anything else).
func unusable_reason_of(uid: int) -> String:
	var p: TowerModel.Placement = model.shaft(uid)
	return "not_a_shaft" if p == null else unusable_reason(p)


func _abort_pending_for(shaft_uid: int) -> void:
	for step: int in _pending.keys():
		var rest: Array = []
		for entry: Array in _pending[step] as Array:
			if int(entry[1]) == shaft_uid:
				var ev: LiftEvent = LiftEvent.make(LiftEvent.Kind.ABORTED, int(entry[0]), shaft_uid,
						int(entry[2]), int(entry[3]), _next_step)
				ev.reason = "shaft_removed"
				_events.append(ev)
				_ride_shaft.erase(int(entry[0]))
			else:
				rest.append(entry)
		if rest.is_empty():
			_pending.erase(step)
		else:
			_pending[step] = rest


func _giveup_for(person_uid: int, base_minutes: float) -> float:
	return float(giveup_minutes.call(person_uid, base_minutes)) if giveup_minutes.is_valid() else base_minutes


func _release(person_uid: int) -> void:
	_ride_shaft.erase(person_uid)


# --- public API for Part B ---------------------------------------------------------------

## Asks to ride shaft `shaft_uid` from stop `from_floor` to stop `to_floor`. The person joins the
## hall queue at `join_step` (absolute step = minute*steps_per_minute + k; -1 or a past step = the next step to run; joins
## at the same step are queued in ascending person uid, so call order never matters).
## Returns false (and does nothing) for an unknown shaft, non-stop floors, equal floors, or a
## person who already has a ride. Outcomes arrive through drain_events().
func request_ride(person_uid: int, shaft_uid: int, from_floor: int, to_floor: int, join_step: int = -1) -> bool:
	sync()
	var sh: LiftShaft = _shafts.get(shaft_uid, null) as LiftShaft
	if sh == null or _ride_shaft.has(person_uid) or from_floor == to_floor \
			or not sh.is_stop(from_floor) or not sh.is_stop(to_floor):
		return false
	_ride_shaft[person_uid] = shaft_uid
	join_step = maxi(join_step, _next_step)
	if not _pending.has(join_step):
		_pending[join_step] = []
	(_pending[join_step] as Array).append([person_uid, shaft_uid, from_floor, to_floor])
	return true


## Withdraws a person (removed, or the trip was aborted elsewhere). No event is produced.
func cancel_ride(person_uid: int) -> bool:
	var shaft_uid: int = _ride_shaft.get(person_uid, 0)
	if shaft_uid == 0:
		return false
	_ride_shaft.erase(person_uid)
	for step: int in _pending.keys():
		var arr: Array = _pending[step] as Array
		for i: int in range(arr.size()):
			if int((arr[i] as Array)[0]) == person_uid:
				arr.remove_at(i)
				if arr.is_empty():
					_pending.erase(step)
				return true
	var sh: LiftShaft = _shafts.get(shaft_uid, null) as LiftShaft
	return sh != null and sh.cancel(person_uid)


## True while the person is pending, waiting or riding.
func has_ride(person_uid: int) -> bool:
	return _ride_shaft.has(person_uid)


## Number of people pending, waiting or riding (for conservation checks).
func rides_in_flight() -> int:
	return _ride_shaft.size()


## Returns and clears the events produced since the last call, in processing order.
func drain_events() -> Array[LiftEvent]:
	var out: Array[LiftEvent] = _events.duplicate()
	_events.clear()
	return out


## Shaft by placement uid, or null.
func shaft(uid: int) -> LiftShaft:
	return _shafts.get(uid, null) as LiftShaft


## Usable shaft (2+ floors) whose column covers `cell` (x in cells, y = floor), or null.
func shaft_at(cell: Vector2i) -> LiftShaft:
	var p: TowerModel.Placement = model.shaft_at(cell)
	return null if p == null else shaft(p.uid)


## Shaft uids ascending.
func shaft_uids() -> Array[int]:
	return _sorted_keys(_shafts)


## Next step number that will run.
func next_step() -> int:
	return _next_step


## Moves the step counter to the start of `minute` (tests and save-load).
func seek_minute(minute: int) -> void:
	_next_step = minute * cfg.steps_per_minute()
	_mode_minute = -1


## Runs the 12 sub-steps of one game minute.
func run_minute(minute: int) -> void:
	if not cfg.loaded:
		return
	var spm: int = cfg.steps_per_minute()
	if offline:  # frozen: no car moves; joins due in the dark wait for the first step after power returns
		var resume: int = (minute + 1) * spm
		for k: Variant in _pending.keys():
			if int(k) < resume:
				var moved: Array = _pending[k] as Array
				_pending.erase(k)
				if not _pending.has(resume):
					_pending[resume] = []
				(_pending[resume] as Array).append_array(moved)
		_next_step = maxi(_next_step, resume)
		return
	if _next_step < minute * spm:
		_next_step = minute * spm
	sync()
	for k: int in range(spm):
		step_once()


## Runs exactly one sub-step.
func step_once() -> void:
	sync()
	var spm: int = cfg.steps_per_minute()
	var minute: int = _next_step / spm
	if minute != _mode_minute:
		_mode_minute = minute
		_refresh_modes(minute)
	if _next_step % spm == 0:
		_rotate_visual()
	var due: Array = _pending.get(_next_step, []) as Array
	if not due.is_empty():
		_pending.erase(_next_step)
		due.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
		for entry: Array in due:
			var sh: LiftShaft = _shafts.get(int(entry[1]), null) as LiftShaft
			if sh == null or not sh.join(int(entry[0]), int(entry[2]), int(entry[3]), _next_step):
				var ev: LiftEvent = LiftEvent.make(LiftEvent.Kind.ABORTED, int(entry[0]), int(entry[1]),
						int(entry[2]), int(entry[3]), _next_step)
				ev.reason = "replan"
				_events.append(ev)
				_ride_shaft.erase(int(entry[0]))
	for uid: int in _shafts:
		var s: LiftShaft = _shafts[uid] as LiftShaft
		if s.is_active():
			s.tick(_next_step)
	_record_visual()
	_next_step += 1


## Start of a minute: each car's final position becomes the new start; the sample list is cleared.
func _rotate_visual() -> void:
	var fresh: Dictionary = {}
	for uid: int in _shafts:
		for car: LiftCar in (_shafts[uid] as LiftShaft).cars:
			var old: Dictionary = _visual.get(car.get_instance_id(), {}) as Dictionary
			var samples: Array[float] = []
			var start: float = car_floor_pos(car)
			if old.has("samples") and not (old["samples"] as Array).is_empty():
				start = (old["samples"] as Array)[-1]
			fresh[car.get_instance_id()] = {"start": start, "samples": samples}
	_visual = fresh


func _record_visual() -> void:
	for uid: int in _shafts:
		var sh: LiftShaft = _shafts[uid] as LiftShaft
		for car: LiftCar in sh.cars:
			var rec: Dictionary = _visual.get(car.get_instance_id(), {}) as Dictionary
			if rec.is_empty():
				rec = {"start": car_floor_pos(car), "samples": [] as Array[float]}
				_visual[car.get_instance_id()] = rec
			(rec["samples"] as Array[float]).append(_pos_in(sh, car))


func _refresh_modes(minute: int) -> void:
	var mod: int = minute % config.minutes_per_day
	var weekday: bool = not config.is_weekend(minute / config.minutes_per_day)
	var in_window: bool = false
	if weekday:
		for w: Vector2i in peak_windows:
			if mod >= w.x and mod < w.y:
				in_window = true
	var block: LiftConfig.Block = cfg.block_for(mod, config.is_weekend(minute / config.minutes_per_day))
	for uid: int in _shafts:
		var sh: LiftShaft = _shafts[uid] as LiftShaft
		sh.set_mode(_mode_in(uid, block), in_window)


func _mode_in(uid: int, block: LiftConfig.Block) -> String:
	if block == null:
		return LiftConfig.MODE_NORMAL
	var modes: Dictionary = model.shaft_config(uid).get("modes", {}) as Dictionary
	return str(modes.get(block.id, block.mode))


## Mode a shaft runs in at an absolute minute (per-shaft overrides applied).
func mode_at(shaft_uid: int, minute: int) -> String:
	var block: LiftConfig.Block = cfg.block_for(minute % config.minutes_per_day,
			config.is_weekend(minute / config.minutes_per_day))
	return _mode_in(shaft_uid, block)


## Car a person is riding in, or null.
func rider_car(person_uid: int) -> LiftCar:
	var sh: LiftShaft = shaft(_ride_shaft.get(person_uid, 0))
	if sh == null:
		return null
	for car: LiftCar in sh.cars:
		for r: LiftCar.Rider in car.riders:
			if r.uid == person_uid:
				return car
	return null


## Smooth floor position for drawing. `frac` is the fractional minute (clock.time_minutes() minus its floor).
## Renders ONE MINUTE BEHIND the sim so it never runs ahead: at frac 0 the car is where it stood at the start of the
## last simulated minute, at frac 1 where it stands now (the next minute then continues from there). Falls back to
## car_floor_pos when no samples exist (fresh load, seek). Never touches sim state.
func car_visual_floor_pos(car: LiftCar, frac: float) -> float:
	var rec: Dictionary = _visual.get(car.get_instance_id(), {}) as Dictionary
	if rec.is_empty() or (rec["samples"] as Array).is_empty():
		return car_floor_pos(car)
	return LiftTrack.interpolate(float(rec["start"]), rec["samples"] as Array[float], frac)


## Sub-step samples recorded for the last minute (tests): empty when none.
func visual_samples(car: LiftCar) -> Array[float]:
	var rec: Dictionary = _visual.get(car.get_instance_id(), {}) as Dictionary
	var out: Array[float] = []
	if not rec.is_empty():
		out.append_array(rec["samples"] as Array[float])
	return out


func _pos_in(sh: LiftShaft, car: LiftCar) -> float:
	if car.state == LiftCar.State.MOVING and car.dir != 0:
		return float(car.floor) + car.dir * float(car.timer) / float(sh.floor_ticks())
	return float(car.floor)


## Floor of a car as a float (fractional while moving between floors).
func car_floor_pos(car: LiftCar) -> float:
	if car.state == LiftCar.State.MOVING and car.dir != 0:
		var sh: LiftShaft = null
		for uid: int in _shafts:
			if (_shafts[uid] as LiftShaft).cars.has(car):
				sh = _shafts[uid] as LiftShaft
				break
		var ticks: int = cfg.floor_steps if sh == null else sh.floor_ticks()
		return float(car.floor) + car.dir * float(car.timer) / float(ticks)
	return float(car.floor)


# --- statistics for the overlay and the editor ---------------------------------------------

## People waiting at a stop of a shaft (dir 0 = both buttons).
func queue_length(shaft_uid: int, floor_index: int, dir: int = 0) -> int:
	var sh: LiftShaft = shaft(shaft_uid)
	return 0 if sh == null else sh.queue_length(floor_index, dir)


## Count-weighted mean wait in seconds at a floor over all shafts within the last hour, or -1.0
## when nobody boarded there (FL4).
func floor_avg_wait_s(floor_index: int, minute: int) -> float:
	var sum_steps: int = 0
	var count: int = 0
	for uid: int in _shafts:
		var v: Vector2i = (_shafts[uid] as LiftShaft).window_stats(floor_index, minute)
		sum_steps += v.x
		count += v.y
	if count == 0:
		return -1.0
	return float(sum_steps * cfg.step_seconds) / float(count)


## Mean wait in seconds of all boardings in the overlay window on every floor (-1.0 when none).
func tower_avg_wait_s(minute: int) -> float:
	var sum_steps: int = 0
	var count: int = 0
	for uid: int in _shafts:
		var v: Vector2i = (_shafts[uid] as LiftShaft).window_stats_all(minute)
		sum_steps += v.x
		count += v.y
	if count == 0:
		return -1.0
	return float(sum_steps * cfg.step_seconds) / float(count)


## Overlay colour step for a floor from the wait thresholds in data.
func overlay_level(floor_index: int, minute: int) -> Level:
	var w: float = floor_avg_wait_s(floor_index, minute)
	if w < 0.0:
		return Level.GREY
	if w < cfg.wait_s[0]:
		return Level.GREEN
	if w < cfg.wait_s[1]:
		return Level.YELLOW
	if w < cfg.wait_s[2]:
		return Level.ORANGE
	return Level.RED


## Mean wait in seconds of boardings inside the fixed weekday peak windows this quarter (-1.0 when none).
func lift_wait_peak_avg_s() -> float:
	var steps: int = 0
	var n: int = 0
	for uid: int in _shafts:
		var sh: LiftShaft = _shafts[uid] as LiftShaft
		if sh.staff_only:
			continue
		steps += sh.peak_wait_steps
		n += sh.peak_boardings
	return -1.0 if n == 0 else float(steps * cfg.step_seconds) / float(n)


## Starts a new quarter for the peak statistics.
func reset_quarter_stats() -> void:
	for uid: int in _shafts:
		(_shafts[uid] as LiftShaft).reset_peak_stats()


## Deterministic hash of every shaft (cars, queues, riders) for determinism tests.
func state_hash() -> int:
	var h: int = SimHash.mix32(_next_step)
	for uid: int in _shafts:
		h = (_shafts[uid] as LiftShaft).fold_hash(h)
	return h


func _sorted_keys(d: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for k: Variant in d.keys():
		out.append(int(k))
	out.sort()
	return out


func _sorted_dict(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: int in _sorted_keys(d):
		out[k] = d[k]
	return out


# --- save / load ------------------------------------------------------------------------

## Save data (JSON safe). The tower layout is saved by TowerModel; `peak_windows` is config.
## Events not yet drained are not saved: save between minutes, after the Simulation drained them.
func to_dict() -> Dictionary:
	var shafts: Array = []
	for uid: int in _sorted_keys(_shafts):
		shafts.append((_shafts[uid] as LiftShaft).to_dict())
	var pending: Array = []
	for step: int in _sorted_keys(_pending):
		var rows: Array = []
		for entry: Array in _pending[step] as Array:
			rows.append(entry.duplicate())
		pending.append([step, rows])
	var rides: Array = []
	for u: int in _sorted_keys(_ride_shaft):
		rides.append([u, int(_ride_shaft[u])])
	return {"shafts": shafts, "pending": pending, "rides": rides, "next_step": _next_step,
			"mode_minute": _mode_minute}


## Replaces the shafts and ride bookkeeping, marks the tower version as seen (the shafts were just
## restored, so `sync` must not rebuild them) and forgets undrained events.
## False and unchanged when the data is malformed.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.has_arr(d, "shafts") or not StateIO.has_arr(d, "pending") or not StateIO.has_arr(d, "rides") \
			or not StateIO.nums(d, ["next_step", "mode_minute"]):
		return false
	var scratch: Array[LiftEvent] = []
	var new_shafts: Dictionary = {}
	for row: Variant in d["shafts"]:
		if not (row is Dictionary) or not StateIO.nums(row, ["uid", "bottom", "top", "anchor_x"]):
			return false
		var sd: Dictionary = row
		var sh := LiftShaft.new(int(sd["uid"]), int(sd["bottom"]), int(sd["top"]) - int(sd["bottom"]) + 1,
				float(sd["anchor_x"]), cfg, scratch, Callable())
		if int(sd["top"]) < int(sd["bottom"]) or not sh.load_dict(sd) or new_shafts.has(sh.uid):
			return false
		new_shafts[sh.uid] = sh
	var new_pending: Dictionary = {}
	for row2: Variant in d["pending"]:
		if not (row2 is Array) or (row2 as Array).size() != 2 or not StateIO.is_num(row2[0]) \
				or not (row2[1] is Array):
			return false
		var list: Array = []
		for e: Variant in row2[1]:
			if not StateIO.num_row(e, 4):
				return false
			list.append([int(e[0]), int(e[1]), int(e[2]), int(e[3])])
		new_pending[int(row2[0])] = list
	var new_rides: Dictionary = {}
	for row3: Variant in d["rides"]:
		if not StateIO.num_row(row3, 2):
			return false
		new_rides[int(row3[0])] = int(row3[1])
	for uid: int in new_shafts:
		var sh2: LiftShaft = new_shafts[uid] as LiftShaft
		sh2._events = _events
		sh2._release = _release
		sh2.giveup_minutes = _giveup_for
	_shafts = _sorted_dict(new_shafts)
	_pending = new_pending
	_ride_shaft = new_rides
	_next_step = int(d["next_step"])
	_mode_minute = int(d["mode_minute"])
	_seen_version = model.version
	_events.clear()
	return true
