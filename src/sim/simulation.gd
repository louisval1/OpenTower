class_name Simulation
extends RefCounted
## Simulation orchestrator (UI-free, deterministic). Steps in whole game minutes; people are
## cheap records whose trips are computed once per scheduled event (see design/quick-specs/
## m2-people-and-time.md). The view drives it with advance(real_delta) once per frame and reads
## people_views(); it never mutates simulation state.
##
## Typical use:
##   var sim := Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"))
##   sim.advance(delta)                      # each frame
##   for v: PersonView in sim.people_views(): ...

signal minute_ticked(minute: int)  ## After each whole minute step.
signal day_changed(day: int)  ## At each midnight rollover, with the new day index.
signal quarter_settled(quarter: int, ledger: Ledger)  ## After evaluation and settlement, with the ended quarter.
signal person_spawned(uid: int)
signal person_removed(uid: int)

enum EvKind { SCHEDULE, LEG_START, LEG_END, PHASE_END, SERVED }

## Queued simulation event (internal).
class Ev extends RefCounted:
	var kind: Simulation.EvKind = Simulation.EvKind.SCHEDULE
	var person_uid: int = 0
	var trip_id: int = 0
	var label: String = ""
	var floor_index: int = 0
	var x: float = 0.0
	var weight: float = 0.0
	var wait: float = 0.0
	var minutes: float = 0.0
	var at: float = 0.0
	var failed: bool = false
	var complete: bool = false
	var end_home: bool = false
	var fac_uid: int = 0

## Result of laying one route out in time (internal).
class Phase extends RefCounted:
	var t_end: float = 0.0
	var wait: float = 0.0
	var failed: bool = false
	var walks: Array[Person.Seg] = []

var model: TowerModel
var config: SimConfig
var clock: SimClock
var planner: RoutePlanner
var stress: StressModel
var crowd: CrowdMap
var settlement: Settlement = Settlement.new()

var _persons: Dictionary = {}  ## uid -> Person (insertion order = ascending uid)
var _states: Dictionary = {}  ## placement uid -> FacilityState
var _live: Dictionary = {}  ## placement uid -> TowerModel.Placement
var _stairs_pools: Dictionary = {}
var _seat_pools: Dictionary = {}
var _fsims: Dictionary = {}  ## def id -> FacilitySim
var _queue: Dictionary = {}  ## absolute minute -> Array[Ev]
var _next_person_uid: int = 1
var _seen_version: int = -1
var _now: int = 0


func _init(p_model: TowerModel, p_config: SimConfig) -> void:
	model = p_model
	config = p_config
	clock = SimClock.new(config)
	planner = RoutePlanner.new(model, config)
	stress = StressModel.new(config)
	crowd = CrowdMap.new(config.crowd_bucket_cells)
	_now = clock.minute
	sync_with_model()


# --- public API ------------------------------------------------------------------------

## Frame driver: converts real seconds to minute steps (capped) and runs them. Returns steps run.
func advance(real_delta: float) -> int:
	var steps: int = clock.advance(real_delta)
	for i: int in range(steps):
		step_minute()
	return steps


## Runs exactly one game minute.
func step_minute() -> void:
	var boundary: bool = clock.step()
	_now = clock.minute
	sync_with_model()
	var mpd: int = config.minutes_per_day
	var day: int = _now / mpd
	var mod: int = _now % mpd
	if mod == 0:
		_on_midnight(day)
		day_changed.emit(day)
		if boundary:
			_settle_quarter(day)
	if mod == config.tenant_check_minute:
		_run_tenancy(day)
	_process_events(_now)
	minute_ticked.emit(_now)


## Picks up tower edits: drops state of removed facilities, removes their people and aborts
## trips whose route is no longer valid. Called every step; the view may also call it right after
## an edit while paused so people vanish immediately.
func sync_with_model() -> void:
	if _seen_version == model.version:
		return
	_seen_version = model.version
	_live.clear()
	for p: TowerModel.Placement in model.placements():
		_live[p.uid] = p
	for uid: int in _sorted_keys(_states):
		if not _live.has(uid):
			_states.erase(uid)
			_stairs_pools.erase(uid)
			_seat_pools.erase(uid)
	for uid: int in _persons.keys():
		var person: Person = _persons[uid] as Person
		if not _live.has(person.home_uid):
			_remove_person(uid)
		elif person.trip != null and not _trip_valid(person.trip, float(_now)):
			_abort_trip(person, float(_now))
	model.set_population(_persons.size())


