class_name LiftShaft
extends RefCounted
## State and car logic of one lift shaft (spec m3-lifts 3.3 and 3.4). Integer state only; ticked in
## 5-second steps by LiftSystem and only while active (a call, a busy car or a wake request).

const UP: int = 1
const DOWN: int = -1
## Each extra car shortens the travel part of the idle wait by about this fraction (fitted: 1/2/4 cars measured 531/511/
## 434 s on the shipping shaft; parked cars cluster, so the gain is far below the 1/N of a cycling shaft).
const IDLE_CAR_SPREAD: float = 0.1

var uid: int = 0
var bottom: int = 0  ## Lowest shaft floor.
var top: int = 0  ## Highest shaft floor.
var anchor_x: float = 0.0
var stops: Array[int] = []
var depart_wait_s: int = 0
var mode: String = LiftConfig.MODE_NORMAL
var speed_mult: float = 1.0  ## Car speed factor of the shaft type (express 3.0, FX1).
var car_capacity: int = 0  ## Riders per car of the shaft type.
var default_depart_wait_s: int = 0
var staff_only: bool = false  ## Service lift: staff only, never feeds the Wait figure.
var peak_block: bool = false  ## Current time block counts as a peak block for statistics.
const _DIRS: Array[int] = [UP, DOWN]  ## shared direction list (avoids a literal allocation per call)
var cars: Array[LiftCar] = []
var up_q: Dictionary = {}  ## floor -> LiftQueue (only non-empty queues exist = hall calls)
var down_q: Dictionary = {}
var wake: bool = false:
	set(v):
		wake = v
		if v:
			quiet = false
## Set by LiftSystem when is_active() was false; cleared by anything that can make the shaft busy (wake, join, load).
## Lets the per-tick loop skip a sleeping shaft in O(1). Never saved, never hashed.
var quiet: bool = false
# counters
var boardings: int = 0
var gave_up: int = 0
var full_skips: int = 0
var wait_steps_total: int = 0
var peak_wait_steps: int = 0
var peak_boardings: int = 0

var _cfg: LiftConfig
var _events: Array[LiftEvent]
var _release: Callable  ## called with a person uid when they leave the shaft's care
var _stop_set: Dictionary = {}
var _waiting: Dictionary = {}  ## uid -> Vector2i(floor, dir)
var _riding: Dictionary = {}  ## uid -> true
var _bins: Dictionary = {}  ## floor -> {bin index -> Vector2i(sum wait steps, count)}


func _init(p_uid: int, p_bottom: int, floors: int, p_anchor_x: float, p_cfg: LiftConfig,
		p_events: Array[LiftEvent], p_release: Callable) -> void:
	uid = p_uid
	bottom = p_bottom
	top = p_bottom + floors - 1
	anchor_x = p_anchor_x
	_cfg = p_cfg
	_events = p_events
	_release = p_release
	depart_wait_s = p_cfg.default_depart_wait_s
	default_depart_wait_s = p_cfg.default_depart_wait_s
	car_capacity = p_cfg.car_capacity
	for f: int in range(bottom, top + 1):
		stops.append(f)
		_stop_set[f] = true


# --- configuration ---------------------------------------------------------------------

## Applies a model config ({cars, stops, depart_wait_s}); reconciles cars, queues and riders.
func apply_config(config: Dictionary) -> void:
	depart_wait_s = int(config.get("depart_wait_s", default_depart_wait_s))
	var new_stops: Array[int] = []
	for f: Variant in config.get("stops", stops):
		new_stops.append(int(f))
	new_stops.sort()
	if new_stops != stops and not new_stops.is_empty():
		stops = new_stops
		_stop_set.clear()
		for f2: int in stops:
			_stop_set[f2] = true
		_drop_removed_stops()
	_set_car_count(int(config.get("cars", 1)))
	wake = true


func _drop_removed_stops() -> void:
	for dir: int in [UP, DOWN]:
		var qd: Dictionary = _queues(dir)
		for f: int in _sorted(qd.keys()):
			if _stop_set.has(f):
				continue
			var q: LiftQueue = qd[f] as LiftQueue
			for e: LiftQueue.Entry in q.live_entries():
				_abort(e.uid, f, e.dest, "replan")
			qd.erase(f)
	for car: LiftCar in cars:
		if car.target >= 0 and not _stop_set.has(car.target):
			car.target = -1
			car.nonstop = false
		for r: LiftCar.Rider in car.riders:
			if not _stop_set.has(r.dest):
				r.dest = _redirect(r.dest, car.dir if car.dir != 0 else signi(r.dest - car.floor))