func set_speed(value: int) -> bool:
	return clock.set_speed(value)


func speed() -> int:
	return clock.speed


## Live person count.
func population() -> int:
	return _persons.size()


## Person uids in ascending order.
func person_ids() -> Array[int]:
	var out: Array[int] = []
	for uid: int in _persons:
		out.append(uid)
	return out


func person(uid: int) -> Person:
	return _persons.get(uid, null) as Person


## Per-placement state (tenancy, grade, counters) or null.
func facility_state(placement_uid: int) -> FacilityState:
	return _states.get(placement_uid, null) as FacilityState


## Closed quarter ledgers, oldest first.
func ledgers() -> Array[Ledger]:
	return settlement.history


## Ledger of the quarter in progress (apartment sales so far).
func current_ledger() -> Ledger:
	return settlement.current


## Snapshots of everyone at the smooth clock time (offsite people omitted unless asked).
func people_views(include_offsite: bool = false) -> Array[PersonView]:
	var t: float = clock.time_minutes()
	var out: Array[PersonView] = []
	for uid: int in _persons:
		var v: PersonView = _view_of(_persons[uid] as Person, t)
		if include_offsite or v.state != Person.State.OFFSITE:
			out.append(v)
	return out


## Snapshot of one person, or null.
func person_view(uid: int) -> PersonView:
	var p: Person = person(uid)
	return _view_of(p, clock.time_minutes()) if p != null else null


## Stress of a person now, including recovery not yet applied.
func current_stress(p: Person, t: float) -> float:
	if p.trip != null:
		return p.stress
	return stress.recover(p.stress, p.rest_rate_per_hour, t - p.rest_since)


# --- time-driven work ------------------------------------------------------------------

func _on_midnight(day: int) -> void:
	for uid: int in _persons:
		var p: Person = _persons[uid] as Person
		if p.day_trips > 0:
			var fs: FacilityState = facility_state(p.home_uid)
			if fs != null:
				fs.samples += 1
				fs.peak_sum += p.day_peak
		p.day_trips = 0
		p.day_peak = current_stress(p, float(_now))
	for pool: ServerPool in _stairs_pools.values():
		pool.prune(float(_now))
	for pool: ServerPool in _seat_pools.values():
		pool.prune(float(_now))
	for uid: int in _sorted_keys(_states):
		var fs2: FacilityState = _states[uid] as FacilityState
		if fs2.occupied:
			fs2.occupied_days += 1
	for uid: int in _persons:
		_schedule_day_events(_persons[uid] as Person, day, _now - 1)


func _schedule_day_events(p: Person, day: int, after_minute: int) -> void:
	var entries: Array[SimConfig.ScheduleEntry] = config.events_for(p.role, config.is_weekend(day))
	for i: int in range(entries.size()):
		var t: int = config.event_minute(p.uid, day, i, entries[i])
		if t > after_minute:
			var ev := Ev.new()
			ev.kind = EvKind.SCHEDULE
			ev.person_uid = p.uid
			ev.label = entries[i].event
			_enqueue(t, ev)


func _run_tenancy(day: int) -> void:
	for pl: TowerModel.Placement in model.placements():
		var fsim: FacilitySim = _fsim(pl.def_id)
		if not fsim.has_tenants() and not fsim.is_snack_bar():
			continue
		var fs: FacilityState = _state_for(pl)
		if not fsim.has_tenants() or fs.occupied:
			continue
		if day < fs.relet_day:
			fs.vacancy = FacilityState.Vacancy.RELET_WAIT
			continue
		if not planner.is_reachable_from_street(pl):
			fs.vacancy = FacilityState.Vacancy.UNREACHABLE
			continue
		_move_in(pl, fs, fsim)
	model.set_population(_persons.size())


func _move_in(pl: TowerModel.Placement, fs: FacilityState, fsim: FacilitySim) -> void:
	fs.occupied = true
	fs.vacancy = FacilityState.Vacancy.NONE
	if fsim.sale_price > 0 and not fs.sold:
		fs.sold = true
		model.credit(fsim.sale_price)
		settlement.record_apartment_sale(fsim.sale_price)
	for i: int in range(fsim.occupants):
		var p := Person.new()
		p.uid = _next_person_uid
		_next_person_uid += 1
		p.role = fsim.role
		p.home_uid = pl.uid
		p.home_floor = pl.cell.y
		p.home_x = pl.cell.x + (i + 0.5) * pl.width / float(fsim.occupants)
		p.lane = p.uid % config.lane_count
		p.loc = Person.Loc.HOME if p.role == "resident" else Person.Loc.OFFSITE
		p.rest_since = float(_now)
		p.rest_rate_per_hour = _rest_rate(p)
		_persons[p.uid] = p
		fs.tenants.append(p.uid)
		_schedule_day_events(p, _now / config.minutes_per_day, _now)
		person_spawned.emit(p.uid)