func _redirect(dest: int, dir: int) -> int:
	if dir > 0:
		for s: int in stops:
			if s > dest:
				return s
	else:
		for i: int in range(stops.size() - 1, -1, -1):
			if stops[i] < dest:
				return stops[i]
	var best: int = stops[0]
	for s2: int in stops:
		if absi(s2 - dest) < absi(best - dest):
			best = s2
	return best


func _set_car_count(n: int) -> void:
	var living: Array[LiftCar] = []
	for c: LiftCar in cars:
		if not c.retiring:
			living.append(c)
	while living.size() < n:
		var revive: LiftCar = null
		for c2: LiftCar in cars:
			if c2.retiring:
				revive = c2
				break
		if revive != null:
			revive.retiring = false
			living.append(revive)
			continue
		var car := LiftCar.new()
		car.idx = _free_index()
		car.floor = stops[0]
		cars.append(car)
		cars.sort_custom(func(a: LiftCar, b: LiftCar) -> bool: return a.idx < b.idx)
		living.append(car)
	while living.size() > n:
		var victim: LiftCar = living[0]
		for c3: LiftCar in living:
			if c3.idx > victim.idx:
				victim = c3
		living.erase(victim)
		victim.retiring = true
		victim.target = -1
		victim.nonstop = false
	_remove_done_cars()


func _free_index() -> int:
	var i: int = 0
	while true:
		var taken: bool = false
		for c: LiftCar in cars:
			if c.idx == i:
				taken = true
		if not taken:
			return i
		i += 1
	return i


func _remove_done_cars() -> void:
	for i: int in range(cars.size() - 1, -1, -1):
		var c: LiftCar = cars[i]
		if c.retiring and c.riders.is_empty() and c.state == LiftCar.State.IDLE:
			cars.remove_at(i)


## Sets the mode for the current block; wakes the shaft when it changes.
func set_mode(new_mode: String, is_peak: bool) -> void:
	if new_mode != mode:
		mode = new_mode
		wake = true
	peak_block = is_peak


# --- people ----------------------------------------------------------------------------

## Joins the hall queue at `from_floor` for `to_floor`. False when either is not a stop or equal.
func join(person_uid: int, from_floor: int, to_floor: int, step: int) -> bool:
	if from_floor == to_floor or not _stop_set.has(from_floor) or not _stop_set.has(to_floor):
		return false
	var dir: int = UP if to_floor > from_floor else DOWN
	var qd: Dictionary = _queues(dir)
	if not qd.has(from_floor):
		qd[from_floor] = LiftQueue.new()
	(qd[from_floor] as LiftQueue).push(person_uid, to_floor, step)
	_waiting[person_uid] = Vector2i(from_floor, dir)
	wake = true
	return true


## Removes a person silently (no event). True when found.
func cancel(person_uid: int) -> bool:
	if _waiting.has(person_uid):
		var w: Vector2i = _waiting[person_uid] as Vector2i
		var qd: Dictionary = _queues(w.y)
		var q: LiftQueue = qd.get(w.x, null) as LiftQueue
		if q != null:
			q.remove(person_uid)
			if q.is_empty():
				qd.erase(w.x)
		_waiting.erase(person_uid)
		return true
	if _riding.has(person_uid):
		for car: LiftCar in cars:
			for i: int in range(car.riders.size()):
				if car.riders[i].uid == person_uid:
					car.riders.remove_at(i)
					_riding.erase(person_uid)
					return true
	return false


## Aborts everybody (shaft bulldozed): one ABORTED event each.
func abort_all(step: int) -> void:
	for dir: int in [UP, DOWN]:
		var qd: Dictionary = _queues(dir)
		for f: int in _sorted(qd.keys()):
			for e: LiftQueue.Entry in (qd[f] as LiftQueue).live_entries():
				_abort(e.uid, f, e.dest, "shaft_removed", step)
		qd.clear()
	for car: LiftCar in cars:
		for r: LiftCar.Rider in car.riders:
			_abort(r.uid, car.floor, r.requested, "shaft_removed", step)
		car.riders.clear()


func _abort(person_uid: int, floor_index: int, dest: int, reason: String, step: int = 0) -> void:
	var ev: LiftEvent = LiftEvent.make(LiftEvent.Kind.ABORTED, person_uid, uid, floor_index, dest, step)
	ev.reason = reason
	_events.append(ev)
	_waiting.erase(person_uid)
	_riding.erase(person_uid)
	_release.call(person_uid)


# --- queries ---------------------------------------------------------------------------