func _vacate(fs: FacilityState, day: int) -> void:
	for uid: int in fs.tenants.duplicate():
		_remove_person(uid)
	fs.tenants.clear()
	fs.occupied = false
	fs.vacancy = FacilityState.Vacancy.RELET_WAIT
	fs.relet_day = day + config.relet_days
	fs.red_streak = 0
	fs.grade = FacilityState.Grade.GREY
	model.set_population(_persons.size())


func _settle_quarter(day: int) -> void:
	var quarter: int = day / config.days_per_quarter - 1
	var rent_total: int = 0
	var upkeep_total: int = 0
	var leavers: Array[FacilityState] = []
	for uid: int in _sorted_keys(_states):
		var fs: FacilityState = _states[uid] as FacilityState
		var pl: TowerModel.Placement = _live.get(uid, null) as TowerModel.Placement
		if pl == null:
			continue
		var fsim: FacilitySim = _fsim(pl.def_id)
		var grade: FacilityState.Grade = Evaluation.evaluate(fs, fsim.is_snack_bar(), config)
		var leaves: bool = Evaluation.apply_streak(fs, grade, config)
		if fsim.has_tenants():
			rent_total += Settlement.rent_for(fsim.rent_per_quarter, fs.occupied_days, config.days_per_quarter)
			if leaves and fs.occupied:
				leavers.append(fs)
		fs.grade = grade
		fs.reset_quarter()
	for pl2: TowerModel.Placement in model.placements():
		upkeep_total += _fsim(pl2.def_id).upkeep_per_quarter
	var ledger: Ledger = settlement.close_quarter(quarter, rent_total, upkeep_total)
	var owed: int = Settlement.amount_to_post(ledger)
	if owed != 0:
		model.credit(owed)
	for fs3: FacilityState in leavers:
		_vacate(fs3, day)
	quarter_settled.emit(quarter, ledger)


# --- events ----------------------------------------------------------------------------

func _enqueue(minute: int, ev: Ev) -> void:
	var m: int = maxi(minute, _now)
	var list: Array = _queue.get(m, [])
	list.append(ev)
	_queue[m] = list


func _process_events(minute: int) -> void:
	var list: Array = _queue.get(minute, [])
	var i: int = 0
	while i < list.size():
		_dispatch(list[i] as Ev)
		i += 1
		if i == list.size():
			list = _queue.get(minute, list)
	_queue.erase(minute)


func _dispatch(ev: Ev) -> void:
	var p: Person = person(ev.person_uid)
	if p == null:
		return
	if ev.kind != EvKind.SCHEDULE and ev.trip_id != p.trip_id:
		return
	match ev.kind:
		EvKind.SCHEDULE:
			_on_schedule(p, ev.label)
		EvKind.LEG_START:
			var n: int = crowd.enter(ev.floor_index, ev.x)
			p.in_bucket = true
			p.bucket_floor = ev.floor_index
			p.bucket_x = ev.x
			if p.trip != null:
				p.trip.phase_crowd += maxi(0, n - config.crowd_comfort) * ev.weight
		EvKind.LEG_END:
			_leave_bucket(p)
		EvKind.PHASE_END:
			_on_phase_end(p, ev)
		EvKind.SERVED:
			_on_served(p, ev)


func _on_schedule(p: Person, label: String) -> void:
	if p.trip != null:
		return  # still travelling or in a facility: event skipped, not counted
	var t: float = float(_now)
	match label:
		"arrive", "come_home":
			if p.loc == Person.Loc.OFFSITE:
				_street_trip(p, t, true)
		"leave", "go_out":
			if p.loc == Person.Loc.HOME:
				_street_trip(p, t, false)
		"lunch":
			if p.loc == Person.Loc.HOME:
				_lunch(p, t)


func _begin_event(p: Person, t: float) -> FacilityState:
	var fs: FacilityState = facility_state(p.home_uid)
	if fs != null:
		fs.scheduled += 1
	p.day_trips += 1
	p.stress = stress.recover(p.stress, p.rest_rate_per_hour, t - p.rest_since)
	p.rest_since = t
	return fs