## People waiting at a floor (dir 0 = both buttons).
func queue_length(floor_index: int, dir: int = 0) -> int:
	var n: int = 0
	if dir >= 0 and up_q.has(floor_index):
		n += (up_q[floor_index] as LiftQueue).size()
	if dir <= 0 and down_q.has(floor_index):
		n += (down_q[floor_index] as LiftQueue).size()
	return n


## True when a hall call exists (exactly while the queue is non-empty).
func has_call(floor_index: int, dir: int) -> bool:
	return _queues(dir).has(floor_index)


## True when the floor is a stop.
func is_stop(floor_index: int) -> bool:
	return _stop_set.has(floor_index)


## Everybody currently waiting or riding in this shaft.
func people_count() -> int:
	return _waiting.size() + _riding.size()


## Car by stable index, or null.
func car(idx: int) -> LiftCar:
	for c: LiftCar in cars:
		if c.idx == idx:
			return c
	return null


## True when the shaft needs ticking.
func is_active() -> bool:
	if wake or not up_q.is_empty() or not down_q.is_empty():
		return true
	for c: LiftCar in cars:
		if c.state != LiftCar.State.IDLE and not _parked(c):
			return true
		if c.retiring:
			return true
	return false


## Expected stops a car makes per one-way trip: both terminals plus `wait_stop_frac` of the intermediate stops.
func expected_stops_per_leg() -> float:
	var inner: int = maxi(stops.size() - 2, 0)
	return minf(1.0 + _cfg.wait_stop_frac * inner, float(maxi(stops.size() - 1, 1)))


## Planning round trip in seconds (FL1): 2*H*floor_s + 2*K*t_stop, K = expected_stops_per_leg() (a car stops only
## where someone calls or rides, not at every served floor). K = S-1 when wait_stop_frac is 1 (legacy formula).
func round_trip_s() -> float:
	var h: int = stops[stops.size() - 1] - stops[0]
	return 2.0 * h * floor_s() + 2.0 * expected_stops_per_leg() * _t_stop_s()


## Planning mean wait at a stop in seconds (FL1): RT / (2N), capped by the idle-lift wait. RT/(2N) is the wait of a
## shaft whose cars cycle without a break; a car with no calls parks, and a caller then waits only for the nearest
## car: a uniform car-to-caller distance averages H/3 floors, plus one door cycle.
## Measured on the shipping 20-stop shaft at midday (60 calls, 1/2/4 cars): 531/511/434 s wait plus a 625 s one-floor
## ride against RT/(2N) of 3939/1970/985 s; the capped estimate is 571/530/466 s (BUG-6.1).
func w_est_s() -> float:
	var n: int = maxi(_living_cars(), 1)
	var h: int = stops[stops.size() - 1] - stops[0]
	var idle_s: float = h * floor_s() / 3.0 / (1.0 + IDLE_CAR_SPREAD * (n - 1)) + _cfg.door_s()
	return minf(round_trip_s() / (2.0 * n), idle_s)


## Planning ride time between two stops in seconds (FL1): travel, intermediate stops, plus one door open/close cycle
## for the boarding itself (a one-floor ride measured 625 s against 72 s of pure travel, BUG-6.1; the departure dwell
## is left out so the estimate stays under the lunch trip limit for high offices).
func r_est_s(a: int, b: int) -> float:
	var lo: int = mini(a, b)
	var hi: int = maxi(a, b)
	var mid: int = 0
	for s: int in stops:
		if s > lo and s < hi:
			mid += 1
	return absi(a - b) * floor_s() + 2.0 * _cfg.door_s() + mid * _t_stop_s() * _cfg.stop_prob


## Seconds one floor of travel takes in this shaft type (express: express_floor_s, else floor_s / speed_mult).
func floor_s() -> float:
	if speed_mult > 1.0 and _cfg.express_floor_seconds > 0.0:
		return _cfg.express_floor_seconds
	return _cfg.floor_s() / speed_mult


## Milli-floors a moving car gains per tick (integer, so motion is deterministic): 400 local, 1250 express.
func progress_per_tick() -> int:
	return maxi(1, roundi(1000.0 * float(_cfg.step_seconds) / floor_s()))


func _t_stop_s() -> float:
	return 2.0 * _cfg.door_s() + depart_wait_s


## Cars that are not being retired.
func living_cars() -> int:
	return _living_cars()


func _living_cars() -> int:
	var n: int = 0
	for c: LiftCar in cars:
		if not c.retiring:
			n += 1
	return n