func _street_trip(p: Person, t: float, to_home: bool) -> void:
	var fs: FacilityState = _begin_event(p, t)
	var route: RoutePlanner.Route
	if to_home:
		route = planner.plan(RoutePlanner.STREET, 0.0, p.home_floor, p.home_x)
	else:
		route = planner.plan(p.home_floor, p.home_x, RoutePlanner.STREET, 0.0)
	if not route.ok:
		_fail_now(p, fs, t)
		return
	var trip := Person.Trip.new()
	p.trip = trip
	p.trip_id += 1
	var ph: Phase = _walk_route(trip, route, t)
	if trip.segs.is_empty():
		trip.add(Person.State.WALKING, t, t, route.start_floor, route.start_x, route.end_x)
	_emit_phase(p, ph, t, ph.t_end, true, to_home)


func _lunch(p: Person, t: float) -> void:
	var fs: FacilityState = _begin_event(p, t)
	var best: TowerModel.Placement = null
	var best_score: float = INF
	var best_wait: float = 0.0
	var best_route_minutes: float = 0.0
	for bar: TowerModel.Placement in model.placements():
		var bsim: FacilitySim = _fsim(bar.def_id)
		if not bsim.is_snack_bar():
			continue
		var r: RoutePlanner.Route = planner.plan(p.home_floor, p.home_x, bar.cell.y, RoutePlanner.anchor_x(bar))
		if not r.ok:
			continue
		var wait: float = _seat_pool(bar, bsim).peek_wait(t + r.minutes, config.lunch_minutes)
		if r.minutes + wait < best_score:
			best_score = r.minutes + wait
			best = bar
			best_wait = wait
			best_route_minutes = r.minutes
	if best == null:
		_desk_lunch(p, fs, null)
		return
	if best_wait > config.seat_wait_max:
		_desk_lunch(p, fs, best)
		return
	var fsim: FacilitySim = _fsim(best.def_id)
	var pool: ServerPool = _seat_pool(best, fsim)
	var seat: int = pool.best_slot(t + best_route_minutes, config.lunch_minutes)
	var slot_x: float = best.cell.x + (seat + 0.5) * best.width / float(fsim.seats)
	var out_route: RoutePlanner.Route = planner.plan(p.home_floor, p.home_x, best.cell.y, slot_x)
	var back_route: RoutePlanner.Route = planner.plan(best.cell.y, slot_x, p.home_floor, p.home_x)
	if not out_route.ok or not back_route.ok:
		_fail_now(p, fs, t)
		return
	var trip := Person.Trip.new()
	p.trip = trip
	p.trip_id += 1
	var ph1: Phase = _walk_route(trip, out_route, t)
	if ph1.failed:
		_emit_phase(p, ph1, t, ph1.t_end, false, false)
		return
	var arrive: float = ph1.t_end
	var seat_wait: float = pool.reserve_slot(seat, arrive, config.lunch_minutes)
	if seat_wait > 0.0:
		trip.add(Person.State.QUEUING, arrive, arrive + seat_wait, best.cell.y, slot_x, slot_x, best.uid)
		ph1.wait += seat_wait
	var start: float = arrive + seat_wait
	_emit_phase(p, ph1, t, start, false, false)
	var finish: float = start + config.lunch_minutes
	trip.add(Person.State.USING, start, finish, best.cell.y, slot_x, slot_x, best.uid)
	var served := Ev.new()
	served.kind = EvKind.SERVED
	served.person_uid = p.uid
	served.trip_id = p.trip_id
	served.fac_uid = best.uid
	_enqueue(_ceil_minute(finish), served)
	var ph2: Phase = _walk_route(trip, back_route, finish)
	_emit_phase(p, ph2, finish, ph2.t_end, true, true)


func _desk_lunch(p: Person, fs: FacilityState, turned_from: TowerModel.Placement) -> void:
	if turned_from != null:
		var bar_fs: FacilityState = _state_for(turned_from)
		bar_fs.turned_away += 1
	p.stress = stress.clamp_stress(p.stress + config.no_lunch_stress)
	p.day_peak = maxf(p.day_peak, p.stress)
	if fs != null:
		fs.completed += 1