## Mean wait in seconds of boardings at a floor within the overlay window, as {sum_steps, count}.
func window_stats(floor_index: int, minute: int) -> Vector2i:
	var by_bin: Dictionary = _bins.get(floor_index, {}) as Dictionary
	var cur: int = minute / _cfg.bin_minutes
	var out := Vector2i.ZERO
	for b: int in by_bin:
		if b > cur - _cfg.bins and b <= cur:
			out += by_bin[b] as Vector2i
	return out


## window_stats summed over every floor of this shaft.
func window_stats_all(minute: int) -> Vector2i:
	var out := Vector2i.ZERO
	for f: int in _bins:
		out += window_stats(f, minute)
	return out


## Resets the peak-block statistics (called at quarter end).
func reset_peak_stats() -> void:
	peak_wait_steps = 0
	peak_boardings = 0


## Folds the shaft state into a running hash.
func fold_hash(h: int) -> int:
	h = SimHash.combine(h, uid)
	for c: LiftCar in cars:
		h = SimHash.combine(h, c.idx * 1000 + c.floor + 500)
		h = SimHash.combine(h, c.state * 100 + (c.dir + 1) * 10 + c.timer + c.progress)
		h = SimHash.combine(h, c.dwell + c.target * 7)
		if c.board_progress != 0:  # always 0 for whole-person-per-step data, so legacy hashes stay put
			h = SimHash.combine(h, c.board_progress)
		for r: LiftCar.Rider in c.riders:
			h = SimHash.combine(h, r.uid * 64 + r.dest)
	for dir: int in [UP, DOWN]:
		var qd: Dictionary = _queues(dir)
		for f: int in _sorted(qd.keys()):
			h = SimHash.combine(h, f * 4 + dir + 2)
			for e: LiftQueue.Entry in (qd[f] as LiftQueue).live_entries():
				h = SimHash.combine(h, e.uid)
	return h


# --- stepping --------------------------------------------------------------------------

## Runs one 5-second step: give-ups, dispatch, then every car in index order.
func tick(step: int) -> void:
	if not up_q.is_empty() or not down_q.is_empty():
		_expire(step)
		_dispatch()
	for car: LiftCar in cars:  # _tick_car never adds or removes cars (only _remove_done_cars below does)
		_tick_car(car, step)
	wake = false
	_remove_done_cars()


func _expire(step: int) -> void:
	var limit: int = _cfg.lift_giveup_minutes * _cfg.steps_per_minute()
	if not _any_expired(up_q, step, limit) and not _any_expired(down_q, step, limit):
		return  # nothing has waited past the give-up limit: skip the sorted pass below
	for dir: int in _DIRS:
		var qd: Dictionary = _queues(dir)
		for f: int in _sorted(qd.keys()):
			var q: LiftQueue = qd[f] as LiftQueue
			var e: LiftQueue.Entry = q.front()
			while e != null and step - e.join_step > limit:
				q.pop()
				gave_up += 1
				_waiting.erase(e.uid)
				_events.append(LiftEvent.make(LiftEvent.Kind.GAVE_UP, e.uid, uid, f, e.dest, step))
				_release.call(e.uid)
				e = q.front()
			if q.is_empty():
				qd.erase(f)


## True when a queue in `qd` is empty or its front entry has waited longer than `limit` steps (allocation free).
func _any_expired(qd: Dictionary, step: int, limit: int) -> bool:
	for f: int in qd:
		var e: LiftQueue.Entry = (qd[f] as LiftQueue).front()
		if e == null or step - e.join_step > limit:  # an empty queue is purged by the full pass
			return true
	return false


# Dispatch -----------------------------------------------------------------------------

func _dispatch() -> void:
	var free_car: bool = false
	for c0: LiftCar in cars:
		if c0.state == LiftCar.State.IDLE and c0.target < 0 and not c0.retiring:
			free_car = true
			break
	if not free_car:
		return  # no car can take a hall call this step, so no assignment can happen
	var floors: Array[int] = []
	for f: Variant in up_q.keys():
		floors.append(int(f))
	for f2: Variant in down_q.keys():
		if not floors.has(int(f2)):
			floors.append(int(f2))
	floors.sort()
	for f3: int in floors:
		for dir: int in _DIRS:
			if not _queues(dir).has(f3) or _committed(f3, dir, null):
				continue
			var best: LiftCar = null
			for c: LiftCar in cars:
				if c.state != LiftCar.State.IDLE or c.target >= 0 or c.retiring:
					continue
				var m: String = _car_mode(c)
				if m == LiftConfig.MODE_UP_PEAK or (m == LiftConfig.MODE_DOWN_PEAK and dir == UP):
					continue
				if best == null or absi(c.floor - f3) < absi(best.floor - f3):
					best = c
			if best != null:
				_assign(best, f3, dir)


func _assign(car: LiftCar, f: int, dir: int) -> void:
	car.nonstop = _car_mode(car) != LiftConfig.MODE_NORMAL
	car.target = f
	car.target_dir = dir
	if car.nonstop:
		var highest: int = f
		for cf: Variant in down_q.keys():
			if int(cf) > highest and not _committed(int(cf), DOWN, car):
				highest = int(cf)
		car.target = highest


func _committed(f: int, dir: int, exclude: LiftCar) -> bool:
	for c: LiftCar in cars:
		if c == exclude or c.retiring or c.riders.size() >= car_capacity:
			continue
		if c.target >= 0 and c.target_dir == dir and ((dir < 0 and f <= c.target) or (dir > 0 and f >= c.target)):
			return true
		if c.state == LiftCar.State.IDLE or c.nonstop:
			continue
		if c.dir != dir:
			continue
		if c.floor == f and (c.state == LiftCar.State.DOORS_OPENING or c.state == LiftCar.State.LOADING):
			return true
		if (f - c.floor) * dir > 0:
			return true
	return false


# Car state machine --------------------------------------------------------------------

func _tick_car(car: LiftCar, step: int) -> void:
	match car.state:
		LiftCar.State.IDLE:
			_tick_idle(car)
		LiftCar.State.MOVING:
			car.progress += progress_per_tick()
			while car.progress >= 1000 and car.state == LiftCar.State.MOVING:
				car.progress -= 1000
				car.floor += car.dir
				_arrive(car)
			if car.state != LiftCar.State.MOVING:
				car.progress = 0
		LiftCar.State.DOORS_OPENING:
			car.timer += 1
			if car.timer >= _cfg.door_steps:
				car.state = LiftCar.State.LOADING
				car.timer = 0
				car.dwell = 0
				car.board_progress = 0
		LiftCar.State.LOADING:
			_tick_loading(car, step)
		LiftCar.State.DOORS_CLOSING:
			car.timer += 1
			if car.timer >= _cfg.door_steps:
				car.timer = 0
				_after_close(car)


func _tick_idle(car: LiftCar) -> void:
	if car.retiring:
		return
	if car.target >= 0:
		if car.floor == car.target:
			_open_doors(car, car.target_dir)
		else:
			_start_move(car, signi(car.target - car.floor))
		return
	var home: int = _home(car)
	if home < 0:
		return
	if car.floor == home:
		_open_doors(car, UP if _car_mode(car) == LiftConfig.MODE_UP_PEAK else DOWN)
	else:
		car.target = home
		car.target_dir = UP if _car_mode(car) == LiftConfig.MODE_UP_PEAK else DOWN
		car.nonstop = true
		_start_move(car, signi(home - car.floor))


func _start_move(car: LiftCar, dir: int) -> void:
	car.dir = dir
	car.state = LiftCar.State.MOVING
	car.timer = 0
	car.progress = 0


func _open_doors(car: LiftCar, dir: int) -> void:
	if car.riders.is_empty() and dir != 0:
		car.dir = dir
	car.state = LiftCar.State.DOORS_OPENING
	car.timer = 0
	car.dwell = 0
	if car.target == car.floor:
		car.target = -1
	car.nonstop = false


func _arrive(car: LiftCar) -> void:
	var f: int = car.floor
	var stop_here: bool = false
	if _stop_set.has(f):
		if car.target == f:
			stop_here = true
		elif not car.nonstop:
			for r: LiftCar.Rider in car.riders:
				if r.dest == f:
					stop_here = true
					break
			if not stop_here and not car.retiring and _boards_dir(car, car.dir):
				if _queues(car.dir).has(f):
					if car.riders.size() < car_capacity:
						stop_here = true
					else:
						full_skips += 1
				elif not _work_beyond(car, f, car.dir) and car.riders.is_empty() \
						and _boards_dir(car, -car.dir) and _queues(-car.dir).has(f):
					stop_here = true
	if stop_here:
		if car.target == f:
			_open_doors(car, car.target_dir)
		else:
			var nd: int = car.dir
			if car.riders.is_empty() and not _queues(car.dir).has(f) and _queues(-car.dir).has(f):
				nd = -car.dir
			_open_doors(car, nd)
		return
	if _work_beyond(car, f, car.dir):
		return
	if _work_beyond(car, f, -car.dir):
		car.dir = -car.dir
		return
	car.state = LiftCar.State.IDLE
	car.dir = 0
	car.nonstop = false
	car.target = -1