## Lays a route out in time, reserving stairs slots; gives up when a queue is too long.
func _walk_route(trip: Person.Trip, route: RoutePlanner.Route, t0: float) -> Phase:
	var ph := Phase.new()
	var t: float = t0
	for leg: RoutePlanner.Leg in route.legs:
		if leg.kind == RoutePlanner.Leg.Kind.WALK:
			trip.add(Person.State.WALKING, t, t + leg.minutes, leg.floor_index, leg.x0, leg.x1)
			ph.walks.append(trip.segs[trip.segs.size() - 1])
			t += leg.minutes
			continue
		var pool: ServerPool = _stairs_pool(leg.stairs_uid)
		var wait: float = pool.peek_wait(t, leg.minutes)
		if wait > config.queue_giveup_minutes:
			trip.add(Person.State.QUEUING, t, t + config.queue_giveup_minutes, leg.floor_index,
					leg.x0, leg.x0, leg.stairs_uid)
			ph.wait += config.queue_giveup_minutes
			t += config.queue_giveup_minutes
			ph.failed = true
			break
		pool.reserve(t, leg.minutes)
		if wait > 0.0:
			trip.add(Person.State.QUEUING, t, t + wait, leg.floor_index, leg.x0, leg.x0, leg.stairs_uid)
			ph.wait += wait
			t += wait
		trip.add(Person.State.CLIMBING, t, t + leg.minutes, leg.floor_index, leg.x0, leg.x0,
				leg.stairs_uid, leg.floor_to)
		t += leg.minutes
	ph.t_end = t
	return ph


## Queues the crowd events of a phase's walking legs and its PHASE_END.
func _emit_phase(p: Person, ph: Phase, t0: float, t_end: float, complete: bool, end_home: bool) -> void:
	var total: float = t_end - t0
	for w: Person.Seg in ph.walks:
		if w.t1 <= w.t0:
			continue
		var start := Ev.new()
		start.kind = EvKind.LEG_START
		start.person_uid = p.uid
		start.trip_id = p.trip_id
		start.floor_index = w.floor_index
		start.x = w.x0
		start.weight = (w.t1 - w.t0) / total if total > 0.0 else 0.0
		_enqueue(floori(w.t0), start)
		var finish := Ev.new()
		finish.kind = EvKind.LEG_END
		finish.person_uid = p.uid
		finish.trip_id = p.trip_id
		_enqueue(_ceil_minute(w.t1), finish)
	var ev := Ev.new()
	ev.kind = EvKind.PHASE_END
	ev.person_uid = p.uid
	ev.trip_id = p.trip_id
	ev.wait = ph.wait
	ev.minutes = total
	ev.at = t_end
	ev.failed = ph.failed
	ev.complete = complete
	ev.end_home = end_home
	_enqueue(_ceil_minute(t_end), ev)


func _on_phase_end(p: Person, ev: Ev) -> void:
	var fs: FacilityState = facility_state(p.home_uid)
	var crowd_c: float = p.trip.phase_crowd if p.trip != null else 0.0
	_apply_trip_stress(p, fs, ev.wait, ev.minutes, crowd_c, ev.failed)
	if p.trip != null:
		p.trip.phase_crowd = 0.0
	if ev.failed:
		p.loc = Person.Loc.OFFSITE
	elif ev.complete:
		p.loc = Person.Loc.HOME if ev.end_home else Person.Loc.OFFSITE
		if fs != null:
			fs.completed += 1
	else:
		return  # lunch: the person is still at the snack bar
	_leave_bucket(p)
	p.trip = null
	p.trip_id += 1
	p.rest_since = ev.at
	p.rest_rate_per_hour = _rest_rate(p)


func _on_served(p: Person, ev: Ev) -> void:
	var bar_fs: FacilityState = facility_state(ev.fac_uid)
	var bar: TowerModel.Placement = _live.get(ev.fac_uid, null) as TowerModel.Placement
	if bar_fs == null or bar == null:
		return
	bar_fs.served += 1
	bar_fs.visit_stress_sum += p.stress  # stress at the end of the visit, before relief
	p.stress = stress.clamp_stress(p.stress - config.lunch_relief)
	settlement.record_snack_sale(_fsim(bar.def_id).price_per_visit)


func _apply_trip_stress(p: Person, fs: FacilityState, wait: float, trip_min: float,
		crowd_c: float, failed: bool) -> void:
	p.stress = stress.clamp_stress(p.stress + stress.trip_stress(wait, trip_min, crowd_c, failed))
	p.day_peak = maxf(p.day_peak, p.stress)
	if fs == null:
		return
	fs.wait_minutes += wait
	if failed:
		fs.failed_trips += 1
	else:
		fs.long_stress += stress.long_part(trip_min)
		fs.crowd_stress += stress.crowd_part(crowd_c)


func _fail_now(p: Person, fs: FacilityState, t: float) -> void:
	_apply_trip_stress(p, fs, 0.0, 0.0, 0.0, true)
	p.rest_since = t


func _leave_bucket(p: Person) -> void:
	if p.in_bucket:
		crowd.leave(p.bucket_floor, p.bucket_x)
		p.in_bucket = false


func _abort_trip(p: Person, t: float) -> void:
	_leave_bucket(p)
	_apply_trip_stress(p, facility_state(p.home_uid), 0.0, 0.0, 0.0, true)
	p.trip = null
	p.trip_id += 1
	p.loc = Person.Loc.OFFSITE
	p.rest_since = t
	p.rest_rate_per_hour = _rest_rate(p)


func _remove_person(uid: int) -> void:
	var p: Person = person(uid)
	if p == null:
		return
	_leave_bucket(p)
	var fs: FacilityState = facility_state(p.home_uid)
	if fs != null:
		fs.tenants.erase(uid)
	_persons.erase(uid)
	person_removed.emit(uid)


## True when every unfinished segment of the trip is still physically possible.
func _trip_valid(trip: Person.Trip, t: float) -> bool:
	for s: Person.Seg in trip.segs:
		if s.t1 <= t:
			continue
		if s.fac_uid != 0 and not _live.has(s.fac_uid):
			return false
		if s.kind == Person.State.WALKING and not planner.walk_ok(s.floor_index, s.x0, s.x1):
			return false
	return true


# --- helpers ---------------------------------------------------------------------------

func _rest_rate(p: Person) -> float:
	var at_rest: bool = (p.role == "resident" and p.loc == Person.Loc.HOME) \
			or (p.role == "office_worker" and p.loc == Person.Loc.OFFSITE)
	return config.home_recovery_per_hour if at_rest else config.idle_decay_per_hour


func _fsim(def_id: String) -> FacilitySim:
	var s: FacilitySim = _fsims.get(def_id, null) as FacilitySim
	if s == null:
		s = FacilitySim.from_def(model.catalog.get_def(def_id))
		_fsims[def_id] = s
	return s


func _state_for(pl: TowerModel.Placement) -> FacilityState:
	var fs: FacilityState = facility_state(pl.uid)
	if fs == null:
		fs = FacilityState.new()
		fs.uid = pl.uid
		fs.def_id = pl.def_id
		_states[pl.uid] = fs
	return fs


func _stairs_pool(uid: int) -> ServerPool:
	var pool: ServerPool = _stairs_pools.get(uid, null) as ServerPool
	if pool == null:
		pool = ServerPool.new(config.stairs_capacity)
		_stairs_pools[uid] = pool
	return pool


func _seat_pool(bar: TowerModel.Placement, fsim: FacilitySim) -> ServerPool:
	var pool: ServerPool = _seat_pools.get(bar.uid, null) as ServerPool
	if pool == null:
		pool = ServerPool.new(fsim.seats)
		_seat_pools[bar.uid] = pool
	return pool


func _ceil_minute(t: float) -> int:
	return ceili(t - 0.000001)


func _sorted_keys(d: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for k: int in d:
		out.append(k)
	out.sort()
	return out


func _view_of(p: Person, t: float) -> PersonView:
	var v := PersonView.new()
	v.uid = p.uid
	v.role = p.role
	v.lane = p.lane
	v.stress = current_stress(p, t)
	v.tint = stress.tint(v.stress)
	if p.trip == null:
		if p.loc == Person.Loc.HOME:
			v.state = Person.State.USING
			v.x = p.home_x
			v.floor_index = p.home_floor
			v.floor_pos = float(p.home_floor)
			v.facility_uid = p.home_uid
		else:
			v.state = Person.State.OFFSITE
		return v
	var s: Person.Seg = p.trip.segment_at(t)
	var f: float = clampf((t - s.t0) / (s.t1 - s.t0), 0.0, 1.0) if s.t1 > s.t0 else 1.0
	v.state = s.kind
	v.x = lerpf(s.x0, s.x1, f)
	v.floor_index = s.floor_index
	v.floor_pos = s.floor_index + f * (s.floor_to - s.floor_index)
	v.facing = signi(roundi(signf(s.x1 - s.x0)))
	v.facility_uid = s.fac_uid
	return v