func _tick_loading(car: LiftCar, step: int) -> void:
	var f: int = car.floor
	var alighted: int = 0
	var i: int = 0
	# Fixed-point boarding: each tick adds board_milli; every 1000 lets one person board (alight_milli: leave).
	car.board_progress += _cfg.board_milli
	var board_cap: int = car.board_progress / 1000
	var alight_cap: int = (car.board_progress * _cfg.alight_milli / maxi(_cfg.board_milli, 1)) / 1000
	while i < car.riders.size() and alighted < alight_cap:
		var r: LiftCar.Rider = car.riders[i]
		if r.dest == f:
			car.riders.remove_at(i)
			alighted += 1
			var ev: LiftEvent = LiftEvent.make(LiftEvent.Kind.ALIGHTED, r.uid, uid, f, r.requested, step)
			ev.ride_steps = step - r.board_step
			_events.append(ev)
			_riding.erase(r.uid)
			_release.call(r.uid)
		else:
			i += 1
	for r2: LiftCar.Rider in car.riders:
		if r2.dest == f:
			car.board_progress -= alighted * 1000 * _cfg.board_milli / maxi(_cfg.alight_milli, 1)
			car.board_progress = maxi(car.board_progress, 0)
			return  # still alighting
	var mode_c: String = _car_mode(car)
	var boarded: int = 0
	var queued: bool = false
	if not car.retiring:
		if car.riders.is_empty() and mode_c == LiftConfig.MODE_NORMAL and not _queues(car.dir).has(f) \
				and _queues(-car.dir).has(f):
			car.dir = -car.dir
		var qd: Dictionary = _queues(car.dir)
		var q: LiftQueue = qd.get(f, null) as LiftQueue
		queued = q != null
		while q != null and boarded < board_cap and car.riders.size() < car_capacity:
			var e: LiftQueue.Entry = q.pop()
			if e == null:
				break
			boarded += 1
			_board(car, e, f, step)
			if q.is_empty():
				qd.erase(f)
				q = null
	if board_cap > 0 and boarded < board_cap:
		car.board_progress = 0  # nobody (or no room) left to take the unused credit
	elif board_cap == 0 and not queued:
		car.board_progress = 0
	else:
		car.board_progress -= boarded * 1000
	if boarded > 0:
		car.dwell = 0
	else:
		car.dwell += 1
	var more: bool = not car.retiring and _queues(car.dir).has(f)
	if car.riders.size() >= car_capacity:
		if more:
			full_skips += 1
		_close(car)
	elif car.riders.is_empty() and not more:
		if _home(car) == f and not car.retiring and not _work_beyond(car, f, car.dir):
			car.dwell = 0  # parked with doors open
		else:
			_close(car)
	else:
		var home_wait: bool = _home(car) == f
		var wait: int = _cfg.seconds_to_ticks(_cfg.peak_depart_wait_s if home_wait else depart_wait_s)
		if boarded == 0 and car.dwell >= wait:
			_close(car)


func _board(car: LiftCar, e: LiftQueue.Entry, f: int, step: int) -> void:
	var r := LiftCar.Rider.new()
	r.uid = e.uid
	r.dest = e.dest
	r.requested = e.dest
	r.board_step = step
	car.riders.append(r)
	_waiting.erase(e.uid)
	_riding[e.uid] = true
	var wait: int = step - e.join_step
	boardings += 1
	wait_steps_total += wait
	if peak_block:
		peak_wait_steps += wait
		peak_boardings += 1
	var bin_idx: int = (step / _cfg.steps_per_minute()) / _cfg.bin_minutes
	var by_bin: Dictionary = _bins.get(f, {}) as Dictionary
	by_bin[bin_idx] = (by_bin.get(bin_idx, Vector2i.ZERO) as Vector2i) + Vector2i(wait, 1)
	for old: int in by_bin.keys():
		if old <= bin_idx - _cfg.bins:
			by_bin.erase(old)
	_bins[f] = by_bin
	var ev: LiftEvent = LiftEvent.make(LiftEvent.Kind.BOARDED, e.uid, uid, f, e.dest, step)
	ev.wait_steps = wait
	ev.load = car.riders.size()
	_events.append(ev)


func _close(car: LiftCar) -> void:
	car.state = LiftCar.State.DOORS_CLOSING
	car.timer = 0


func _after_close(car: LiftCar) -> void:
	var d: int = 0 if (car.retiring and car.riders.is_empty()) else _choose_dir(car)
	if d != 0:
		_start_move(car, d)
	else:
		car.state = LiftCar.State.IDLE
		if car.riders.is_empty():
			car.dir = 0


func _choose_dir(car: LiftCar) -> int:
	var f: int = car.floor
	if not car.riders.is_empty():
		var d: int = car.dir if car.dir != 0 else signi(car.riders[0].dest - f)
		for r: LiftCar.Rider in car.riders:
			if (r.dest - f) * d > 0:
				return d
		return -d
	var m: String = _car_mode(car)
	if m == LiftConfig.MODE_NORMAL:
		if car.dir != 0 and _work_beyond(car, f, car.dir):
			return car.dir
		return 0
	if m == LiftConfig.MODE_DOWN_PEAK and car.dir == DOWN:
		for cf: Variant in down_q.keys():
			if int(cf) < f:
				return DOWN
	var t: int = stops[0]
	if m == LiftConfig.MODE_DOWN_PEAK:
		var highest: int = -1
		for cf3: Variant in down_q.keys():
			if int(cf3) > highest and not _committed(int(cf3), DOWN, car):
				highest = int(cf3)
		t = highest if highest >= 0 else stops[stops.size() - 1]
	if t == f:
		return 0
	car.target = t
	car.target_dir = UP if m == LiftConfig.MODE_UP_PEAK else DOWN
	car.nonstop = true
	return signi(t - f)


# Helpers ------------------------------------------------------------------------------

func _queues(dir: int) -> Dictionary:
	return up_q if dir > 0 else down_q


func _car_mode(car: LiftCar) -> String:
	if cars.size() < 2 or car.idx == 0:
		return LiftConfig.MODE_NORMAL
	return mode


## Floor a peak-mode non-sweeper parks at (-1 for normal cars).
func _home(car: LiftCar) -> int:
	match _car_mode(car):
		LiftConfig.MODE_UP_PEAK:
			return stops[0]
		LiftConfig.MODE_DOWN_PEAK:
			return stops[stops.size() - 1]
	return -1


func _parked(car: LiftCar) -> bool:
	return car.state == LiftCar.State.LOADING and car.riders.is_empty() and not car.retiring \
			and _home(car) == car.floor


## True when a car in its mode may board people travelling `dir`.
func _boards_dir(car: LiftCar, dir: int) -> bool:
	if dir == 0 or car.nonstop:
		return false
	match _car_mode(car):
		LiftConfig.MODE_UP_PEAK:
			return dir == UP
		LiftConfig.MODE_DOWN_PEAK:
			return dir == DOWN
	return true


## True when something this car cares about lies strictly beyond floor `f` in direction `dir`.
func _work_beyond(car: LiftCar, f: int, dir: int) -> bool:
	if dir == 0:
		return false
	for r: LiftCar.Rider in car.riders:
		if (r.dest - f) * dir > 0:
			return true
	if car.target >= 0 and (car.target - f) * dir > 0:
		return true
	if car.retiring or car.nonstop:
		return false
	var m: String = _car_mode(car)
	if m == LiftConfig.MODE_UP_PEAK:
		return false
	if m == LiftConfig.MODE_DOWN_PEAK and dir != DOWN:
		return false
	if m != LiftConfig.MODE_DOWN_PEAK:
		for cu: int in up_q:
			if (cu - f) * dir > 0:
				return true
	for cd: int in down_q:
		if (cd - f) * dir > 0:
			return true
	return false


func _sorted(keys: Array) -> Array[int]:
	var out: Array[int] = []
	for k: Variant in keys:
		out.append(int(k))
	out.sort()
	return out


# --- save / load ------------------------------------------------------------------------

const _SAVE_INTS: Array = ["uid", "bottom", "top", "depart_wait_s", "boardings", "gave_up", "full_skips",
		"wait_steps_total", "peak_wait_steps", "peak_boardings"]


func _queues_to_rows(qd: Dictionary) -> Array:
	var rows: Array = []
	for f: int in _sorted(qd.keys()):
		rows.append([f, (qd[f] as LiftQueue).to_dict()])
	return rows


## Parses [[floor, queue_dict], ...]; null when malformed.
func _queues_from_rows(rows: Variant) -> Variant:
	if not (rows is Array):
		return null
	var out: Dictionary = {}
	for row: Variant in rows:
		if not (row is Array) or (row as Array).size() != 2 or not StateIO.is_num(row[0]) \
				or not (row[1] is Dictionary):
			return null
		var q := LiftQueue.new()
		if not q.load_dict(row[1] as Dictionary) or out.has(int(row[0])):
			return null
		out[int(row[0])] = q
	return out


## Save data (JSON safe, canonical key order). Config reference, event sink and release callback are
## wired by the owner and not saved.
func to_dict() -> Dictionary:
	var cs: Array = []
	for c: LiftCar in cars:
		cs.append(c.to_dict())
	var waiting: Array = []
	for u: int in _sorted(_waiting.keys()):
		var w: Vector2i = _waiting[u] as Vector2i
		waiting.append([u, w.x, w.y])
	var bins: Array = []
	for f: int in _sorted(_bins.keys()):
		var by_bin: Dictionary = _bins[f] as Dictionary
		var brow: Array = []
		for b: int in _sorted(by_bin.keys()):
			var v: Vector2i = by_bin[b] as Vector2i
			brow.append([b, v.x, v.y])
		bins.append([f, brow])
	return {"uid": uid, "bottom": bottom, "top": top, "anchor_x": anchor_x, "stops": stops.duplicate(),
			"depart_wait_s": depart_wait_s, "mode": mode, "staff_only": staff_only, "peak_block": peak_block,
			"wake": wake, "boardings": boardings, "gave_up": gave_up, "full_skips": full_skips,
			"wait_steps_total": wait_steps_total, "peak_wait_steps": peak_wait_steps,
			"peak_boardings": peak_boardings, "cars": cs, "up_q": _queues_to_rows(up_q),
			"down_q": _queues_to_rows(down_q), "waiting": waiting, "riding": _sorted(_riding.keys()),
			"bins": bins}


## Replaces this shaft's state and rebuilds the stop set, waiting/riding indices and bins.
## False and unchanged when the data is malformed.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, _SAVE_INTS + ["anchor_x"]) or not StateIO.has_arr(d, "stops") \
			or not StateIO.has_str(d, "mode") or not LiftConfig.MODES.has(String(d["mode"])):
		return false
	for k: String in ["staff_only", "peak_block", "wake"]:
		if not StateIO.has_bool(d, k):
			return false
	for k2: String in ["cars", "waiting", "riding", "bins"]:
		if not StateIO.has_arr(d, k2):
			return false
	if int(d["top"]) < int(d["bottom"]):
		return false
	var new_stops: Array[int] = []
	for s: Variant in d["stops"]:
		if not StateIO.is_num(s):
			return false
		new_stops.append(int(s))
	if new_stops.is_empty():
		return false
	var new_cars: Array[LiftCar] = []
	for row: Variant in d["cars"]:
		var c := LiftCar.new()
		if not (row is Dictionary) or not c.load_dict(row as Dictionary):
			return false
		new_cars.append(c)
	var new_up: Variant = _queues_from_rows(d["up_q"] if d.has("up_q") else null)
	var new_down: Variant = _queues_from_rows(d["down_q"] if d.has("down_q") else null)
	if new_up == null or new_down == null:
		return false
	var new_waiting: Dictionary = {}
	for row2: Variant in d["waiting"]:
		if not StateIO.num_row(row2, 3):
			return false
		new_waiting[int(row2[0])] = Vector2i(int(row2[1]), int(row2[2]))
	var new_riding: Dictionary = {}
	for u: Variant in d["riding"]:
		if not StateIO.is_num(u):
			return false
		new_riding[int(u)] = true
	var new_bins: Dictionary = {}
	for row3: Variant in d["bins"]:
		if not (row3 is Array) or (row3 as Array).size() != 2 or not StateIO.is_num(row3[0]) \
				or not (row3[1] is Array):
			return false
		var by_bin: Dictionary = {}
		for b: Variant in row3[1]:
			if not StateIO.num_row(b, 3):
				return false
			by_bin[int(b[0])] = Vector2i(int(b[1]), int(b[2]))
		new_bins[int(row3[0])] = by_bin
	uid = int(d["uid"])
	bottom = int(d["bottom"])
	top = int(d["top"])
	anchor_x = float(d["anchor_x"])
	stops = new_stops
	_stop_set.clear()
	for f: int in stops:
		_stop_set[f] = true
	depart_wait_s = int(d["depart_wait_s"])
	mode = String(d["mode"])
	staff_only = bool(d["staff_only"])
	peak_block = bool(d["peak_block"])
	wake = bool(d["wake"])
	quiet = false
	boardings = int(d["boardings"])
	gave_up = int(d["gave_up"])
	full_skips = int(d["full_skips"])
	wait_steps_total = int(d["wait_steps_total"])
	peak_wait_steps = int(d["peak_wait_steps"])
	peak_boardings = int(d["peak_boardings"])
	cars = new_cars
	up_q = new_up as Dictionary
	down_q = new_down as Dictionary
	_waiting = new_waiting
	_riding = new_riding
	_bins = new_bins
	return true
