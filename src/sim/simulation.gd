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
signal tier_changed(new_tier: int, grant: int)  ## A tier was awarded at quarter end (unlock panel; the UI pauses). Fires once per tier.
signal landmark_ceremony(quarter: int)  ## The Landmark ceremony plays (next 06:00 after it was achieved). Fires once ever.
signal tier_checked(quarter: int, qualified: bool, hold_count: int)  ## After every tier check.
signal census_taken(day: int, census: Dictionary)  ## Daily 22:00 census: {day, total, worker, resident, guest, visitor}.
signal room_dirty_changed(room_uid: int, dirty: bool)  ## A hotel room became dirty (check-out, true) or clean (cleaned, false).
signal person_spawned(uid: int)
signal person_removed(uid: int)
signal speed_changed(speed: int)  ## The clock speed changed (0 = paused).
signal reachability_changed(uid: int, reachable: bool)  ## A facility gained or lost its public route from the lobby (checked on tower edits and every REACH_TICK_MINUTES).
signal event_started(record: EventRecord)  ## An event began (warning phase).
signal event_phase_changed(record: EventRecord, old_phase: int, new_phase: int)  ## EventRecord.Phase values.
signal event_ended(record: EventRecord)  ## An event ended; `record.outcome` is handled, lost or found.
signal problem_feed_changed  ## The problem feed changed (UI redraw).
signal lunch_served(uid: int, def_id: String)  ## A person finished a lunch visit at a food facility (once per served visit; uid = facility placement uid).
signal lift_event(event: LiftEvent)  ## Every lift event, after the Simulation handled it (stats, tests, view effects).

enum EvKind { SCHEDULE, LEG_START, LEG_END, PHASE_END, SERVED, CLEANED, VISIT_ARRIVE }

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
	var lift_wait: float = 0.0
	var ride_stress: float = 0.0
	var lift_trip: bool = false  ## Phase used lift legs (supply and demand counting; saved only when true).

## Result of laying one route out in time (internal).
class Phase extends RefCounted:
	var t_end: float = 0.0
	var wait: float = 0.0
	var failed: bool = false
	var walks: Array[Person.Seg] = []
	var lift_wait: float = 0.0  ## Minutes waited in lift queues (included in `wait`).
	var ride_stress: float = 0.0  ## Sum of FL2 ride terms.
	var lift_trip: bool = false  ## The route had lift legs.

## A route in progress that contains lift legs: the person walks to the shaft, waits, rides and
## walks on; the lift events (BOARDED, ALIGHTED, GAVE_UP, ABORTED) advance it.
class Run extends RefCounted:
	var legs: Array[RoutePlanner.Leg] = []
	var idx: int = 0
	var ph: Phase = null
	var t0: float = 0.0
	var complete: bool = true
	var end_home: bool = false
	var dest_floor: int = 0
	var dest_x: float = 0.0
	var est_total: float = 1.0
	var waiting: bool = false
	var queue_floor: int = 0  ## Floor and x of the lift queue the person waits in.
	var queue_x: float = 0.0
	var riding: bool = false
	var wait_seg: Person.Seg = null
	var ride_seg: Person.Seg = null
	var shaft_uid: int = 0
	var load: float = 0.0
	var replans: int = 0
	var lunch_bar: int = 0  ## Snack bar uid when this run is the way out to lunch.
	var lunch_seat: int = 0
	var lunch_x: float = 0.0
	var back: RoutePlanner.Route = null
	var staff: bool = false  ## Planned with the staff graph (stairs and staff shafts).

## Per-frame wall-clock budget for advance(), ms; 0 = unlimited (default, so tests are timing independent).
## The game view sets it from `config.frame_budget_ms`.
var frame_budget_ms: float = 0.0

const _OPEN_END: float = 1.0e9  ## t1 of a lift segment whose end is not known yet.
const _MAX_REPLANS: int = 3
const REACH_TICK_MINUTES: int = 15  ## Coarse refresh period of the per-facility reachable flag.

var model: TowerModel
var config: SimConfig
var clock: SimClock
var planner: RoutePlanner
var utilities: UtilityService  ## Per-room power/water state, solved at minute starts when dirty (ADR-0001 P3a; not saved).
var grandfather_until_day: int = -1  ## Rooms present when a save gained `lines` count as served through this day (-1 none; saved only when >= 0).
var lifts: LiftSystem  ## Lift shafts and cars; sub-stepped inside step_minute (see LiftSystem).
var stress: StressModel
var crowd: CrowdMap
var settlement: Settlement = Settlement.new()
var prestige: PrestigeConfig  ## Tier data; a config without rows disables the tier check.
var tier_state: TierState = TierState.new()
var neighbours: NeighbourModel = NeighbourModel.new()  ## Matrix and FN1/FN2 (spec m5 3.8); tests may replace it.
var rent_levels: RentLevels = RentLevels.new()  ## Level table (spec m5 3.9).
var event_config: EventConfig  ## events.json numbers (spec m6).
var supply_config: SupplyDemandConfig  ## supply_demand.json (utilities stage B).
var supply: SupplyDemand = null  ## Counters, fill and shortage score; null when disabled (nothing counted, nothing saved).
var events: EventDirector  ## Event framework; read-only for the UI (use queries and orders only).
var problem_feed: ProblemFeed = ProblemFeed.new()  ## Ranked attention list (read-only for the UI).
var event_log: EventLog = EventLog.new()

var income_last_q: Dictionary = {}  ## placement uid -> income posted last quarter (rent, stays, sales); spec m6 scare/power losses
var closed_until: Dictionary = {}  ## floor -> minute a timed closure ends (fire repairs, evacuations)

var _income_cur: Dictionary = {}
var rush_room_uid: int = 0  ## Hotel room the crew cleans before any other job (critic rush order; 0 none).
var infested_rooms: Dictionary = {}  ## Hotel room uid -> first infested day (shared with the active pest event; view flag `infested`).
var dirty_since: Dictionary = {}  ## Hotel room uid -> minute it became dirty (not saved; unknown entries start when first seen).
var _pest_lost: int = 0  ## Lost nights on infested rooms not yet taken by the pest event.
var _power_out: bool = false
var _esc_saved_climb: float = 1.0
var _closed_set: Dictionary = {}  ## floors closed now (timed closures plus active events); rebuilt every minute
var inspect_cfg: InspectInfo  ## inspect_names.json; loaded on first use, tests may replace it.
var complaint_cfg: Complaints  ## complaints.json; loaded on first use, tests may replace it.
var _persons: Dictionary = {}  ## uid -> Person (insertion order = ascending uid)
const VIEW_SPAN_UNKNOWN := Vector2i(-(1 << 30), 1 << 30)
var _moving: Dictionary = {}  ## uid -> Vector2i(min floor, max floor) of the trip, for people with a trip (view index)
var _dwell_drawn: Dictionary = {}  ## uid -> true for visitors dwelling in a visit shop that are drawn (first visit_seats per shop; rebuilt with the floor index)
var _home_by_floor: Dictionary = {}  ## home floor -> Array of uids (view index, rebuilt when dirty)
var _floor_index_dirty: bool = true
var _states: Dictionary = {}  ## placement uid -> FacilityState
var _reach_planned: bool = false  ## _reach holds the answers for _reach_version
var _state_keys: Array[int] = []  ## sorted keys of _states (cache for the cleaner dispatch)
var _state_keys_dirty: bool = true
var _guard_n: int = 0  ## security guards in _persons (staff: not population, census, Size or Mix)
var _guard_version: int = -1  ## model.version of the last guard sync (not saved: the sync is idempotent)
var _clerk_n: int = 0  ## clerks in _persons (not residents of the census or population)
var _staff: Array[Person] = []  ## staff people in uid order (cache for the cleaner dispatch)
var _staff_key: Vector2i = Vector2i(-1, -1)  ## (_persons.size(), _next_person_uid) the cache was built for
var _live: Dictionary = {}  ## placement uid -> TowerModel.Placement
var _stairs_pools: Dictionary = {}
var _seat_pools: Dictionary = {}
var _fsims: Dictionary = {}  ## def id -> FacilitySim
var _queue: Dictionary = {}  ## absolute minute -> Array[Ev]
var _next_person_uid: int = 1
var _seen_version: int = -1
var _reach: Dictionary = {}  ## placement uid -> bool, last known public reachability (not saved)
var _reach_version: int = -1
var _now: int = 0
var _present: Dictionary = {}  ## placement uid -> people inside (see present_count)
var _residents: Dictionary = {}  ## placement uid -> PackedInt32Array resident uids (see residents_of)
var _guests: Dictionary = {}  ## placement uid -> PackedInt32Array guest uids drawn in the room now (see guests_of)
var _present_minute: int = -1
var _present_version: int = -1
var _census_days: Array[Dictionary] = []  ## This quarter's 22:00 censuses.
var _last_census: Dictionary = {}
var _ceremony_start: int = -1  ## Minute the Landmark ceremony began waiting for an active major event (not saved).
var _pending_grant: int = 0  ## Credited at the next tenant_check_minute (06:00).
var _last_content: Vector2i = Vector2i.ZERO  ## (green, rated) of the last settled quarter.
var _visitor_count: int = 0  ## Visitor persons alive (concurrency cap).
var _visitors_served_day: int = 0  ## Distinct visitors served today (census weight).
var _hubs_version: int = -1  ## model.version the reached-hub cache was built for
var _hubs_reached: Array[TowerModel.Placement] = []
var _gardens_version: int = -1  ## model.version the reached-garden cache was built for
var _gardens_reached: Array[TowerModel.Placement] = []
var _hub_minute: int = -1  ## minute the per-hub arrival counters belong to
var _hub_arrivals: Dictionary = {}  ## hub uid -> arrivals this minute
var _park_mult: float = 1.0  ## Car park effect, refreshed at each daily roll.
var _park_fee: int = 0
var _park_acc: float = 0.0  ## Fractional parking fees not posted yet.
var _nb_cache: Dictionary = {}  ## placement uid -> Vector2(D, L); rebuilt when the model version changes
var _nb_version: int = -1
var _enq_floor: int = 0  ## Earliest minute _enqueue may use (now + 1 while lift events are handled).


func _init(p_model: TowerModel, p_config: SimConfig, p_prestige: PrestigeConfig = null) -> void:
	model = p_model
	config = p_config
	prestige = p_prestige if p_prestige != null else PrestigeConfig.new()
	if prestige.loaded:
		settlement.max_history = prestige.finance_history_quarters
	clock = SimClock.new(config)
	neighbours = NeighbourModel.load_default()
	rent_levels = RentLevels.load_default()
	event_config = EventConfig.load_default()
	supply_config = SupplyDemandConfig.load_default()
	if supply_config.loaded and supply_config.enabled:
		supply = SupplyDemand.new(supply_config)
	problem_feed.capacity = event_config.feed_capacity
	problem_feed.snooze_minutes = event_config.snooze_game_hours * 60
	event_log.capacity = event_config.log_capacity
	events = EventDirector.new(event_config, config.rng_seed, config.days_per_quarter, problem_feed, event_log)
	FireEvent.register(events)
	ScareEvent.register(events)
	PowerCutEvent.register(events)
	PestEvent.register(events)
	CriticEvent.register(events)
	TimeCapsuleEvent.register(events)
	room_dirty_changed.connect(_track_dirty_since)
	events.event_started.connect(func(r: EventRecord) -> void: event_started.emit(r))
	events.event_phase_changed.connect(func(r: EventRecord, o: int, n: int) -> void: event_phase_changed.emit(r, o, n))
	events.event_ended.connect(func(r: EventRecord) -> void: event_ended.emit(r))
	problem_feed.changed.connect(func() -> void: problem_feed_changed.emit())
	model.basement_floor_built.connect(_on_basement_floor_built)
	model.auto_connected.connect(_on_auto_connected)
	lifts = LiftSystem.new(model, config)
	utilities = UtilityService.new(model)
	clock.ticks_per_minute = lifts.cfg.steps_per_minute() if lifts.cfg.loaded else 1
	lifts.peak_windows = prestige.peak_windows
	planner = RoutePlanner.new(model, config, lifts)
	stress = StressModel.new(config)
	crowd = CrowdMap.new(config.crowd_bucket_cells)
	_now = clock.minute
	sync_with_model()


## Forwards a first-built basement floor to the M6 time capsule hook (spec m7 3.1).
## Transit Hubs with a public route from the lobby, ascending uid (cached per tower version).
## Example: `sim.reached_hubs().size()` is the `reached_hubs` of FT1.
func reached_hubs() -> Array[TowerModel.Placement]:
	if _hubs_version != model.version:
		_hubs_version = model.version
		_hubs_reached = []
		for pl: TowerModel.Placement in model.placements_cached():
			var d: FacilityDef = model.catalog.get_def(pl.def_id)
			if d != null and bool(d.sim.get("hub", false)) and _hub_reached(pl):
				_hubs_reached.append(pl)
	return _hubs_reached


## FT1 draw for one inbound trip of an office worker or visitor (residents and guests never use a hub):
## the first reached hub with spare minute throughput when hash_range(seed, uid, day, slot, 1000) < share x 1000,
## else null (the trip starts at the lobby). Counts the arrival against the hub's minute throughput.
func _pick_hub(p: Person, day: int, minute: int) -> TowerModel.Placement:
	if p.role != "office_worker" and p.role != "visitor":
		return null
	var hubs: Array[TowerModel.Placement] = reached_hubs()
	if hubs.is_empty():
		return null
	var eg: EndgameConfig = model.endgame
	var thr: int = roundi(eg.hub_share(hubs.size()) * 1000.0)
	if SimHash.hash_range(config.rng_seed, p.uid, day, eg.hub_hash_slot, 1000) >= thr:
		return null
	if minute != _hub_minute:
		_hub_minute = minute
		_hub_arrivals.clear()
	for h: TowerModel.Placement in hubs:
		var n: int = int(_hub_arrivals.get(h.uid, 0))
		if n < eg.hub_throughput:
			_hub_arrivals[h.uid] = n + 1
			return h
	return null


## Sky Gardens that count for the Landmark: base floor reachable from the street (M5 reach test, at most
## `max_lift_legs` legs) AND an enabled express stop on that floor (spec m7 3.3). Ascending uid, cached per version.
func reached_gardens() -> Array[TowerModel.Placement]:
	if _gardens_version != model.version:
		_gardens_version = model.version
		_gardens_reached = []
		for pl: TowerModel.Placement in model.placements_cached():
			if pl.def_id == "sky_garden" and model.garden_has_express_stop(pl) and planner.is_reachable_from_street(pl):
				_gardens_reached.append(pl)
	return _gardens_reached


## Top floor of a hub (placements anchor at the bottom; the top floor sits under the lobby).
func hub_top_floor(pl: TowerModel.Placement) -> int:
	return pl.cell.y + pl.floors_tall - 1


## True when the hub's top floor has a public route from the street (the M5 reach test).
func _hub_reached(pl: TowerModel.Placement) -> bool:
	var top := TowerModel.Placement.new()
	top.uid = pl.uid
	top.def_id = pl.def_id
	top.cell = Vector2i(pl.cell.x, hub_top_floor(pl))
	top.width = pl.width
	return planner.is_reachable_from_street(top)


## Raises or clears the "Transit Hub cannot be reached" feed entry (severity 2) of each hub.
func _update_hub_feed() -> void:
	for pl: TowerModel.Placement in model.placements_cached():
		var d: FacilityDef = model.catalog.get_def(pl.def_id)
		if d == null or not bool(d.sim.get("hub", false)):
			continue
		var key: String = "hub_unreached:%d" % pl.uid
		if _hub_reached(pl):
			problem_feed.resolve(key)
		elif not problem_feed.has_key(key):
			problem_feed.push(key, "hub_unreached", ProblemFeed.WARNING, "Transit Hub cannot be reached", _now,
					{"floor": hub_top_floor(pl), "x": pl.cell.x + pl.width * 0.5, "uid": pl.uid})
	for k: String in problem_feed.keys_with_prefix("hub_unreached:"):
		var uid: int = int(k.get_slice(":", 1))
		if model.placement(uid) == null:
			problem_feed.resolve(k)


## Tier I auto-branch drew lines (01 s12): one info feed line per placement action.
func _on_auto_connected(_rooms: int, _cells: int) -> void:
	problem_feed.push("auto_connected", "auto_connected", ProblemFeed.INFO, "feed.auto_connected", _now)


func _on_basement_floor_built(floor_index: int) -> void:
	TimeCapsuleEvent.basement_first_built(self, events, floor_index, _now)


# --- public API ------------------------------------------------------------------------

## Frame driver: converts real seconds to ticks (capped, one tick = one lift step) and runs them.
## Returns the game minutes touched (ticks run, rounded up to whole minutes).
## With `frame_budget_ms` > 0 the frame stops once that much wall time is spent, checked at minute
## boundaries (at least one minute always runs), and carries the remaining ticks to the next frame, so
## fast speeds slow down instead of producing one very long frame. Results do not depend on how ticks are grouped.
func advance(real_delta: float) -> int:
	var ticks: int = clock.advance(real_delta)
	var budget_usec: int = int(frame_budget_ms * 1000.0)
	var t0: int = Time.get_ticks_usec() if budget_usec > 0 else 0
	var tpm: int = clock.ticks_per_minute
	for i: int in range(ticks):
		step_tick()
		if budget_usec > 0 and i < ticks - 1 and clock.ticks_done >= tpm \
				and Time.get_ticks_usec() - t0 >= budget_usec:
			clock.defer_steps(ticks - i - 1)
			return ceili((i + 1) / float(tpm))
	return ceili(ticks / float(tpm))


## Runs ticks up to the end of the current game minute (a whole minute when none is in progress).
func step_minute() -> void:
	step_tick()
	while clock.ticks_done < clock.ticks_per_minute:
		step_tick()


## Runs exactly one tick (one lift step). The first tick of a minute also runs the minute-level work
## (sync, reachability, midnight, tenancy, census, events, cleaners, `minute_ticked`); every tick then
## steps the lifts and handles their events, so queues and transfer joins resolve tick-exactly.
func step_tick() -> void:
	clock.ticks_per_minute = lifts.cfg.steps_per_minute() if lifts.cfg.loaded else 1
	if clock.at_minute_start():
		_run_minute_work()
	lifts.step_once()
	_handle_lift_events()
	_present_minute = -1  # people moved this tick: rebuild on the next present_count
	clock.tick_done()


## Minute-granular work, run on the first tick of each game minute.
func _run_minute_work() -> void:
	var boundary: bool = clock.step()
	_now = clock.minute
	sync_with_model()
	utilities.update(tier())
	_utility_minute()
	lifts.begin_minute(_now)
	if _reach_version != model.version or _now % REACH_TICK_MINUTES == 0:
		refresh_reachability()
	var mpd: int = config.minutes_per_day
	var day: int = _now / mpd
	var mod: int = _now % mpd
	if mod == 0:
		_on_midnight(day)
		day_changed.emit(day)
		if boundary:
			_settle_quarter(day)
	if _now % config.move_in_check_minutes == 0:
		_run_first_move_ins()
	_run_guards(mod)
	if mod == config.tenant_check_minute:
		_run_tenancy(day)
		if _pending_grant > 0:
			model.credit(_pending_grant)
			settlement.record_grant(_pending_grant)
			_pending_grant = 0
	if tier_state.landmark_ceremony_pending:
		_run_landmark_ceremony(mod)
	if mod == config.booking_minute:
		_run_bookings(day)
	if mod == config.shift_from:
		_shift_start()
	if mod == config.shift_to:
		_shift_end(float(_now))
	if prestige.loaded and mod == prestige.census_minute:
		_take_census(day)
	events.tick(self, _now)
	refresh_closed_floors()
	_process_events(_now)
	if _in_shift(mod):
		_dispatch_cleaners(float(_now))
	_run_clerks(day, mod)
	minute_ticked.emit(_now)


## Picks up tower edits: drops state of removed facilities, removes their people and aborts
## trips whose route is no longer valid. Called every step; the view may also call it right after
## an edit while paused so people vanish immediately.
func sync_with_model() -> void:
	lifts.sync()
	if _seen_version == model.version:
		return
	_seen_version = model.version
	_live.clear()
	for p: TowerModel.Placement in model.placements():
		_live[p.uid] = p
	for uid: int in _sorted_keys(_states):
		if not _live.has(uid):
			_states.erase(uid)
			_state_keys_dirty = true
			_stairs_pools.erase(uid)
			_seat_pools.erase(uid)
	for uid: int in _persons.keys():
		if not _persons.has(uid):
			continue
		var person: Person = _persons[uid] as Person
		if not _live.has(person.home_uid):
			_remove_person(uid)
		elif person.trip != null and not _trip_valid(person.trip, float(_now)):
			_abort_trip(person, float(_now))
	model.set_population(population())


func set_speed(value: int) -> bool:
	var ok: bool = clock.set_speed(value)
	if ok:
		speed_changed.emit(value)
	return ok


func speed() -> int:
	return clock.speed


## Live person count.
func population() -> int:
	return _persons.size() - _clerk_n - _guard_n  # guards are staff, not population; shop clerks are scenery: not population, census or tier input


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


## Complaint kinds (strongest first) for a content-type facility graded AMBER or RED; [] for anything
## else (GREEN, GREY, other types, unknown uid). Reads state only.
func complaints_for(uid: int) -> Array[String]:
	var out: Array[String] = []
	var fs: FacilityState = facility_state(uid)
	var pl: TowerModel.Placement = _live.get(uid, null) as TowerModel.Placement
	if fs == null or pl == null or not prestige.content_types.has(pl.def_id):
		return out
	if fs.grade != FacilityState.Grade.AMBER and fs.grade != FacilityState.Grade.RED:
		return out
	if complaint_cfg == null:
		complaint_cfg = Complaints.load_default()
	refresh_reachability()
	var fsim: FacilitySim = _fsim(pl.def_id)
	return complaint_cfg.kinds_for(fs, fs.reachable, fsim.is_snack_bar(), fsim.is_visit_facility(),
			fsim.is_hotel(), fsim.has_tenants(), config,
			supply.need_states(uid, supply_meals_active()) if supply != null else {})


## Everything the inspect panel shows about one placement (see InspectInfo.build); {} for an unknown uid.
## Pure read: consumes no RNG and changes no state beyond the lazy config/reachability caches.
func inspect_info(uid: int) -> Dictionary:
	var pl: TowerModel.Placement = _live.get(uid, null) as TowerModel.Placement
	if pl == null:
		pl = model.placement(uid)
	if pl == null:
		return {}
	if inspect_cfg == null:
		inspect_cfg = InspectInfo.load_default()
	if complaint_cfg == null:
		complaint_cfg = Complaints.load_default()
	var fs: FacilityState = facility_state(uid)
	var def: FacilityDef = model.catalog.get_def(pl.def_id)
	var fsim: FacilitySim = _fsim(pl.def_id)
	return inspect_cfg.build(uid, pl.def_id, def.name if def != null else pl.def_id, fsim, fs,
			complaints_for(uid), complaint_cfg, config, _now, present_count(uid))


## Unhappy content facilities grouped by complaint kind, biggest first. Each row: kind, headline,
## what_they_want, severity, count, uids (sorted), floors (sorted distinct), red_count,
## impact (= severity * 10 + red_count * 2 + count). Sorted by impact descending, then kind.
func content_complaints() -> Array[Dictionary]:
	if complaint_cfg == null:
		complaint_cfg = Complaints.load_default()
	var groups: Dictionary = {}
	for uid: int in _sorted_keys(_states):
		var kinds: Array[String] = complaints_for(uid)
		if kinds.is_empty():
			continue
		var fs: FacilityState = _states[uid] as FacilityState
		var pl: TowerModel.Placement = _live[uid] as TowerModel.Placement
		for kind: String in kinds:
			if not groups.has(kind):
				groups[kind] = {"uids": [] as Array[int], "floors": [] as Array[int], "red": 0}
			var g: Dictionary = groups[kind] as Dictionary
			(g["uids"] as Array[int]).append(uid)
			if not (g["floors"] as Array[int]).has(pl.cell.y):
				(g["floors"] as Array[int]).append(pl.cell.y)
			if fs.grade == FacilityState.Grade.RED:
				g["red"] = int(g["red"]) + 1
	var rows: Array[Dictionary] = []
	for kind: String in groups:
		var g2: Dictionary = groups[kind] as Dictionary
		var uids: Array[int] = g2["uids"] as Array[int]
		var floors: Array[int] = g2["floors"] as Array[int]
		floors.sort()
		var sev: int = complaint_cfg.severity(kind)
		rows.append({"kind": kind, "headline": complaint_cfg.headline(kind),
				"what_they_want": complaint_cfg.want(kind), "severity": sev, "count": uids.size(),
				"uids": uids, "floors": floors, "red_count": int(g2["red"]),
				"impact": sev * 10 + int(g2["red"]) * 2 + uids.size()})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["impact"]) != int(b["impact"]):
			return int(a["impact"]) > int(b["impact"])
		return String(a["kind"]) < String(b["kind"]))
	return rows


## People inside a placement this game minute: at home there with no trip active (workers at their
## desks, residents, staff in their room) or in a USING segment of it (snack bar, bistro...). Counted
## in one pass over all people, cached per game minute and rebuilt lazily on the first query of a minute.
func present_count(placement_uid: int) -> int:
	if _present_minute != _now or _present_version != _seen_version:
		_rebuild_present()
	return int(_present.get(placement_uid, 0))


## Resident person uids of a placement (everyone whose home it is), cached with the present counts per game minute.
func residents_of(placement_uid: int) -> PackedInt32Array:
	if _present_minute != _now or _present_version != _seen_version:
		_rebuild_present()
	return _residents.get(placement_uid, PackedInt32Array()) as PackedInt32Array


## Hotel guests currently in the room of a placement (checked in, no trip, inside the in-room hours: the guests
## PeopleView draws there, so their sleep state is the one the player sees). Cached per game minute with residents_of.
## Empty for a vacant room or a guest who is out: lights then keep the legacy rules.
func guests_of(placement_uid: int) -> PackedInt32Array:
	if _present_minute != _now or _present_version != _seen_version:
		_rebuild_present()
	return _guests.get(placement_uid, PackedInt32Array()) as PackedInt32Array


func _rebuild_present() -> void:
	_present.clear()
	_residents.clear()
	_guests.clear()
	_present_minute = _now
	_present_version = _seen_version
	var t: float = float(_now)
	for uid: int in _persons:
		var p: Person = _persons[uid] as Person
		if p.home_uid != 0:
			var res: PackedInt32Array = _residents.get(p.home_uid, PackedInt32Array()) as PackedInt32Array
			res.append(uid)
			_residents[p.home_uid] = res
			if _is_guest_in_room_drawn(p, t):
				var gs: PackedInt32Array = _guests.get(p.home_uid, PackedInt32Array()) as PackedInt32Array
				gs.append(uid)
				_guests[p.home_uid] = gs
		var fac: int = 0
		if p.trip == null:
			if p.loc == Person.Loc.HOME:
				fac = p.home_uid
		else:
			var s: Person.Seg = p.trip.segment_at(t)
			if s.kind == Person.State.USING:
				fac = s.fac_uid
		if fac != 0:
			_present[fac] = int(_present.get(fac, 0)) + 1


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


## Floats per person in people_view_rows output: x, floor_pos, lane, tint, state, uid, activity (index 6), home arrival minute (index 7, absolute game minute, -1 unknown).
const VIEW_ROW_STRIDE: int = 8


## Culled, allocation-free alternative to people_views() for drawing. Appends one row of VIEW_ROW_STRIDE
## floats (x cells, floor_pos, lane, tint, state, uid, activity; the last five are ints stored as floats) for every
## onsite person whose cell position lies inside `rect_cells` (x in cells, y in floors, floor 0 up),
## and returns the row count. `out` is cleared first so callers can reuse one buffer.
## Same positions and states as people_views(); lift riders keep their segment position (the view skips them).
func people_view_rows(rect_cells: Rect2, out: PackedFloat32Array) -> int:
	out.clear()
	_ensure_floor_index()
	var t: float = clock.time_minutes()
	var n: int = 0
	# Stationary people sit at their home floor: only the visible floors' buckets are touched.
	var f0: int = int(floor(rect_cells.position.y))
	var f1: int = int(floor(rect_cells.end.y))
	for f: int in range(f0, f1 + 1):
		var ids: Variant = _home_by_floor.get(f)
		if ids == null:
			continue
		for uid: int in (ids as Array):
			var p: Person = _persons[uid] as Person
			if p.trip == null:
				n += _append_view_row(p, t, rect_cells, out)
	for uid: int in _moving:
		var span: Vector2i = _moving[uid]
		if span == VIEW_SPAN_UNKNOWN:  # trip was just assigned (segments are added after): measure once
			span = _trip_span((_persons[uid] as Person).trip)
			_moving[uid] = span
		if span.y < f0 or span.x > f1:
			continue
		n += _append_view_row(_persons[uid] as Person, t, rect_cells, out)
	return n


## Reference implementation of people_view_rows: scans every person (kept for tests and benchmarks).
func people_view_rows_scan(rect_cells: Rect2, out: PackedFloat32Array) -> int:
	out.clear()
	var t: float = clock.time_minutes()
	var n: int = 0
	for uid: int in _persons:
		n += _append_view_row(_persons[uid] as Person, t, rect_cells, out)
	return n


func _trip_span(trip: Person.Trip) -> Vector2i:
	var lo: int = 1 << 30
	var hi: int = -(1 << 30)
	for sg: Person.Seg in trip.segs:
		lo = mini(lo, mini(sg.floor_index, sg.floor_to))
		hi = maxi(hi, maxi(sg.floor_index, sg.floor_to))
	return Vector2i(lo, hi)


func _ensure_floor_index() -> void:
	if not _floor_index_dirty:
		return
	_floor_index_dirty = false
	_home_by_floor.clear()
	_moving.clear()
	_dwell_drawn.clear()
	var seated: Dictionary = {}  # shop uid -> drawn count
	for uid: int in _persons:
		var p: Person = _persons[uid] as Person
		if _is_dwelling_visitor(p):
			var fs: FacilityState = facility_state(p.home_uid)
			var cap: int = _fsim(fs.def_id).visit_seats if fs != null else 0
			var n: int = int(seated.get(p.home_uid, 0))
			if n < cap:
				seated[p.home_uid] = n + 1
				_dwell_drawn[uid] = true
		if p.trip != null:
			_moving[uid] = _trip_span(p.trip)
		if not _home_by_floor.has(p.home_floor):
			_home_by_floor[p.home_floor] = []
		(_home_by_floor[p.home_floor] as Array).append(uid)


## Appends p's row if it is drawn and inside rect; returns 1 or 0.
func _append_view_row(p: Person, t: float, rect_cells: Rect2, out: PackedFloat32Array) -> int:
	var x: float
	var fp: float
	var state: int
	var fac_uid: int = 0
	if p.trip == null:
		if p.loc != Person.Loc.HOME and not _is_dwelling_drawn(p) and not _is_guest_in_room_drawn(p, t):
			return 0
		fac_uid = p.home_uid
		x = p.home_x
		fp = float(p.home_floor)
		state = Person.State.USING
	else:
		if _is_pre_departure(p, t):
			return 0
		var s: Person.Seg = p.trip.segment_at(t)
		var f: float = clampf((t - s.t0) / (s.t1 - s.t0), 0.0, 1.0) if s.t1 > s.t0 else 1.0
		x = lerpf(s.x0, s.x1, f)
		fp = s.floor_index + f * (s.floor_to - s.floor_index)
		state = s.kind
		fac_uid = s.fac_uid
	if state == Person.State.LIFT_RIDE:
		return 0  # riders are drawn as a count in the car; not part of the people rows
	if x < rect_cells.position.x or x > rect_cells.end.x or fp < rect_cells.position.y or fp > rect_cells.end.y:
		return 0
	out.append(x)
	out.append(fp)
	out.append(float(p.lane))
	out.append(float(stress.tint(current_stress(p, t))))
	out.append(float(state))
	out.append(float(p.uid))
	var activity: int = 0  # only while USING a facility (spec: assets/data/simulation.json "activity")
	if state == Person.State.USING:
		var pl: TowerModel.Placement = model.placement(fac_uid)
		if pl != null:
			activity = config.activity_for(pl.def_id)
	out.append(float(activity))
	out.append(p.home_since if p.trip == null and p.loc == Person.Loc.HOME else -1.0)
	return 1


## True for a visitor inside a visit shop for its dwell (guest_phase 2, no trip). Spec: visitors are visible
## while inside (seated/standing at the room's seat anchors through the USING pose), capped at visit_seats.
func _is_dwelling_visitor(p: Person) -> bool:
	return p.role == "visitor" and p.guest_phase == 2 and p.trip == null


## Dwelling visitor that is among the first visit_seats of its shop (the rest are not drawn).
func _is_dwelling_drawn(p: Person) -> bool:
	if not _is_dwelling_visitor(p):
		return false
	_ensure_floor_index()
	return _dwell_drawn.has(p.uid)


## True for a checked-in hotel guest (guest_phase 2, no trip) during the in-room hours (simulation.json
## "guest_room_hours", wrapping midnight). View-only: sim state, income and room status are untouched.
func _is_guest_in_room_drawn(p: Person, t: float) -> bool:
	if p.role != "guest" or p.guest_phase != 2 or p.trip != null:
		return false
	var mod: float = fposmod(t, float(config.minutes_per_day))
	var from_m: float = float(config.guest_room_from_min)
	var to_m: float = float(config.guest_room_to_min)
	if from_m <= to_m:
		return mod >= from_m and mod < to_m
	return mod >= from_m or mod < to_m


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
	_supply_daily(day)
	_visitors_served_day = 0
	for uid: int in _persons:
		var p: Person = _persons[uid] as Person
		if p.role == "visitor":
			continue  # sampled when the visit ends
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
		if fs2.util_down_today * 2 > config.minutes_per_day and utilities.cfg.enforce:
			fs2.util_down_today = 0  # income paused: a day mostly without power or water accrues no rent
			continue
		fs2.util_down_today = 0
		if fs2.occupied:
			fs2.occupied_days += 1
			if supply != null:
				fs2.rent_mult_sum += _supply_rent_today(fs2)
	for uid: int in _persons:
		_schedule_day_events(_persons[uid] as Person, day, _now - 1)
	_apply_neighbour_stress_tenants()
	_roll_visits(day)


## Consumer kind for the supply weights: office, apartment, condo, hotel ("" for others).
func _supply_kind(fs: FacilityState) -> String:
	var fsim: FacilitySim = _fsim(fs.def_id)
	if fsim.role == "office_worker":
		return "office"
	if fsim.role == "resident":
		return "condo" if fs.def_id == "condo" else "apartment"
	if fsim.is_hotel():
		return "hotel"
	return ""


## Counts one demanded or served unit of `need` on fs (no-op when disabled or the facility has no weights).
func _supply_count(fs: FacilityState, need: String, demanded: bool) -> void:
	if supply == null or fs == null:
		return
	var kind: String = _supply_kind(fs)
	if kind == "":
		return
	if demanded:
		supply.count_demand(fs.uid, kind, need)
	else:
		supply.count_served(fs.uid, kind, need)


## Infested rooms and rush orders are event-blocked: not counted when exclude_event_blocked.
func _supply_clean_excluded(room_uid: int) -> bool:
	return supply_config.exclude_event_blocked and (infested_rooms.has(room_uid) or room_uid == rush_room_uid)


## True once any snack bar is built (meals need inactive before that, spec builder decisions).
func supply_meals_active() -> bool:
	for pl: TowerModel.Placement in model.placements():
		if _fsim(pl.def_id).is_snack_bar():
			return true
	return false


func _supply_daily(day: int) -> void:
	if supply == null:
		return
	supply.daily_update(day, supply_meals_active(), _states)
	_supply_feed_pins()


## Today's office rent factor (1 for other kinds): max(floor, 1 - prod_loss_max * U), U from the fresh fill_s.
func _supply_rent_today(fs: FacilityState) -> float:
	if supply == null or supply.kind_of(fs.uid) != "office":
		return 1.0
	return supply.rent_mult(supply.shortage_u(fs.uid, supply_meals_active()))


## Quarterly rent factor: mean of the daily factor over occupied days; 1 when none was recorded.
func _supply_rent_factor(fs: FacilityState) -> float:
	if supply == null or fs.occupied_days <= 0 or fs.rent_mult_sum <= 0.0:
		return 1.0
	return fs.rent_mult_sum / float(fs.occupied_days)


## Shortage Report rows from the stored fill (facility info: floor and people from the live placements).
func supply_report() -> Array[Dictionary]:
	if supply == null:
		return []
	var info: Dictionary = {}
	for uid: int in _states:
		var pl: TowerModel.Placement = _live.get(uid, null) as TowerModel.Placement
		var fs: FacilityState = _states[uid] as FacilityState
		if pl != null:
			info[uid] = {"floor": pl.cell.y, "people": fs.tenants.size()}
	var rows: Array[Dictionary] = supply.build_report(info, supply_meals_active())
	rows.append_array(_utility_report_rows())
	return rows


## Derived Shortage Report rows for power and water (ADR-0001 utilities): one per utility with rooms that are
## SHED, NONE or DEAD. Empty while utilities.enforce is off or in the grandfather window. Deterministic (uid order).
## Severity from the share of affected rooms: 0 none, 1 under 10%, 2 under 30%, 3 above. Not pinned to the feed.
func _utility_report_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if utilities == null or not utilities.cfg.enforce or _now / config.minutes_per_day <= grandfather_until_day:
		return out
	var uids: Array = _live.keys()
	uids.sort()
	for util: String in ["power", "water"]:
		var drawing: int = 0
		var hit: int = 0
		var people: int = 0
		var floors: Array = []
		for uid: int in uids:
			if not utilities.draws(uid, util):
				continue
			drawing += 1
			var st: int = utilities.state(uid, util)
			if st != UtilityService.SHED and st != UtilityService.NONE and st != UtilityService.DEAD:
				continue
			hit += 1
			var fs: FacilityState = _states.get(uid, null) as FacilityState
			if fs != null:
				people += fs.tenants.size()
			var fl: int = (_live[uid] as TowerModel.Placement).cell.y
			if not floors.has(fl):
				floors.append(fl)
		if hit == 0:
			continue
		floors.sort()
		var share: float = float(hit) / float(drawing)
		var sev: int = 1 if share < 0.1 else (2 if share < 0.3 else 3)
		out.append({"need_id": util, "class": "rooms", "severity": sev,
				"affected": {"kind": "rooms", "facilities": hit, "people": people, "floors": floors},
				"amount": {"demand": drawing, "capacity": drawing - hit, "unmet": hit, "unreach": 0, "unit": "rooms"},
				"reach_floors": [], "root_cause": util, "caused_by": "", "since_day": 0, "trend": "flat",
				"fix": {"build_id": "power_station" if util == "power" else "water_pumphouse", "hint_floors": floors},
				"_sort": 0.0})
	return out


## A severity-3 row pins one feed line (once per row, cleared when the row recovers). No RNG.
func _supply_feed_pins() -> void:
	var live_keys: Dictionary = {}
	for row: Dictionary in supply_report():
		if int(row["severity"]) < 3 or row["class"] == "rooms":
			continue
		var key: String = "supply:%s:%s" % [row["need_id"], row["class"]]
		live_keys[key] = true
		if not problem_feed.has_key(key):
			var fl: Array = (row["affected"] as Dictionary)["floors"] as Array
			problem_feed.push(key, "shortage", ProblemFeed.URGENT, "feed.shortage.%s" % row["need_id"], _now,
					{"floor": int(fl[0]) if not fl.is_empty() else 0}, {"class": row["class"],
					"people": int((row["affected"] as Dictionary)["people"])}, -1, "", true)
	for k: String in problem_feed.keys_with_prefix("supply:"):
		if not live_keys.has(k):
			problem_feed.resolve(k)


func _schedule_day_events(p: Person, day: int, after_minute: int) -> void:
	var entries: Array[SimConfig.ScheduleEntry] = config.events_for(p.role, config.is_weekend(day))
	for i: int in range(entries.size()):
		var t: int = config.event_minute(p.uid, day, i, entries[i])
		if t > after_minute:
			t = _arrive_by_departure(p, day, t, entries[i].event, after_minute)
			var ev := Ev.new()
			ev.kind = EvKind.SCHEDULE
			ev.person_uid = p.uid
			ev.label = entries[i].event
			_enqueue(t, ev)


## Arrive-by (two-clock pace R4): for events in `config.arrive_by_events` the person leaves early enough
## to be home by `target` (the jittered event minute): target - ceil(est_route_minutes * margin), not before
## `commute_earliest` of the day, never after target, never before `after_minute + 1`. The estimate is the
## planner's street route plus the street leg (warm cost), so it is deterministic and costs no SimHash draw.
func _arrive_by_departure(p: Person, day: int, target: int, event: String, after_minute: int) -> int:
	if not config.arrive_by_events.has(event):
		return target
	var route: RoutePlanner.Route = planner.plan(RoutePlanner.STREET, 0.0, p.home_floor, p.home_x)
	if not route.ok:
		return target
	route = with_street_leg(route, true)
	var lead: int = int(ceil(route.minutes * config.arrive_by_margin))
	var dep: int = maxi(target - lead, day * config.minutes_per_day + config.commute_earliest)
	dep = maxi(dep, after_minute + 1)
	return mini(dep, target)


var _pending_first: Array[TowerModel.Placement] = []  ## Tenant facilities not yet first-occupied (cache keyed on model.version).
var _pending_version: int = -1
const SLOT_MOVE_IN: int = 7101  ## SimHash slot of the per-facility first move-in jitter.


## Frequent check of never-occupied tenant facilities (NOT_CHECKED / UNREACHABLE): once reachable, a
## facility is scheduled move_in_min..move_in_max minutes ahead (deterministic jitter per facility) and
## its first tenants arrive then. Re-lets (RELET_WAIT) stay on the daily tenant_check_minute rule.
func _run_first_move_ins() -> void:
	if _pending_version != model.version:
		_pending_version = model.version
		_pending_first.clear()
		for pl: TowerModel.Placement in model.placements():
			if _fsim(pl.def_id).has_tenants():
				_pending_first.append(pl)
	if _pending_first.is_empty():
		return
	var moved: bool = false
	var still: Array[TowerModel.Placement] = []
	for pl: TowerModel.Placement in _pending_first:
		var fs: FacilityState = _state_for(pl)
		if fs.occupied or fs.vacancy == FacilityState.Vacancy.RELET_WAIT or _relet_utility_wait(fs):
			continue  # occupied/re-let facilities leave the pending set until the next model change
		still.append(pl)
		if not planner.is_reachable_from_street(pl):
			fs.vacancy = FacilityState.Vacancy.UNREACHABLE
			fs.move_in_minute = -1
			continue
		if _mark_no_utility(pl.uid, fs):
			fs.move_in_minute = -1
			continue
		if fs.vacancy == FacilityState.Vacancy.NO_UTILITY:
			fs.vacancy = FacilityState.Vacancy.NOT_CHECKED  # served again
		if fs.move_in_minute < 0:
			var span: int = config.move_in_max_minutes - config.move_in_min_minutes + 1
			fs.move_in_minute = _now + config.move_in_min_minutes \
					+ SimHash.hash_range(config.rng_seed, pl.uid, _now / config.minutes_per_day, SLOT_MOVE_IN, span)
			fs.vacancy = FacilityState.Vacancy.NOT_CHECKED
		if _now >= fs.move_in_minute:
			var first: int = _next_person_uid
			_move_in(pl, fs, _fsim(pl.def_id))
			for uid: int in range(first, _next_person_uid):
				var p: Person = _persons[uid] as Person
				if p.role == "office_worker" or p.role == "resident":
					_apply_rent_start(p)
			moved = true
			still.pop_back()
	_pending_first = still
	if moved:
		model.set_population(population())


## ADR-0001 s4 / 01 s4: true when `uid` draws power or water and the service is DOWN. Always false while
## utilities.enforce is off, before the first solve, or inside the grandfather window.
func utility_down(uid: int, utility: String) -> bool:
	if not utilities.cfg.enforce or _now / config.minutes_per_day <= grandfather_until_day:
		return false
	return utilities.is_down(uid, utility)


## True when the room is DOWN for any utility it draws.
func utility_blocked(uid: int) -> bool:
	for u: String in utilities.cfg.utilities:
		if utility_down(uid, u):
			return true
	return false


## Which utility is down for the room ("" none), power first.
func _missing_utility(uid: int) -> String:
	for u: String in utilities.cfg.utilities:
		if utility_down(uid, u):
			return u
	return ""


## Vacant room missing power or water: vacancy NO_UTILITY, no move-in. True when blocked.
func _mark_no_utility(uid: int, fs: FacilityState) -> bool:
	var miss: String = _missing_utility(uid)
	if miss == "":
		fs.vacant_missing = ""
		return false
	fs.vacancy = FacilityState.Vacancy.NO_UTILITY
	fs.vacant_missing = miss
	return true


## A vacated room (relet_day > 0) held back by NO_UTILITY keeps waiting for the daily re-let pass.
func _relet_utility_wait(fs: FacilityState) -> bool:
	return fs.vacancy == FacilityState.Vacancy.NO_UTILITY and fs.relet_day > 0 and not fs.occupied


## Per-minute outage bookkeeping for rooms that earn (occupied tenant rooms, snack bars, hotels, visit facilities).
func _utility_minute() -> void:
	if not utilities.cfg.enforce:
		return
	for uid: int in _states:
		var fs: FacilityState = _states[uid] as FacilityState
		var pl: TowerModel.Placement = _live.get(uid, null) as TowerModel.Placement
		if pl == null or (_fsim(pl.def_id).has_tenants() and not fs.occupied):
			continue
		var down: bool = false
		if utility_down(uid, "power"):
			fs.no_power_minutes += 1.0
			down = true
		if utility_down(uid, "water"):
			fs.no_water_minutes += 1.0
			down = true
		if down:
			fs.util_down_today += 1


## 01 s4 stress add for the quarter: per utility min(cap, rate per hour * mean down hours per day).
func _utility_stress_add(fs: FacilityState) -> float:
	var days: float = float(maxi(config.days_per_quarter, 1))
	var cfg: UtilityConfig = utilities.cfg
	var add: float = 0.0
	for pair: Array in [["power", fs.no_power_minutes], ["water", fs.no_water_minutes]]:
		var u: String = String(pair[0])
		var hours_day: float = float(pair[1]) / 60.0 / days
		add += minf(float(cfg.stress_cap.get(u, 40.0)), float(cfg.stress_per_hour.get(u, 0.0)) * hours_day)
	return add


## Plants cost nothing to run through cfg.plant_upkeep_waived_through_tier (default tier I) and the starter core is on (01 s12).
func _plant_upkeep_waived(def_id: String) -> bool:
	var cfg: UtilityConfig = utilities.cfg
	if not cfg.enforce or not cfg.starter_core or tier() > cfg.plant_upkeep_waived_through_tier:
		return false
	var def: FacilityDef = model.catalog.get_def(def_id)
	return def != null and def.sim.has("plant_cap")


func _run_tenancy(day: int) -> void:
	for pl: TowerModel.Placement in model.placements():
		var fsim: FacilitySim = _fsim(pl.def_id)
		if not fsim.has_tenants() and not fsim.is_snack_bar() and not fsim.is_hotel():
			continue
		var fs: FacilityState = _state_for(pl)
		if not fsim.has_tenants() or fs.occupied:
			continue
		if fs.vacancy != FacilityState.Vacancy.RELET_WAIT and not _relet_utility_wait(fs):
			continue  # first move-ins run in _run_first_move_ins
		if day < fs.relet_day:
			continue
		if not planner.is_reachable_from_street(pl):
			fs.vacancy = FacilityState.Vacancy.UNREACHABLE
			continue
		if _mark_no_utility(pl.uid, fs):
			continue
		fs.vacancy = FacilityState.Vacancy.RELET_WAIT
		_move_in(pl, fs, fsim)
	_apply_rent_start_stress()
	model.set_population(population())


func _move_in(pl: TowerModel.Placement, fs: FacilityState, fsim: FacilitySim) -> void:
	fs.occupied = true
	fs.tenant_since_day = _now / config.minutes_per_day
	fs.move_in_minute = -1
	fs.vacancy = FacilityState.Vacancy.NONE
	if fsim.sale_price > 0 and not fs.sold:
		fs.sold = true
		var sale: int = roundi(float(fsim.sale_price) * rent_income(pl.uid) * rent_mult_n(pl.uid))
		model.credit(sale)
		settlement.record_apartment_sale(sale)
	for i: int in range(fsim.occupants):
		var p := Person.new()
		p.uid = _next_person_uid
		_next_person_uid += 1
		p.role = fsim.role
		p.home_uid = pl.uid
		p.home_floor = pl.cell.y
		p.home_x = pl.cell.x + (i + 0.5) * pl.width / float(fsim.occupants)
		p.at_floor = p.home_floor
		p.at_x = p.home_x
		p.lane = p.uid % config.lane_count
		p.loc = Person.Loc.OFFSITE  # everyone enters from the street: nobody spawns inside
		p.rest_since = float(_now)
		p.rest_rate_per_hour = _rest_rate(p)
		_persons[p.uid] = p
		_floor_index_dirty = true
		fs.tenants.append(p.uid)
		_schedule_day_events(p, _now / config.minutes_per_day, _now)
		_schedule_late_arrival(p)
		person_spawned.emit(p.uid)


## Workers who move in after today's "arrive" slot but before their "leave" slot still show up for the
## rest of the day (arrive next minute) instead of staying invisible until tomorrow.
func _schedule_late_arrival(p: Person) -> void:
	if p.role == "resident":
		# New residents walk in from the street right at move-in (next minute).
		var rev := Ev.new()
		rev.kind = EvKind.SCHEDULE
		rev.person_uid = p.uid
		rev.label = "arrive"
		_enqueue(_now + 1, rev)
		return
	var day: int = _now / config.minutes_per_day
	var entries: Array[SimConfig.ScheduleEntry] = config.events_for(p.role, config.is_weekend(day))
	var arrive_missed: bool = false
	for i: int in range(entries.size()):
		var t: int = config.event_minute(p.uid, day, i, entries[i])
		if entries[i].event == "arrive" and t <= _now:
			arrive_missed = true
		elif entries[i].event == "leave" and t <= _now:
			return  # the working day is over
	if arrive_missed:
		var ev := Ev.new()
		ev.kind = EvKind.SCHEDULE
		ev.person_uid = p.uid
		ev.label = "arrive"
		_enqueue(_now + 1, ev)


## Re-let delay in days after tenants leave: round(relet_days / demand(level)) (spec m5 3.9; low rent re-lets faster).
## Normal is unchanged. Apartments sell once at move-in, so their rent level only affects sale price.
func relet_delay_days(uid: int) -> int:
	if uid < 0:
		return config.relet_days
	return roundi(float(config.relet_days) / maxf(rent_demand(uid), 0.01))


func _vacate(fs: FacilityState, day: int, placement_uid: int = -1) -> void:
	for uid: int in fs.tenants.duplicate():
		_remove_person(uid)
	fs.tenants.clear()
	fs.occupied = false
	fs.tenant_since_day = -1
	fs.vacancy = FacilityState.Vacancy.RELET_WAIT
	fs.relet_day = day + relet_delay_days(placement_uid)
	fs.red_streak = 0
	fs.grade = FacilityState.Grade.GREY
	model.set_population(population())


func _settle_quarter(day: int) -> void:
	var quarter: int = day / config.days_per_quarter - 1
	var rent_total: int = 0
	var upkeep_total: int = 0
	var leavers: Array[FacilityState] = []
	var green: int = 0
	var rated: int = 0
	for uid: int in _sorted_keys(_states):
		var fs: FacilityState = _states[uid] as FacilityState
		var pl: TowerModel.Placement = _live.get(uid, null) as TowerModel.Placement
		if pl == null:
			continue
		var fsim: FacilitySim = _fsim(pl.def_id)
		var grade: FacilityState.Grade
		var s_add: float = 0.0  # utilities stage B: shortage effects on the evaluation (0 when supply is off)
		var s_pen: float = 0.0
		if supply != null:
			var su: float = supply.shortage_u(uid, supply_meals_active())
			s_add = supply.stress_add(su)
			s_pen = supply.svc_pen(su)
			fs.need_stress = s_add
		if utilities.cfg.enforce:
			fs.utility_stress = _utility_stress_add(fs)
			s_add += fs.utility_stress
		if fsim.is_visit_facility():
			grade = Evaluation.evaluate_visit(fs, config, s_add, s_pen)
		elif fsim.is_hotel():
			grade = Evaluation.evaluate_hotel(fs, config, s_add, s_pen)
		else:
			grade = Evaluation.evaluate(fs, fsim.is_snack_bar(), config, s_add, s_pen)
		var leaves: bool = Evaluation.apply_streak(fs, grade, config)
		if fsim.has_tenants():
			var rent_i: int = Settlement.rent_for(roundi(float(fsim.rent_per_quarter) * rent_income(uid) * rent_mult_n(uid) * _supply_rent_factor(fs)),
					fs.occupied_days, config.days_per_quarter)
			rent_total += rent_i
			_post_income(uid, rent_i)
			if leaves and fs.occupied:
				leavers.append(fs)
		fs.grade = grade
		if grade != FacilityState.Grade.GREY and prestige.content_types.has(pl.def_id):
			rated += 1
			if grade == FacilityState.Grade.GREEN:
				green += 1
		fs.reset_quarter()
	income_last_q = _income_cur
	_income_cur = {}
	var plant_upkeep: int = 0
	var plants: int = 0
	for pl2: TowerModel.Placement in model.placements():
		if _plant_upkeep_waived(pl2.def_id):
			continue
		if pl2.def_id == "recycling_plant":
			plant_upkeep += _fsim(pl2.def_id).upkeep_per_quarter  # the plant itself is not scaled
			if planner.is_reachable_from_street(pl2):
				plants += 1
			continue
		upkeep_total += _fsim(pl2.def_id).upkeep_per_quarter + model.shaft_upkeep(pl2)
	var size_now: float = float(_last_census.get("total", 0))
	upkeep_total = roundi(float(upkeep_total) * VisitModel.upkeep_mult(size_now, plants, config)) + plant_upkeep
	var ledger: Ledger = settlement.close_quarter(quarter, rent_total, upkeep_total, model.take_construction_totals())
	var owed: int = Settlement.amount_to_post(ledger)
	if owed != 0:
		model.credit(owed)
	ledger.closing_funds = model.funds
	for fs3: FacilityState in leavers:
		_vacate(fs3, day, fs3.uid)
	_last_content = Vector2i(green, rated)
	_tier_check(quarter)
	_census_days.clear()
	lifts.reset_quarter_stats()
	quarter_settled.emit(quarter, ledger)


# --- census and tiers ------------------------------------------------------------------

## Last 22:00 census ({day, total, worker, resident, guest, visitor}), empty before the first.
func last_census() -> Dictionary:
	return _last_census


## This quarter's censuses so far.
func census_days() -> Array[Dictionary]:
	return _census_days


## Current tier (1 to 5).
func tier() -> int:
	return tier_state.current


func _take_census(day: int) -> void:
	var c: Dictionary = _count_roles()
	c["day"] = day
	_census_days.append(c)
	_last_census = c
	census_taken.emit(day, c)


## Roster counts by role (workers in occupied offices, residents in occupied apartments, guests booked
## tonight). Staff and guards are never counted; visitors arrive in M5.
func _count_roles() -> Dictionary:
	var workers: int = 0
	var residents: int = 0
	for uid: int in _persons:
		match (_persons[uid] as Person).role:
			"office_worker": workers += 1
			"resident": residents += 1
	var guests: int = _guests_booked_tonight()
	var visitors: int = roundi(config.visitor_pop_weight * float(_visitors_served_day))
	return {"total": workers + residents + guests + visitors, "worker": workers, "resident": residents,
			"guest": guests, "visitor": visitors}


## Hook for the hotel (Part A2): guests holding a booking tonight.
func _guests_booked_tonight() -> int:
	var n: int = 0
	for fs: FacilityState in _states.values():
		if fs.room == FacilityState.Room.BOOKED or fs.room == FacilityState.Room.OCCUPIED:
			n += _fsim(fs.def_id).occupants
	return n


## Quarter figures from the censuses so far: {size, mix} (mix NA with no population). `fallback_live`
## uses the live roster when no census was taken yet (progress queries mid-quarter).
func _census_stats(fallback_live: bool) -> Dictionary:
	var days: Array[Dictionary] = _census_days
	if days.is_empty() and fallback_live:
		days = [_count_roles()]
	if days.is_empty():
		return {"size": 0.0, "mix": PrestigeConfig.NA}
	var total: float = 0.0
	var roles: Dictionary = {"worker": 0.0, "resident": 0.0, "guest": 0.0, "visitor": 0.0}
	for c: Dictionary in days:
		total += float(c["total"])
		for r: String in roles:
			roles[r] = float(roles[r]) + float(c[r])
	var n: float = float(days.size())
	var mean_total: float = total / n
	var mix: float = PrestigeConfig.NA
	if mean_total > 0.0:
		var best: float = 0.0
		for r: String in roles:
			best = maxf(best, float(roles[r]) / n / mean_total)
		mix = best
	return {"size": mean_total, "mix": mix}


func _content_value(green: int, rated: int) -> float:
	return PrestigeConfig.NA if rated <= 0 else float(green) / float(rated)


func _wait_value() -> float:
	var w: float = lifts.lift_wait_peak_avg_s()
	return PrestigeConfig.NA if w < 0.0 else w


## Tier IV build ids that count only when a placement is reachable from the street.
const _REACH_BUILD_IDS: Array[String] = ["clinic", "recycling_plant", "transit_hub", "penthouse_critic"]


func _build_met_map(row: PrestigeConfig.Row) -> Dictionary:
	var present: Dictionary = {}
	for pl: TowerModel.Placement in model.placements():
		present[pl.def_id] = true
	if model.sky_lobby_run_count() > 0:
		present[TowerModel.SKY_LOBBY_ID] = true  # a structure, not a placement (place_sky_run)
	if present.has("security_post") and not security_active():
		present.erase("security_post")
	for pl3: TowerModel.Placement in model.placements():
		if _REACH_BUILD_IDS.has(pl3.def_id) and not _build_reached(pl3) and present.has(pl3.def_id):
			present.erase(pl3.def_id)  # tier IV: placed and reachable (a second, reachable one restores it below)
	for pl4: TowerModel.Placement in model.placements():
		if _REACH_BUILD_IDS.has(pl4.def_id) and _build_reached(pl4):
			present[pl4.def_id] = true
	var out: Dictionary = {}
	for b: String in row.build:
		if b == CriticEvent.PSEUDO_ID:  # a reachable Critic Suite stands and a good review is on record (spec m6 3.6)
			out[b] = present.has(b) and events.critic_good
		else:
			out[b] = present.has(b)
	return out


## Reach rule of a tier build id: a Transit Hub counts by its top floor (-1), every other room by its base.
func _build_reached(pl: TowerModel.Placement) -> bool:
	var d: FacilityDef = model.catalog.get_def(pl.def_id)
	if d != null and bool(d.sim.get("hub", false)):
		return _hub_reached(pl)
	return planner.is_reachable_from_street(pl)


func _all_build_met(row: PrestigeConfig.Row) -> bool:
	for met: Variant in _build_met_map(row).values():
		if not bool(met):
			return false
	return true


## Runs once per quarter after evaluation and settlement (spec 3.2).
func _tier_check(quarter: int) -> void:
	var ts: TierState = tier_state
	if not prestige.loaded:
		return
	var row: PrestigeConfig.Row = prestige.row_for(ts.current + 1)
	_tier_award(quarter, row)
	_landmark_check(quarter)


## FL1 Landmark check at settlement step 8 (after the tier check), spec m7 3.5. Runs from tier IV on.
func _landmark_check(quarter: int) -> void:
	var ts: TierState = tier_state
	if ts.current < 4 or ts.landmark_achieved:
		return
	var size_q: float = float(_census_stats(false)["size"])
	var content: float = _content_value(_last_content.x, _last_content.y)
	var qualify: bool = size_q >= prestige.landmark_size and content != PrestigeConfig.NA \
			and content >= prestige.landmark_content
	ts.landmark_count = ts.landmark_count + 1 if qualify else 0
	if ts.current >= 5 and ts.landmark_count >= prestige.landmark_hold_quarters \
			and sky_lobby_count() >= prestige.landmark_sky_lobbies and garden_ok():
		ts.landmark_achieved = true
		ts.landmark_quarter = quarter
		ts.landmark_ceremony_pending = true  # no grant (GDD 5)


## Sky Lobbies in the tower: each placed run counts once (spec m7 OQ-6 recommended).
func sky_lobby_count() -> int:
	return model.sky_lobby_run_count()


## True when a reached Sky Garden with an express stop stands with its base floor at `garden_min_floor` or above.
func garden_ok() -> bool:
	for pl: TowerModel.Placement in reached_gardens():
		if pl.cell.y >= prestige.landmark_garden_min_floor:
			return true
	return false


## Plays the Landmark ceremony at the ceremony hour; waits for an active major event, at most 60 minutes (OQ-12).
func _run_landmark_ceremony(mod: int) -> void:
	if _ceremony_start < 0:
		if mod != prestige.landmark_ceremony_hour * 60:
			return
		_ceremony_start = _now
	if events.active_major() != null and _now - _ceremony_start < 60:
		return
	_ceremony_start = -1
	tier_state.landmark_ceremony_pending = false
	landmark_ceremony.emit(tier_state.landmark_quarter)


func _tier_award(quarter: int, row: PrestigeConfig.Row) -> void:
	var ts: TierState = tier_state
	if row == null:
		return
	var stats: Dictionary = _census_stats(false)
	var content: float = _content_value(_last_content.x, _last_content.y)
	var wait: float = _wait_value()
	var ok: bool = PrestigeConfig.qualifies(row, float(stats["size"]), content, wait, float(stats["mix"]))
	ts.hold_count = ts.hold_count + 1 if ok else 0
	var build_ok: bool = _all_build_met(row)
	var awarded: bool = ts.hold_count >= prestige.hold_quarters and build_ok
	ts.history.append({"quarter": quarter, "target_tier": row.tier, "size": stats["size"], "content": content,
			"wait": wait, "mix": stats["mix"], "qualifies": ok, "hold_count": ts.hold_count,
			"build_met": build_ok, "awarded": awarded})
	if awarded:
		ts.current = row.tier
		ts.hold_count = 0
		ts.awarded_quarter[row.tier] = quarter
		model.tier = ts.current
		_pending_grant += row.grant
	tier_checked.emit(quarter, ok, ts.hold_count)
	if awarded:
		tier_changed.emit(ts.current, row.grant)


## Progress to the next tier for the Tower report, from live quarter-to-date numbers:
## {tier, next_tier (0 when maxed), hold_count, hold_needed, qualifies, nearest_unmet (row id or ""),
## rows: Array[Dictionary]} where each row is {id, label, current, target, status "green"/"amber"/"red",
## met, na, higher_is_better}; ids are size, content, wait, mix and "build:<facility id>".
## NA values (no data) are PrestigeConfig.NA (-1.0) and the row is red.
func tier_progress() -> Dictionary:
	var out: Dictionary = {"tier": tier_state.current, "next_tier": 0, "hold_count": tier_state.hold_count,
			"hold_needed": prestige.hold_quarters, "qualifies": false, "nearest_unmet": "", "rows": [] as Array[Dictionary]}
	var row: PrestigeConfig.Row = prestige.row_for(tier_state.current + 1) if prestige.loaded else null
	if row == null:
		return out
	out["next_tier"] = row.tier
	var stats: Dictionary = _census_stats(true)
	var green: int = 0
	var rated: int = 0
	for pl: TowerModel.Placement in model.placements():
		var fs: FacilityState = _states.get(pl.uid, null) as FacilityState
		if fs != null and fs.grade != FacilityState.Grade.GREY and prestige.content_types.has(pl.def_id):
			rated += 1
			if fs.grade == FacilityState.Grade.GREEN:
				green += 1
	var content: float = _content_value(green, rated)
	var wait: float = _wait_value()
	var rows: Array[Dictionary] = prestige.requirement_rows(row, float(stats["size"]), content, wait,
			float(stats["mix"]), _build_met_map(row))
	out["rows"] = rows
	out["qualifies"] = PrestigeConfig.qualifies(row, float(stats["size"]), content, wait, float(stats["mix"]))
	var worst: float = -1.0
	for r: Dictionary in rows:
		if bool(r["met"]):
			continue
		# Nearest unmet = smallest relative shortfall; NA counts as full shortfall.
		var target: float = float(r["target"])
		var gap: float = 1.0
		if not bool(r["na"]):
			gap = absf(target - float(r["current"])) / maxf(absf(target), 1.0)
		if worst < 0.0 or gap < worst:
			worst = gap
			out["nearest_unmet"] = r["id"]
	return out


# --- events ----------------------------------------------------------------------------

func _enqueue(minute: int, ev: Ev) -> void:
	var m: int = maxi(minute, maxi(_now, _enq_floor))
	var list: Array = _queue.get(m, [])
	list.append(ev)
	_queue[m] = list


func _process_events(minute: int) -> void:
	var list: Array = _queue.get(minute, [])
	var i: int = 0
	var plans_at_start: int = planner.cold_plan_count
	var budget: int = config.max_cold_plans_per_minute
	while i < list.size():
		var ev: Ev = list[i] as Ev
		if budget > 0 and ev.kind == EvKind.SCHEDULE and planner.cold_plan_count - plans_at_start >= budget:
			_enqueue(minute + 1, ev)  # over the route-search budget: try again next minute
		else:
			_dispatch(ev)
		i += 1
		if i == list.size():
			list = _queue.get(minute, list)
	_queue.erase(minute)


func _dispatch(ev: Ev) -> void:
	if ev.kind == EvKind.VISIT_ARRIVE:
		_on_visit_arrive(ev)
		return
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
			p.buckets.append(Vector2(ev.floor_index, ev.x))
			if p.trip != null:
				p.trip.phase_crowd += maxi(0, n - config.crowd_comfort) * ev.weight
		EvKind.LEG_END:
			_leave_leg_bucket(p, ev.floor_index, ev.x)
		EvKind.PHASE_END:
			_on_phase_end(p, ev)
		EvKind.SERVED:
			_on_served(p, ev)
		EvKind.CLEANED:
			_on_cleaned(p, ev)


func _on_schedule(p: Person, label: String) -> void:
	if p.trip != null:
		return  # still travelling or in a facility: event skipped, not counted
	var t: float = float(_now) + config.departure_offset(p.uid, _now)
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
		"visit_end":
			if p.role == "visitor" and p.guest_phase == 2:
				_visit_end(p, t)
		"checkin":
			if p.guest_phase == 1:
				_apply_rent_start(p)
				_guest_trip(p, t, true)
		"checkout":
			if p.guest_phase == 2:
				_apply_neighbour_stress(p, config.minutes_per_day)
				_guest_trip(p, t, false)


func _begin_event(p: Person, t: float) -> FacilityState:
	var fs: FacilityState = facility_state(p.home_uid)
	if fs != null:
		fs.scheduled += 1
	p.day_trips += 1
	p.stress = stress.recover(p.stress, p.rest_rate_per_hour, t - p.rest_since)
	p.rest_since = t
	return fs


## Copy of a street route with a WALK leg on floor 0 between the street (off the lot edge, `street_approach_cells`
## out) and the lobby entry: prepended when `arriving`, appended when leaving. Added at trip building, not in the
## planner, so route choice and cost stay equivalent. The cached route is not touched.
func with_street_leg(route: RoutePlanner.Route, arriving: bool) -> RoutePlanner.Route:
	var n: float = config.street_approach_cells
	if n <= 0.0:
		return route
	var r := RoutePlanner.Route.new()
	r.ok = route.ok
	r.legs = route.legs.duplicate()
	r.distance_cells = route.distance_cells
	r.stair_floors = route.stair_floors
	r.escalator_floors = route.escalator_floors
	r.lift_legs = route.lift_legs
	r.plan_cost = route.plan_cost
	r.minutes = route.minutes
	r.start_floor = route.start_floor
	r.start_x = route.start_x
	r.end_floor = route.end_floor
	r.end_x = route.end_x
	var entry: float = route.start_x if arriving else route.end_x
	var w: float = float(TowerGrid.LOT_CELLS)
	var outside: float = -n if entry < w * 0.5 else w + n
	var leg := RoutePlanner.Leg.new()
	leg.kind = RoutePlanner.Leg.Kind.WALK
	leg.floor_index = 0
	leg.floor_to = 0
	if arriving:
		leg.x0 = outside
		leg.x1 = entry
		r.legs.push_front(leg)
	else:
		leg.x0 = entry
		leg.x1 = outside
		r.legs.append(leg)
	leg.minutes = absf(leg.x1 - leg.x0) / config.walk_speed
	r.minutes += leg.minutes
	r.distance_cells += absf(leg.x1 - leg.x0)
	return r


func _street_trip(p: Person, t: float, to_home: bool) -> void:
	var fs: FacilityState = _begin_event(p, t)
	var route: RoutePlanner.Route
	if to_home:
		route = null
		var hub: TowerModel.Placement = null
		if p.role != "visitor" or not _is_hub_visitor(p):  # a hub visitor's destination is the hub itself
			hub = _pick_hub(p, int(t) / config.minutes_per_day, int(t))
		if hub != null:
			route = planner.plan(hub_top_floor(hub), hub.cell.x + hub.width * 0.5, p.home_floor, p.home_x)
			if not route.ok:
				route = null
		if route == null:
			route = planner.plan(RoutePlanner.STREET, 0.0, p.home_floor, p.home_x)
	else:
		route = planner.plan(p.home_floor, p.home_x, RoutePlanner.STREET, 0.0)
	if not route.ok:
		_fail_now(p, fs, t)
		return
	route = with_street_leg(route, to_home)
	var trip := Person.Trip.new()
	p.trip = trip
	_moving[p.uid] = VIEW_SPAN_UNKNOWN
	p.trip_id += 1
	if route.lift_legs > 0:
		_start_run(p, route, t, true, to_home)
		return
	var ph: Phase = _walk_route(trip, route, t)
	if trip.segs.is_empty():
		trip.add(Person.State.WALKING, t, t, route.start_floor, route.start_x, route.end_x)
	_emit_phase(p, ph, t, ph.t_end, true, to_home)


## True for a visitor whose destination is a Transit Hub (it walks to the hub's top floor, never via _pick_hub).
func _is_hub_visitor(p: Person) -> bool:
	var fs: FacilityState = facility_state(p.home_uid)
	return fs != null and _fsim(fs.def_id).group == "transit_hub"


func _lunch(p: Person, t: float) -> void:
	var fs: FacilityState = _begin_event(p, t)
	_supply_count(fs, SupplyDemand.MEALS, true)
	var best: TowerModel.Placement = null
	var best_score: float = INF
	var best_wait: float = 0.0
	var best_route_minutes: float = 0.0
	var out_of_reach: bool = false
	for bar: TowerModel.Placement in model.placements():
		var bsim: FacilitySim = _fsim(bar.def_id)
		if not bsim.is_snack_bar():
			continue
		var r: RoutePlanner.Route = planner.plan(p.home_floor, p.home_x, bar.cell.y, RoutePlanner.anchor_x(bar))
		if not r.ok:
			continue
		if config.lunch_trip_max_minutes > 0.0 and r.minutes > config.lunch_trip_max_minutes:
			out_of_reach = true  # reach rule: too far to be offered a seat
			continue
		var wait: float = _seat_pool(bar, bsim).peek_wait(t + r.minutes, config.lunch_minutes)
		if r.minutes + wait < best_score:
			best_score = r.minutes + wait
			best = bar
			best_wait = wait
			best_route_minutes = r.minutes
	if best == null:
		# D2(a): venues exist but none is within reach -> desk lunch, NO stress penalty (height is not a fault).
		_desk_lunch(p, fs, null, not out_of_reach)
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
	_moving[p.uid] = VIEW_SPAN_UNKNOWN
	p.trip_id += 1
	if out_route.lift_legs > 0:
		var run: Run = _start_run(p, out_route, t, false, false, false)
		run.lunch_bar = best.uid
		run.lunch_seat = seat
		run.lunch_x = slot_x
		run.back = back_route
		_run_legs(p, run, t)
		return
	var ph1: Phase = _walk_route(trip, out_route, t)
	if ph1.failed:
		_emit_phase(p, ph1, t, ph1.t_end, false, false)
		return
	_lunch_seated(p, ph1, t, ph1.t_end, best, seat, slot_x, back_route, true)


## The person reached the snack bar at `arrive`: queue for the seat, eat, then walk back.
func _lunch_seated(p: Person, ph: Phase, t0: float, arrive: float, best: TowerModel.Placement,
		seat: int, slot_x: float, back_route: RoutePlanner.Route, emit_legs: bool) -> void:
	var trip: Person.Trip = p.trip
	var fsim: FacilitySim = _fsim(best.def_id)
	var pool: ServerPool = _seat_pool(best, fsim)
	# The seat picked when leaving the desk was only peeked, not booked: by the time a lift run arrives
	# many people may have picked the same seat. Re-pick at arrival and turn away past seat_wait_max.
	seat = pool.best_slot(arrive, config.lunch_minutes)
	if pool.peek_wait(arrive, config.lunch_minutes) > config.seat_wait_max:
		_state_for(best).turned_away += 1  # unserved: demand already counted in _lunch
		p.stress = stress.clamp_stress(p.stress + config.no_lunch_stress)
		p.day_peak = maxf(p.day_peak, p.stress)
		_emit_phase(p, ph, t0, arrive, false, false, emit_legs)
		_begin_route(p, back_route, arrive, true, true)
		return
	var seat_wait: float = pool.reserve_slot(seat, arrive, config.lunch_minutes)
	if seat_wait > 0.0:
		trip.add(Person.State.QUEUING, arrive, arrive + seat_wait, best.cell.y, slot_x, slot_x, best.uid)
		ph.wait += seat_wait
	var start: float = arrive + seat_wait
	_emit_phase(p, ph, t0, start, false, false, emit_legs)
	var finish: float = start + config.lunch_minutes
	trip.add(Person.State.USING, start, finish, best.cell.y, slot_x, slot_x, best.uid)
	var served := Ev.new()
	served.kind = EvKind.SERVED
	served.person_uid = p.uid
	served.trip_id = p.trip_id
	served.fac_uid = best.uid
	_enqueue(_ceil_minute(finish), served)
	_begin_route(p, back_route, finish, true, true)


## Lays a plain route out as one phase, or starts a lift run when it has lift legs.
func _begin_route(p: Person, route: RoutePlanner.Route, t0: float, complete: bool, end_home: bool) -> void:
	if route.lift_legs > 0:
		var run: Run = _start_run(p, route, t0, complete, end_home, false)
		_run_legs(p, run, t0)
		return
	var ph: Phase = _walk_route(p.trip, route, t0)
	_emit_phase(p, ph, t0, ph.t_end, complete, end_home)


func _desk_lunch(p: Person, fs: FacilityState, turned_from: TowerModel.Placement, penalty: bool = true) -> void:
	if turned_from != null:
		var bar_fs: FacilityState = _state_for(turned_from)
		bar_fs.turned_away += 1
	if not penalty and supply != null and fs != null:
		var kind: String = _supply_kind(fs)
		if kind != "":
			supply.reclassify_unreach(fs.uid, kind)
	if penalty:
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
		var hold: float = leg.hold_minutes if leg.hold_minutes > 0.0 else leg.minutes
		var wait: float = pool.peek_wait(t, hold)
		if wait > config.queue_giveup_minutes:
			trip.add(Person.State.QUEUING, t, t + config.queue_giveup_minutes, leg.floor_index,
					leg.x0, leg.x0, leg.stairs_uid)
			ph.wait += config.queue_giveup_minutes
			t += config.queue_giveup_minutes
			ph.failed = true
			break
		pool.reserve(t, hold)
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
func _emit_phase(p: Person, ph: Phase, t0: float, t_end: float, complete: bool, end_home: bool,
		emit_legs: bool = true) -> void:
	var total: float = t_end - t0
	if emit_legs:
		for w: Person.Seg in ph.walks:
			_enqueue_leg(p, w, total)
	var ev := Ev.new()
	ev.kind = EvKind.PHASE_END
	ev.person_uid = p.uid
	ev.trip_id = p.trip_id
	ev.wait = ph.wait
	ev.lift_wait = ph.lift_wait
	ev.ride_stress = ph.ride_stress
	ev.lift_trip = supply != null and ph.lift_trip
	ev.minutes = total
	ev.at = t_end
	ev.failed = ph.failed
	ev.complete = complete
	ev.end_home = end_home
	_enqueue(_ceil_minute(t_end), ev)


## Queues the crowd events of one walking segment; `total` is the phase length used for the weight.
func _enqueue_leg(p: Person, w: Person.Seg, total: float) -> void:
	if w.t1 <= w.t0:
		return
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
	finish.floor_index = w.floor_index
	finish.x = w.x0
	_enqueue(_ceil_minute(w.t1), finish)


func _on_phase_end(p: Person, ev: Ev) -> void:
	var fs: FacilityState = facility_state(p.home_uid)
	if ev.lift_trip and not (supply_config.exclude_event_blocked and _power_out):  # power cut: lifts frozen, not a fault
		_supply_count(fs, SupplyDemand.LIFT, true)
		if not ev.failed and ev.lift_wait <= supply_config.lift_wait_ok_minutes:
			_supply_count(fs, SupplyDemand.LIFT, false)
	var crowd_c: float = p.trip.phase_crowd if p.trip != null else 0.0
	_apply_trip_stress(p, fs, ev.wait, ev.minutes, crowd_c, ev.failed, ev.lift_wait, ev.ride_stress)
	if p.trip != null:
		p.trip.phase_crowd = 0.0
	if ev.failed:
		p.loc = Person.Loc.OFFSITE
	elif ev.complete:
		p.loc = Person.Loc.HOME if ev.end_home else Person.Loc.OFFSITE
		if ev.end_home:
			p.home_since = ev.at
		if fs != null:
			fs.completed += 1
	else:
		return  # lunch: the person is still at the snack bar
	_leave_bucket(p)
	p.trip = null
	_moving.erase(p.uid)
	p.trip_id += 1
	p.rest_since = ev.at
	p.rest_rate_per_hour = _rest_rate(p)
	if p.role == "guest":
		_guest_done(p, ev.failed)
	elif p.role == "visitor":
		_visitor_done(p, ev.failed)
	elif p.role == "critic":
		_critic_done(p, ev.failed, ev.minutes)
	elif p.role == "staff":
		_staff_done(p, ev.failed, float(_now))
	elif p.role == "clerk":
		_clerk_done(p, ev.failed)


func _on_served(p: Person, ev: Ev) -> void:
	var bar_fs: FacilityState = facility_state(ev.fac_uid)
	var bar: TowerModel.Placement = _live.get(ev.fac_uid, null) as TowerModel.Placement
	if bar_fs == null or bar == null:
		return
	bar_fs.served += 1
	_supply_count(facility_state(p.home_uid), SupplyDemand.MEALS, false)
	bar_fs.visit_stress_sum += p.stress  # stress at the end of the visit, before relief
	p.stress = stress.clamp_stress(p.stress - config.lunch_relief)
	if utility_blocked(bar.uid):
		lunch_served.emit(bar.uid, bar.def_id)
		return  # income paused: no sale while power or water is down
	var snack: int = roundi(float(_fsim(bar.def_id).price_per_visit) * rent_income(bar.uid))
	settlement.record_snack_sale(snack)
	_post_income(bar.uid, snack)
	lunch_served.emit(bar.uid, bar.def_id)


func _apply_trip_stress(p: Person, fs: FacilityState, wait: float, trip_min: float,
		crowd_c: float, failed: bool, lift_wait: float = 0.0, ride_stress: float = 0.0) -> void:
	if p.role == "clerk":
		return  # clerks carry no stress and add nothing to their shop's trip statistics
	p.stress = stress.clamp_stress(p.stress + stress.trip_stress(wait - lift_wait, trip_min, crowd_c,
			failed, lift_wait, ride_stress))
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


## Releases every crowd bucket the person is still counted in.
func _leave_bucket(p: Person) -> void:
	for b: Vector2 in p.buckets:
		crowd.leave(int(b.x), b.y)
	p.buckets.clear()


## Releases the bucket of one finished walking leg (the one LEG_START entered at the same floor and x).
func _leave_leg_bucket(p: Person, floor_index: int, x: float) -> void:
	var idx: int = p.buckets.find(Vector2(floor_index, x))
	if idx >= 0:
		crowd.leave(floor_index, x)
		p.buckets.remove_at(idx)


func _abort_trip(p: Person, t: float) -> void:
	_leave_bucket(p)
	_drop_run(p)
	_apply_trip_stress(p, facility_state(p.home_uid), 0.0, 0.0, 0.0, true)
	p.trip = null
	_moving.erase(p.uid)
	p.trip_id += 1
	p.loc = Person.Loc.OFFSITE
	p.rest_since = t
	p.rest_rate_per_hour = _rest_rate(p)
	if p.role == "guest":
		_guest_done(p, true)
	elif p.role == "visitor":
		_visitor_done(p, true)
	elif p.role == "critic":
		_critic_done(p, true, 0.0)
	elif p.role == "staff":
		_staff_done(p, true, t)
	elif p.role == "clerk":
		_clerk_done(p, true)


func _remove_person(uid: int) -> void:
	var p: Person = person(uid)
	if p == null:
		return
	_leave_bucket(p)
	_drop_run(p)
	var fs: FacilityState = facility_state(p.home_uid)
	if fs != null:
		fs.tenants.erase(uid)
	if p.role == "staff" and p.job != 0:
		var jf: FacilityState = facility_state(p.job)
		if jf != null:
			jf.cleaner_uid = 0
			if jf.room == FacilityState.Room.CLEANING:
				jf.room = FacilityState.Room.DIRTY
	if p.role == "visitor":
		_visitor_count -= 1
	if p.role == "clerk":
		_clerk_n -= 1
	if p.role == "guard":
		_guard_n -= 1
	_persons.erase(uid)
	_floor_index_dirty = true
	_moving.erase(uid)
	person_removed.emit(uid)


## True when every unfinished segment of the trip is still physically possible.
func _trip_valid(trip: Person.Trip, t: float) -> bool:
	for s: Person.Seg in trip.segs:
		if s.t1 <= t:
			continue
		if s.fac_uid != 0 and not _live.has(s.fac_uid):
			return false
		var hi: float = float(TowerGrid.LOT_CELLS) - 0.01  # street segments start off the lot
		if s.kind == Person.State.WALKING and not planner.walk_ok(s.floor_index, clampf(s.x0, 0.0, hi), clampf(s.x1, 0.0, hi)):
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
		var fsim: FacilitySim = _fsim(pl.def_id)
		if not fsim.has_tenants() and not fsim.is_hotel():
			fs.tenant_since_day = _now / config.minutes_per_day  # no tenancy: "open since" the first day it has state
		_states[pl.uid] = fs
		_state_keys_dirty = true
	return fs


func _stairs_pool(uid: int) -> ServerPool:
	var pool: ServerPool = _stairs_pools.get(uid, null) as ServerPool
	if pool == null:
		var pl: TowerModel.Placement = _live.get(uid, null) as TowerModel.Placement
		var escalator: bool = pl != null and pl.def_id == RoutePlanner.ESCALATOR_ID
		pool = ServerPool.new(config.escalator_capacity if escalator else config.stairs_capacity)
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


## True for an arrival whose departure jitter offset has not elapsed: still off site, so not drawn
## (otherwise it would stand at the street edge until its walk starts).
func _is_pre_departure(p: Person, t: float) -> bool:
	return p.trip != null and p.loc == Person.Loc.OFFSITE and not p.trip.segs.is_empty() \
			and t < p.trip.segs[0].t0


func _view_of(p: Person, t: float) -> PersonView:
	var v := PersonView.new()
	v.uid = p.uid
	v.role = p.role
	v.lane = p.lane
	v.stress = current_stress(p, t)
	v.tint = stress.tint(v.stress)
	if _is_pre_departure(p, t):
		v.state = Person.State.OFFSITE
		return v
	if p.trip == null:
		if p.loc == Person.Loc.HOME or _is_dwelling_drawn(p) or _is_guest_in_room_drawn(p, t):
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
	if s.kind == Person.State.WALKING and t >= p.trip.end_time():
		# Arrived: the last segment is over but PHASE_END fires on the next minute boundary; do not keep
		# playing the walk cycle on the spot in the meantime.
		v.state = Person.State.USING
	v.x = lerpf(s.x0, s.x1, f)
	v.floor_index = s.floor_index
	v.floor_pos = s.floor_index + f * (s.floor_to - s.floor_index)
	v.facing = signi(roundi(signf(s.x1 - s.x0)))
	v.facility_uid = s.fac_uid
	if s.kind == Person.State.LIFT_WAIT or s.kind == Person.State.LIFT_RIDE:
		v.shaft_uid = s.fac_uid
		if s.kind == Person.State.LIFT_RIDE:
			var car: LiftCar = lifts.rider_car(p.uid)
			if car != null:
				v.car_index = car.idx
				v.floor_pos = lifts.car_floor_pos(car)
				v.floor_index = floori(v.floor_pos)
	return v


# --- lift runs --------------------------------------------------------------------------

## Lift queue colour level of a floor over the last hour (LiftSystem.Level, GREY when nobody boarded).
func lift_overlay_level(floor_index: int) -> LiftSystem.Level:
	return lifts.overlay_level(floor_index, _now)


## Mean lift wait in seconds at a floor over the last hour, -1.0 when nobody boarded there.
func lift_avg_wait_s(floor_index: int) -> float:
	return lifts.floor_avg_wait_s(floor_index, _now)


## Tower-wide mean lift wait in seconds over every floor and shaft within the overlay window (the last
## game hour of boardings), 0.0 when nobody boarded. Sampleable by the tutorial's `wait_improved` check.
func lift_avg_wait_tower_s() -> float:
	return maxf(lifts.tower_avg_wait_s(_now), 0.0)


## True when the facility has a public route from the lobby, as of the last refresh_reachability()
## (false for unknown uids and shafts). Valid for every facility type, unlike FacilityState.unreachable.
func is_facility_reachable(placement_uid: int) -> bool:
	return bool(_reach.get(placement_uid, false))


## Recomputes `reachable` for every non-shaft facility (FacilityState.reachable where a state exists)
## and emits reachability_changed for each flip. Runs on model version changes and every
## REACH_TICK_MINUTES; callable while paused. `FacilityState.unreachable` is still only the 16:00 hotel flag.
func refresh_reachability() -> void:
	if _reach_version == model.version and _reach_planned:
		# Same tower version: the planner answers from its per-version cache, so the answers cannot have
		# changed. Only re-apply them (states may have been created or replaced since the last pass).
		for uid: int in _reach:
			var cached_fs: FacilityState = facility_state(uid)
			if cached_fs != null:
				cached_fs.reachable = bool(_reach[uid])
		return
	_reach_version = model.version
	_reach_planned = true
	var seen: Dictionary = {}
	var changed: Array[Vector2i] = []
	for pl: TowerModel.Placement in model.placements():
		var def: FacilityDef = model.catalog.get_def(pl.def_id)
		if def == null or def.is_shaft():
			continue
		var ok: bool = planner.is_reachable_from_street(pl)
		seen[pl.uid] = ok
		if bool(_reach.get(pl.uid, false)) != ok:
			changed.append(Vector2i(pl.uid, int(ok)))
		var fs: FacilityState = facility_state(pl.uid)
		if fs != null:
			fs.reachable = ok
	_reach = seen
	_update_hub_feed()
	for c: Vector2i in changed:
		reachability_changed.emit(c.x, c.y == 1)


func _drop_run(p: Person) -> void:
	if p.run != null:
		lifts.cancel_ride(p.uid)
		p.run = null


func _start_run(p: Person, route: RoutePlanner.Route, t0: float, complete: bool, end_home: bool,
		go: bool = true) -> Run:
	var run := Run.new()
	run.legs = route.legs.duplicate()
	run.ph = Phase.new()
	run.t0 = t0
	run.complete = complete
	run.end_home = end_home
	run.dest_floor = route.end_floor
	run.dest_x = route.end_x
	run.est_total = maxf(route.minutes, 0.001)
	run.staff = p.role == "staff" or p.role == "clerk"
	run.ph.lift_trip = supply != null and route.lift_legs > 0
	p.run = run
	if go:
		_run_legs(p, run, t0)
	return run


## Lays legs out from run.idx until a lift leg suspends the run (or the route ends).
func _run_legs(p: Person, run: Run, t0: float) -> void:
	var trip: Person.Trip = p.trip
	var ph: Phase = run.ph
	var t: float = t0
	while run.idx < run.legs.size():
		var leg: RoutePlanner.Leg = run.legs[run.idx]
		if leg.kind == RoutePlanner.Leg.Kind.WALK:
			trip.add(Person.State.WALKING, t, t + leg.minutes, leg.floor_index, leg.x0, leg.x1)
			var seg: Person.Seg = trip.segs[trip.segs.size() - 1]
			ph.walks.append(seg)
			_enqueue_leg(p, seg, run.est_total)
			t += leg.minutes
			run.idx += 1
		elif leg.kind == RoutePlanner.Leg.Kind.CLIMB:
			if not _live.has(leg.stairs_uid):
				_run_replan(p, run, t, leg.floor_index, leg.x0)
				return
			var pool: ServerPool = _stairs_pool(leg.stairs_uid)
			var hold: float = leg.hold_minutes if leg.hold_minutes > 0.0 else leg.minutes
			var wait: float = pool.peek_wait(t, hold)
			if wait > config.queue_giveup_minutes:
				trip.add(Person.State.QUEUING, t, t + config.queue_giveup_minutes, leg.floor_index,
						leg.x0, leg.x0, leg.stairs_uid)
				ph.wait += config.queue_giveup_minutes
				_run_finish(p, run, t + config.queue_giveup_minutes, true)
				return
			pool.reserve(t, hold)
			if wait > 0.0:
				trip.add(Person.State.QUEUING, t, t + wait, leg.floor_index, leg.x0, leg.x0, leg.stairs_uid)
				ph.wait += wait
				t += wait
			trip.add(Person.State.CLIMBING, t, t + leg.minutes, leg.floor_index, leg.x0, leg.x0,
					leg.stairs_uid, leg.floor_to)
			t += leg.minutes
			run.idx += 1
		else:
			var join_step: int = ceili(t * config.lifts.steps_per_minute() - 0.000001)
			if not lifts.request_ride(p.uid, leg.shaft_uid, leg.floor_index, leg.floor_to, join_step):
				_run_replan(p, run, t, leg.floor_index, leg.x0)
				return
			trip.add(Person.State.LIFT_WAIT, t, _OPEN_END, leg.floor_index, leg.x0, leg.x0, leg.shaft_uid)
			run.wait_seg = trip.segs[trip.segs.size() - 1]
			run.waiting = true
			run.queue_x = leg.x0
			run.queue_floor = leg.floor_index
			if queue_counts_in_crowd(leg.floor_index, leg.x0):
				crowd.enter(leg.floor_index, leg.x0)
				p.buckets.append(Vector2(leg.floor_index, leg.x0))
			run.shaft_uid = leg.shaft_uid
			return
	_run_finish(p, run, t, false)


## Ends a run: emits the phase end, or (lunch way out) seats the person at the snack bar.
func _run_finish(p: Person, run: Run, t: float, failed: bool) -> void:
	p.run = null
	var ph: Phase = run.ph
	ph.failed = ph.failed or failed
	ph.t_end = t
	if run.lunch_bar != 0 and not ph.failed:
		var bar: TowerModel.Placement = _live.get(run.lunch_bar, null) as TowerModel.Placement
		if bar != null:
			_lunch_seated(p, ph, run.t0, t, bar, run.lunch_seat, run.lunch_x, run.back, false)
			return
		ph.failed = true
	_emit_phase(p, ph, run.t0, t, run.complete if not run.lunch_bar else false,
			run.end_home if not run.lunch_bar else false, false)


## Re-plans from where the person stands to the run's destination (fails after too many tries).
func _run_replan(p: Person, run: Run, t: float, floor_index: int, x: float) -> void:
	run.replans += 1
	if run.replans > _MAX_REPLANS:
		_run_finish(p, run, t, true)
		return
	var r: RoutePlanner.Route = planner.plan(floor_index, x, run.dest_floor, run.dest_x, run.staff)
	if not r.ok:
		_run_finish(p, run, t, true)
		return
	run.legs = r.legs.duplicate()
	run.idx = 0
	_run_legs(p, run, t)


## True when persons queueing for a lift at (floor, x) count in the crowd bucket (FS1): the cell is a structure
## listed in `queue_counts_in_crowd_on` on a sky floor.
func queue_counts_in_crowd(floor_index: int, x: float) -> bool:
	if not model.is_sky_floor(floor_index):
		return false
	return config.queue_counts_in_crowd_on.has(model.structure_at(Vector2i(floori(x), floor_index)))


## Inspector aid (FS1): persons a sky lobby of `cells` cells holds comfortably, `cells * crowd_comfort / crowd_bucket_cells`.
func sky_comfort_capacity(cells: int) -> float:
	return float(cells) * float(config.crowd_comfort) / float(config.crowd_bucket_cells)


func _leave_queue_bucket(p: Person, run: Run) -> void:
	_leave_leg_bucket(p, run.queue_floor, run.queue_x)


func _handle_lift_events() -> void:
	var events: Array[LiftEvent] = lifts.drain_events()
	if events.is_empty():
		return
	_enq_floor = _now + 1  # the current minute's queue was already processed
	var spm: float = float(config.lifts.steps_per_minute())
	var step_min: float = float(config.lifts.step_seconds) / 60.0
	for e: LiftEvent in events:
		lift_event.emit(e)
		var p: Person = person(e.uid)
		if p == null or p.run == null:
			continue
		var run: Run = p.run as Run
		var te: float = float(e.step) / spm
		match e.kind:
			LiftEvent.Kind.BOARDED:
				if not run.waiting or e.shaft_uid != run.shaft_uid:
					continue
				var leg: RoutePlanner.Leg = run.legs[run.idx]
				_leave_queue_bucket(p, run)
				run.wait_seg.t1 = maxf(te, run.wait_seg.t0)
				run.waiting = false
				run.riding = true
				var w: float = e.wait_steps * step_min
				run.ph.lift_wait += w
				run.ph.wait += w
				var ride_sh: LiftShaft = lifts.shaft(run.shaft_uid)
				run.load = float(e.load) / float(ride_sh.car_capacity if ride_sh != null else config.lifts.car_capacity)
				p.trip.add(Person.State.LIFT_RIDE, run.wait_seg.t1, _OPEN_END, e.floor, leg.x0, leg.x0,
						run.shaft_uid, leg.floor_to)
				run.ride_seg = p.trip.segs[p.trip.segs.size() - 1]
			LiftEvent.Kind.ALIGHTED:
				if not run.riding or e.shaft_uid != run.shaft_uid:
					continue
				var leg2: RoutePlanner.Leg = run.legs[run.idx]
				var ta: float = maxf(te, run.ride_seg.t0)
				run.ride_seg.t1 = ta
				run.riding = false
				run.ph.ride_stress += stress.ride_part(e.ride_steps * step_min, run.load)
				if e.floor == leg2.floor_to:
					run.idx += 1
					_run_legs(p, run, ta)
				else:
					_run_replan(p, run, ta, e.floor, leg2.x0)
			LiftEvent.Kind.GAVE_UP:
				if not run.waiting:
					continue
				_leave_queue_bucket(p, run)
				var tg: float = maxf(te, run.wait_seg.t0)
				run.wait_seg.t1 = tg
				run.waiting = false
				run.ph.lift_wait += tg - run.wait_seg.t0
				run.ph.wait += tg - run.wait_seg.t0
				_run_finish(p, run, tg, true)
			LiftEvent.Kind.ABORTED:
				var open_seg: Person.Seg = run.wait_seg if run.waiting else run.ride_seg
				if not (run.waiting or run.riding):
					continue
				if run.waiting:
					_leave_queue_bucket(p, run)
				var tf: float = maxf(te, open_seg.t0)
				open_seg.t1 = tf
				if run.waiting:
					run.ph.lift_wait += tf - open_seg.t0
					run.ph.wait += tf - open_seg.t0
				run.waiting = false
				run.riding = false
				if e.reason == "shaft_removed":
					_run_finish(p, run, tf, true)
				else:
					var leg3: RoutePlanner.Leg = run.legs[run.idx]
					_run_replan(p, run, tf, e.floor, leg3.x0)
	_enq_floor = 0


# --- hotel, cleaning and security (spec m4 3.3 - 3.6) -----------------------------------

## Stay state (FacilityState.Room) of a hotel room, or -1 when the placement has no state yet.
func room_state(placement_uid: int) -> int:
	var fs: FacilityState = facility_state(placement_uid)
	return int(fs.room) if fs != null else -1


## Rooms waiting for a cleaner (state DIRTY).
func dirty_count() -> int:
	var n: int = 0
	for fs: FacilityState in _states.values():
		if fs.room == FacilityState.Room.DIRTY:
			n += 1
	return n


## Person uids of all cleaners (role "staff"), ascending.
func cleaner_ids() -> Array[int]:
	var out: Array[int] = []
	for uid: int in _persons:
		if (_persons[uid] as Person).role == "staff":
			out.append(uid)
	return out


## Dirty rooms no staff route reaches (problem feed), ascending uid.
func unservable_rooms() -> Array[int]:
	var out: Array[int] = []
	for uid: int in _sorted_keys(_states):
		var fs: FacilityState = _states[uid] as FacilityState
		if fs.room == FacilityState.Room.DIRTY and fs.unservable:
			out.append(uid)
	return out


# --- event hooks (spec m6) ---------------------------------------------------------------

## Adds posted income of a placement to this quarter's tally (the last full quarter feeds `income_last_q`).
func _post_income(uid: int, amount: int) -> void:
	if amount != 0:
		_income_cur[uid] = int(_income_cur.get(uid, 0)) + amount


## Income of a placement in the last settled quarter (0 when unknown).
func income_of_last_quarter(uid: int) -> int:
	return int(income_last_q.get(uid, 0))


## Holds `floor_index` closed until `until_min` (the later of two closures wins).
func close_floor_until(floor_index: int, until_min: int) -> void:
	closed_until[floor_index] = maxi(int(closed_until.get(floor_index, 0)), until_min)


## True while the floor is closed by an event (lifts skip it).
func is_floor_closed(floor_index: int) -> bool:
	return _closed_set.has(floor_index)


## Closed floors, ascending.
func closed_floor_list() -> Array[int]:
	var out: Array[int] = []
	for f: Variant in _closed_set:
		out.append(int(f))
	out.sort()
	return out


## Rebuilds the closed set from timed closures and active events; on a change tells the lifts and bumps the model
## `version` once so the planner re-plans (spec m6 3.2).
func refresh_closed_floors() -> void:
	var set: Dictionary = {}
	for f: Variant in closed_until.keys():
		if int(closed_until[f]) > _now:
			set[int(f)] = true
		else:
			closed_until.erase(f)
	for r: EventRecord in events.active():
		for f2: int in r.closed_floors():
			set[f2] = true
	var a: Array = set.keys()
	var b: Array = _closed_set.keys()
	a.sort()
	b.sort()
	if a == b:
		return
	_closed_set = set
	lifts.set_closed_floors(set)
	model.version += 1


## True while a power cut outage is on (cars frozen, escalators slow, lights dim).
func power_out() -> bool:
	return _power_out


## Light level for the view: 1.0 normal, `power_cut.dim_factor` during an outage.
func power_dim_factor() -> float:
	return event_config.ev_float(PowerCutEvent.TYPE, "dim_factor", 0.35) if _power_out else 1.0


## Switches the outage on or off (power cut event): freezes the lifts, drops escalators to stairs speed and bumps
## the model `version` once so the planner re-plans.
func set_power_out(on: bool) -> void:
	if on == _power_out:
		return
	_power_out = on
	lifts.set_offline(on)
	if on:
		_esc_saved_climb = config.escalator_climb_min_floor
		config.escalator_climb_min_floor = event_config.ev_float(PowerCutEvent.TYPE, "escalator_climb_min_floor", config.escalator_climb_min_floor)
	else:
		config.escalator_climb_min_floor = _esc_saved_climb
	model.version += 1


func _reapply_power() -> void:
	var on: bool = false
	for r: EventRecord in events.active_of_type(PowerCutEvent.TYPE):
		on = on or (r as PowerCutEvent).outage_on
	set_power_out(on)


## True when a Plant Room has a public route from the lobby.
func has_plant_room() -> bool:
	for pl: TowerModel.Placement in model.placements():
		if pl.def_id == "plant_room" and planner.is_reachable_from_street(pl):
			return true
	return false


func _track_dirty_since(room_uid: int, dirty: bool) -> void:
	if dirty:
		if not dirty_since.has(room_uid):
			dirty_since[room_uid] = _now
	else:
		dirty_since.erase(room_uid)


## Minutes a hotel room has been dirty (0 when clean; a dirty room first seen now starts counting now).
func dirty_age(room_uid: int) -> int:
	var fs: FacilityState = facility_state(room_uid)
	if fs == null or fs.room != FacilityState.Room.DIRTY:
		return 0
	if not dirty_since.has(room_uid):
		dirty_since[room_uid] = _now
	return _now - int(dirty_since[room_uid])


## Hotel room placements, ascending uid.
func hotel_rooms() -> Array[TowerModel.Placement]:
	var out: Array[TowerModel.Placement] = []
	for pl: TowerModel.Placement in model.placements():
		if _fsim(pl.def_id).is_hotel():
			out.append(pl)
	out.sort_custom(func(a: TowerModel.Placement, b: TowerModel.Placement) -> bool: return a.uid < b.uid)
	return out


## Lost nights on infested rooms since the last call.
func take_pest_lost_nights() -> int:
	var n: int = _pest_lost
	_pest_lost = 0
	return n


## Destroys a placement without refund (fire). Returns false when it is gone or a shaft.
func destroy_facility(uid: int) -> bool:
	var ok: bool = model.destroy_placement(uid)
	if ok:
		sync_with_model()
	return ok


## Security Posts with a public route from the lobby, ascending uid.
func security_posts() -> Array[TowerModel.Placement]:
	var out: Array[TowerModel.Placement] = []
	for pl: TowerModel.Placement in model.placements():
		if pl.def_id == "security_post" and planner.is_reachable_from_street(pl):
			out.append(pl)
	return out


## Spawns the critic (role "critic": not in the census, stress 0, a normal public lift user) at the street,
## bound for the Penthouse. Returns the person uid, or -1 when the Penthouse is gone. A critic with no route
## ends up with `trip == null` (the event scores it 0).
func spawn_critic(penthouse_uid: int) -> int:
	var pl: TowerModel.Placement = _live.get(penthouse_uid, null) as TowerModel.Placement
	if pl == null:
		return -1
	var p := Person.new()
	p.uid = _next_person_uid
	_next_person_uid += 1
	p.role = "critic"
	p.home_uid = pl.uid
	p.home_floor = pl.cell.y
	p.home_x = pl.cell.x + pl.width * 0.5
	p.lane = p.uid % config.lane_count
	p.loc = Person.Loc.OFFSITE
	p.rest_since = float(_now)
	p.rest_rate_per_hour = _rest_rate(p)
	_persons[p.uid] = p
	_floor_index_dirty = true
	person_spawned.emit(p.uid)
	_street_trip(p, float(_now), true)
	model.set_population(population())
	return p.uid


## Removes the critic person (leaves the tower).
func remove_critic(uid: int) -> void:
	if person(uid) != null:
		_remove_person(uid)
		model.set_population(population())


## The critic's trip ended (or failed): tells the active critic event, which scores the visit.
func _critic_done(p: Person, failed: bool, minutes: float) -> void:
	for r: EventRecord in events.active_of_type(CriticEvent.TYPE):
		var rec: CriticEvent = r as CriticEvent
		if rec.critic_uid == p.uid:
			rec.arrived_at(self, events, failed, minutes, _now)


## Critic Suite hook (M6): the room is clean and vacant (a placement with no state yet is a fresh, clean one).
func critic_ready(placement_uid: int) -> bool:
	var fs: FacilityState = facility_state(placement_uid)
	if fs == null:
		return _live.has(placement_uid)
	return fs.room == FacilityState.Room.CLEAN and fs.tenants.is_empty()


## True when a completed Security Post has a public route from the lobby (spec 3.6).
func security_active() -> bool:
	for pl: TowerModel.Placement in model.placements():
		if pl.def_id == "security_post" and planner.is_reachable_from_street(pl):
			return true
	return false


func _in_shift(mod: int) -> bool:
	return mod >= config.shift_from and mod < config.shift_to


## 16:00 booking roll for every hotel room (FH1).
func _run_bookings(day: int) -> void:
	var weekend: bool = config.is_weekend(day)
	for pl: TowerModel.Placement in model.placements():
		var fsim: FacilitySim = _fsim(pl.def_id)
		if not fsim.is_hotel():
			continue
		var fs: FacilityState = _state_for(pl)
		fs.unreachable = not planner.is_reachable_from_street(pl)
		fs.reachable = not fs.unreachable
		if fs.unreachable:
			continue
		if fs.room == FacilityState.Room.CLEAN and _mark_no_utility(pl.uid, fs):
			continue  # no booking while power or water is missing
		if fs.vacancy == FacilityState.Vacancy.NO_UTILITY:
			fs.vacancy = FacilityState.Vacancy.NOT_CHECKED
		var pct: int = mini(100, roundi(float(config.booking_percent(int(fs.grade), weekend)) * rent_demand(pl.uid)))
		if SimHash.hash_range(config.rng_seed, pl.uid, day, config.booking_slot, 100) >= pct:
			continue
		fs.rolls_ok += 1
		if fs.room != FacilityState.Room.CLEAN:
			fs.lost_nights += 1
			if infested_rooms.has(pl.uid):
				_pest_lost += 1
			continue
		fs.booked_nights += 1
		fs.room = FacilityState.Room.BOOKED
		_spawn_guests(pl, fs, fsim, day)
	model.set_population(population())


func _spawn_guests(pl: TowerModel.Placement, fs: FacilityState, fsim: FacilitySim, day: int) -> void:
	var mpd: int = config.minutes_per_day
	fs.tenant_since_day = day
	for i: int in range(fsim.occupants):
		var p := Person.new()
		p.uid = _next_person_uid
		_next_person_uid += 1
		p.role = "guest"
		p.home_uid = pl.uid
		p.home_floor = pl.cell.y
		p.home_x = pl.cell.x + (i + 0.5) * pl.width / float(fsim.occupants)
		p.lane = p.uid % config.lane_count
		p.loc = Person.Loc.OFFSITE
		p.stress = config.guest_start_stress
		p.day_peak = p.stress
		p.guest_phase = 1
		p.rest_since = float(_now)
		p.rest_rate_per_hour = _rest_rate(p)
		_persons[p.uid] = p
		_floor_index_dirty = true
		fs.tenants.append(p.uid)
		var cin := Ev.new()
		cin.kind = EvKind.SCHEDULE
		cin.person_uid = p.uid
		cin.label = "checkin"
		_enqueue(day * mpd + config.checkin_base + config.jitter(p.uid, day, 0, config.checkin_span), cin)
		var cout := Ev.new()
		cout.kind = EvKind.SCHEDULE
		cout.person_uid = p.uid
		cout.label = "checkout"
		_enqueue((day + 1) * mpd + config.checkout_base + config.jitter(p.uid, day + 1, 1, config.checkout_span), cout)
		person_spawned.emit(p.uid)


func _guest_trip(p: Person, t: float, to_room: bool) -> void:
	p.guest_phase = 1 if to_room else 3
	_street_trip(p, t, to_room)
	if p.trip == null:
		_guest_done(p, true)  # no route: the trip failed on the spot


## A guest trip ended (or failed). Check-in success makes the room OCCUPIED; check-out posts the stay.
func _guest_done(p: Person, failed: bool) -> void:
	var fs: FacilityState = facility_state(p.home_uid)
	if p.guest_phase == 1:
		if failed or fs == null:
			if fs != null:
				fs.failed_checkins += 1
			_guest_leave(p, fs)
			if fs != null and fs.tenants.is_empty() and fs.room == FacilityState.Room.BOOKED:
				fs.room = FacilityState.Room.CLEAN
			return
		p.guest_phase = 2
		p.loc = Person.Loc.OFFSITE  # in the room: not drawn
		if fs.room == FacilityState.Room.BOOKED:
			fs.room = FacilityState.Room.OCCUPIED
	elif p.guest_phase == 3:
		if fs != null and fs.room == FacilityState.Room.OCCUPIED:
			var price: int = roundi(float(_fsim(fs.def_id).price_per_night) * rent_income(fs.uid) * rent_mult_n(fs.uid))
			if not utility_blocked(fs.uid):  # income paused while power or water is down
				settlement.record_hotel_stay(price)
				_post_income(fs.uid, price)
			fs.completed_stays += 1
			fs.room = FacilityState.Room.DIRTY
			fs.unservable = false
			if not _supply_clean_excluded(fs.uid):
				_supply_count(fs, SupplyDemand.CLEAN, true)
			room_dirty_changed.emit(fs.uid, true)
		_guest_leave(p, fs)


func _guest_leave(p: Person, fs: FacilityState) -> void:
	if fs != null and p.day_trips > 0:
		fs.samples += 1
		fs.peak_sum += p.day_peak
	_remove_person(p.uid)
	model.set_population(population())


# --- shop clerks (owner request: nobody works in the shops) -----------------------------------

## Minute work: for every staffed facility (`sim.staff` > 0) clerks walk in from the street during the padded
## open stints and walk back out when a stint ends (a gap over `clerk_leave_gap_min` ends it). They use the
## staff graph, are drawn through the normal trip / USING path and are excluded from population and census.
func _run_clerks(day: int, mod: int) -> void:
	var weekend: bool = config.is_weekend(day)
	var have: Dictionary = {}
	if _clerk_n > 0:
		for uid: int in _persons:
			var c: Person = _persons[uid] as Person
			if c.role == "clerk":
				var list: Array = have.get(c.home_uid, [])
				list.append(c)
				have[c.home_uid] = list
	for puid: int in _sorted_keys(_live):
		var pl: TowerModel.Placement = _live[puid] as TowerModel.Placement
		var fsim: FacilitySim = _fsim(pl.def_id)
		if fsim.staff <= 0:
			continue
		var mine: Array = have.get(puid, [])
		if fsim.clerk_present(weekend, mod, config.clerk_lead_min, config.clerk_tail_min, config.clerk_leave_gap_min):
			for _i: int in range(fsim.staff - mine.size()):
				_spawn_clerk(pl, float(_now))
		else:
			for c2: Person in mine:
				if c2.trip == null and c2.job_phase == 0:
					_clerk_leave(c2, float(_now))


func _spawn_clerk(pl: TowerModel.Placement, t: float) -> void:
	var route: RoutePlanner.Route = planner.plan(RoutePlanner.STREET, 0.0, pl.cell.y, RoutePlanner.anchor_x(pl), true)
	if not route.ok:
		return
	var p := Person.new()
	p.uid = _next_person_uid
	_next_person_uid += 1
	p.role = "clerk"
	p.home_uid = pl.uid
	p.home_floor = pl.cell.y
	p.home_x = RoutePlanner.anchor_x(pl)
	p.lane = p.uid % config.lane_count
	p.loc = Person.Loc.OFFSITE
	p.job_phase = 1  # walking in
	p.rest_since = t
	_persons[p.uid] = p
	_clerk_n += 1
	_floor_index_dirty = true
	person_spawned.emit(p.uid)
	_clerk_trip(p, with_street_leg(route, true), t, true)


func _clerk_leave(p: Person, t: float) -> void:
	var route: RoutePlanner.Route = planner.plan(p.home_floor, p.home_x, RoutePlanner.STREET, 0.0, true)
	if not route.ok:
		_remove_person(p.uid)
		return
	p.job_phase = 3  # walking out
	_clerk_trip(p, with_street_leg(route, false), t, false)


## Like `_staff_trip` but with no per-trip stats (`_begin_event`): a clerk is not a tenant.
func _clerk_trip(p: Person, route: RoutePlanner.Route, t: float, end_home: bool) -> void:
	var trip := Person.Trip.new()
	p.trip = trip
	_moving[p.uid] = VIEW_SPAN_UNKNOWN
	p.trip_id += 1
	if route.lift_legs > 0:
		_start_run(p, route, t, true, end_home)
		return
	var ph: Phase = _walk_route(trip, route, t)
	if trip.segs.is_empty():
		trip.add(Person.State.WALKING, t, t, route.start_floor, route.start_x, route.end_x)
	_emit_phase(p, ph, t, ph.t_end, true, end_home)


## A clerk trip ended. Arrived: stands at the room (loc HOME, drawn as USING). Left or failed: gone.
func _clerk_done(p: Person, failed: bool) -> void:
	if failed or p.job_phase == 3:
		_remove_person(p.uid)
		return
	p.job_phase = 0


## Guards (utilities 07 s6): every reachable Security Post keeps `occupants` guards as staff, homed at the Post.
## Guard 0 works the day shift (guard_day_from..guard_day_to), guard 1 the night shift; off shift they are
## OFFSITE. They never join the census, Size, Mix or population, and the M6 fire/scare posts stay presence-based.
func _run_guards(mod: int) -> void:
	var edge: bool = mod == config.guard_day_from or mod == config.guard_day_to
	if _guard_version != model.version or mod == config.tenant_check_minute:
		_guard_version = model.version
		_sync_guards(mod)
	elif edge:
		_apply_guard_shifts(mod)


func _sync_guards(mod: int) -> void:
	for pl: TowerModel.Placement in security_posts():
		var fs: FacilityState = _state_for(pl)
		var want: int = _fsim(pl.def_id).occupants
		while fs.tenants.size() < want:
			var i: int = fs.tenants.size()
			var p := Person.new()
			p.uid = _next_person_uid
			_next_person_uid += 1
			p.role = "guard"
			p.home_uid = pl.uid
			p.home_floor = pl.cell.y
			p.home_x = pl.cell.x + (i + 0.5) * pl.width / float(want)
			p.at_floor = p.home_floor
			p.at_x = p.home_x
			p.lane = p.uid % config.lane_count
			p.rest_since = float(_now)
			p.rest_rate_per_hour = _rest_rate(p)
			p.loc = Person.Loc.HOME if _guard_on_shift(i, mod) else Person.Loc.OFFSITE
			_persons[p.uid] = p
			_guard_n += 1
			_floor_index_dirty = true
			fs.tenants.append(p.uid)
			person_spawned.emit(p.uid)
	_apply_guard_shifts(mod)


## True when guard number `index` of a Post is on shift at minute-of-day `mod` (even index day, odd night).
func _guard_on_shift(index: int, mod: int) -> bool:
	var day_on: bool = mod >= config.guard_day_from and mod < config.guard_day_to
	return day_on if index % 2 == 0 else not day_on


func _apply_guard_shifts(mod: int) -> void:
	for uid: int in _persons:
		var p: Person = _persons[uid] as Person
		if p.role != "guard" or p.trip != null:
			continue
		var fs: FacilityState = facility_state(p.home_uid)
		var idx: int = fs.tenants.find(uid) if fs != null else 0
		var on: bool = _guard_on_shift(maxi(idx, 0), mod)
		var loc: Person.Loc = Person.Loc.HOME if on else Person.Loc.OFFSITE
		if p.loc != loc:
			p.loc = loc
			p.at_floor = p.home_floor
			p.at_x = p.home_x
			_floor_index_dirty = true


func _shift_start() -> void:
	for uid: int in _persons:
		var p: Person = _persons[uid] as Person
		if p.role == "staff" and p.trip == null:
			p.loc = Person.Loc.HOME
			p.at_floor = p.home_floor
			p.at_x = p.home_x


func _shift_end(t: float) -> void:
	_enq_floor = _now + 1
	for uid: int in _persons.keys():
		var p: Person = _persons[uid] as Person
		if p.role != "staff" or p.trip != null or p.job_phase != 0:
			continue
		if _staff_at_home(p):
			p.loc = Person.Loc.OFFSITE
		else:
			_staff_go_home(p, t)
	_enq_floor = 0


func _staff_at_home(p: Person) -> bool:
	return p.at_floor == p.home_floor and absf(p.at_x - p.home_x) < 0.01


func _staff_teleport_home(p: Person) -> void:
	p.at_floor = p.home_floor
	p.at_x = p.home_x
	p.job = 0
	p.job_phase = 0
	p.loc = Person.Loc.HOME if _in_shift(_now % config.minutes_per_day) else Person.Loc.OFFSITE


func _staff_go_home(p: Person, t: float) -> void:
	var route: RoutePlanner.Route = planner.plan(p.at_floor, p.at_x, p.home_floor, p.home_x, true)
	if not route.ok:
		_staff_teleport_home(p)
		return
	_staff_trip(p, route, t, 3)


func _staff_trip(p: Person, route: RoutePlanner.Route, t: float, phase: int) -> void:
	p.job_phase = phase
	_begin_event(p, t)
	var trip := Person.Trip.new()
	p.trip = trip
	_moving[p.uid] = VIEW_SPAN_UNKNOWN
	p.trip_id += 1
	if route.lift_legs > 0:
		_start_run(p, route, t, true, false)
		return
	var ph: Phase = _walk_route(trip, route, t)
	if trip.segs.is_empty():
		trip.add(Person.State.WALKING, t, t, route.start_floor, route.start_x, route.end_x)
	_emit_phase(p, ph, t, ph.t_end, true, false)


## Each shift minute: idle cleaners (uid order) take the nearest unassigned dirty room (floor distance,
## then x distance, then room uid) that a staff route reaches; with no job they walk home.
func _dispatch_cleaners(t: float) -> void:
	if _staff_key != Vector2i(_persons.size(), _next_person_uid):
		_staff_key = Vector2i(_persons.size(), _next_person_uid)
		_staff.clear()
		for uid: int in _persons:
			var sp: Person = _persons[uid] as Person
			if sp.role == "staff":
				_staff.append(sp)
	var idle: Array[Person] = []
	for p: Person in _staff:
		if p.trip == null and p.job_phase == 0 and p.loc == Person.Loc.HOME:
			idle.append(p)
	if idle.is_empty():
		return
	if _state_keys_dirty:
		_state_keys = _sorted_keys(_states)
		_state_keys_dirty = false
	var dirty: Array[FacilityState] = []
	for uid: int in _state_keys:
		var fs: FacilityState = _states[uid] as FacilityState
		if fs.room == FacilityState.Room.DIRTY and fs.cleaner_uid == 0 and _live.has(uid):
			fs.unservable = true
			dirty.append(fs)
	_enq_floor = _now + 1
	for p: Person in idle:
		var best: FacilityState = null
		var best_df: float = INF
		var best_dx: float = INF
		var best_route: RoutePlanner.Route = null
		var best_pri: int = -1
		for fs: FacilityState in dirty:
			if fs.cleaner_uid != 0:
				continue
			var pl: TowerModel.Placement = _live[fs.uid] as TowerModel.Placement
			var ax: float = RoutePlanner.anchor_x(pl)
			var route: RoutePlanner.Route = planner.plan(p.at_floor, p.at_x, pl.cell.y, ax, true)
			if not route.ok:
				continue
			fs.unservable = false
			var df: float = absf(float(pl.cell.y - p.at_floor))
			var dx: float = absf(ax - p.at_x)
			# rush-clean order first, then infested rooms (spec m6 3.5, 3.6), then the nearest
			var pri: int = 2 if (rush_room_uid != 0 and fs.uid == rush_room_uid) else (1 if infested_rooms.has(fs.uid) else 0)
			if best == null or pri > best_pri or (pri == best_pri and (df < best_df or (df == best_df and dx < best_dx))):
				best_pri = pri
				best = fs
				best_df = df
				best_dx = dx
				best_route = route
		if best != null:
			best.cleaner_uid = p.uid
			p.job = best.uid
			_staff_trip(p, best_route, t, 1)
		elif not _staff_at_home(p):
			_staff_go_home(p, t)
	_enq_floor = 0


## A staff trip ended (or failed or was aborted).
func _staff_done(p: Person, failed: bool, t: float) -> void:
	var job_fs: FacilityState = facility_state(p.job) if p.job != 0 else null
	var in_shift: bool = _in_shift(_now % config.minutes_per_day)
	if p.job_phase == 3:
		if failed:
			_staff_teleport_home(p)
			return
		p.at_floor = p.home_floor
		p.at_x = p.home_x
		p.job_phase = 0
		p.loc = Person.Loc.HOME if in_shift else Person.Loc.OFFSITE
		return
	# phase 1 (to the room) or 2 (cleaning, aborted)
	if failed or job_fs == null or (p.job_phase == 1 and job_fs.room != FacilityState.Room.DIRTY):
		var aborted_in_room: bool = p.job_phase == 2  # standing in the room: at_floor/at_x are the room anchor
		if job_fs != null:
			job_fs.cleaner_uid = 0
			if job_fs.room == FacilityState.Room.CLEANING:
				job_fs.room = FacilityState.Room.DIRTY
		if aborted_in_room:
			# People audit fix 1: walk home from the room instead of teleporting (teleport only when no route).
			p.job = 0
			_staff_go_home(p, t)
			return
		_staff_teleport_home(p)
		return
	var pl: TowerModel.Placement = _live.get(p.job, null) as TowerModel.Placement
	if pl == null:
		_staff_teleport_home(p)
		return
	p.at_floor = pl.cell.y
	p.at_x = RoutePlanner.anchor_x(pl)
	job_fs.room = FacilityState.Room.CLEANING
	p.job_phase = 2
	var job_min: int = event_config.ev_int(PestEvent.TYPE, "exterminate_min") if infested_rooms.has(job_fs.uid) else _fsim(job_fs.def_id).clean_minutes
	var finish: float = t + float(job_min)
	var trip := Person.Trip.new()
	trip.add(Person.State.USING, t, finish, pl.cell.y, p.at_x, p.at_x, pl.uid)
	p.trip = trip
	_moving[p.uid] = VIEW_SPAN_UNKNOWN
	p.trip_id += 1
	var ev := Ev.new()
	ev.kind = EvKind.CLEANED
	ev.person_uid = p.uid
	ev.trip_id = p.trip_id
	ev.at = finish
	_enqueue(_ceil_minute(finish), ev)


func _on_cleaned(p: Person, ev: Ev) -> void:
	var fs: FacilityState = facility_state(p.job)
	if fs != null and fs.room == FacilityState.Room.CLEANING:
		if supply != null and not _supply_clean_excluded(fs.uid) and dirty_age(fs.uid) <= supply_config.clean_ok_minutes:
			_supply_count(fs, SupplyDemand.CLEAN, false)
		fs.room = FacilityState.Room.CLEAN
		fs.cleaner_uid = 0
		infested_rooms.erase(fs.uid)
		if fs.uid == rush_room_uid:
			rush_room_uid = 0
		room_dirty_changed.emit(fs.uid, false)
	var crew: FacilityState = facility_state(p.home_uid)
	if crew != null:
		crew.completed += 1
	p.trip = null
	_moving.erase(p.uid)
	p.trip_id += 1
	p.job = 0
	p.job_phase = 0
	p.rest_since = ev.at
	p.rest_rate_per_hour = _rest_rate(p)
	var in_shift: bool = _in_shift(_now % config.minutes_per_day)
	p.loc = Person.Loc.HOME if in_shift else Person.Loc.OFFSITE
	if not in_shift:
		p.loc = Person.Loc.HOME  # still away from the crew room: walks home below
		if _staff_at_home(p):
			p.loc = Person.Loc.OFFSITE
		else:
			_staff_go_home(p, float(_now))


# --- visitors (spec m5 3.5, FV1) ------------------------------------------------------

## Daily roll: decides every visit facility's visits and queues their arrival minutes.
func _roll_visits(day: int) -> void:
	var weekend: bool = config.is_weekend(day)
	var size: float = float(_last_census.get("total", _count_roles()["total"]))
	var spaces_total: int = 0
	var fee_weighted: int = 0
	for pl: TowerModel.Placement in model.placements():
		var cs: FacilitySim = _fsim(pl.def_id)
		if cs.spaces > 0 and planner.is_reachable_from_street(pl):
			spaces_total += cs.spaces
			fee_weighted += roundi(float(cs.spaces * cs.fee_per_visit) * rent_income(pl.uid))
	_park_mult = VisitModel.park_mult(spaces_total, config)
	_park_fee = fee_weighted / spaces_total if spaces_total > 0 else 0
	var mpd: int = config.minutes_per_day
	var garden_slot: int = model.endgame.garden_hash_slot
	for pl2: TowerModel.Placement in model.placements():
		var fsim: FacilitySim = _fsim(pl2.def_id)
		if not fsim.is_visit_facility():
			continue
		var fs: FacilityState = _state_for(pl2)
		var vday: int = VisitModel.v_day(fsim, size, weekend, int(fs.grade), _park_mult, config,
				visit_mult_n(pl2.uid), rent_demand(pl2.uid))
		for w: Dictionary in fsim.windows_for(weekend):
			var n: int = VisitModel.window_visits(fsim, vday, w)
			var from: int = int(w["from"])
			var span: int = int(w["to"]) - from
			for i: int in range(n):
				var ev := Ev.new()
				ev.kind = EvKind.VISIT_ARRIVE
				ev.fac_uid = pl2.uid
				_enqueue(day * mpd + from + SimHash.hash_range(config.rng_seed, pl2.uid, day * 1024 + i,
						garden_slot if fsim.group == "sky_garden" else config.visit_jitter_slot, span), ev)
			fs.wanted += n


## Concurrent visitor cap: visitors_max_concurrent at or below the reference population, growing with the
## same pull factor that scales V_day (so a big tower's extra demand is not all deferred behind a fixed cap;
## QA7 BUG-H3: at pop 600 every sky garden visit was deferred until after its window).
func visitor_cap() -> int:
	var size: float = float(_last_census.get("total", 0))
	return roundi(float(config.visitors_max_concurrent) * maxf(1.0, VisitModel.pull(size, config)))


func _on_visit_arrive(ev: Ev) -> void:
	var pl: TowerModel.Placement = _live.get(ev.fac_uid, null) as TowerModel.Placement
	var fs: FacilityState = facility_state(ev.fac_uid)
	if pl == null or fs == null:
		return  # bulldozed before the visit
	if _visitor_count >= visitor_cap():
		if not ev.failed:
			fs.visits_deferred += 1
			ev.failed = true  # counted once
		_enqueue(_now + 1, ev)
		return
	if not _build_reached(pl):  # a Transit Hub is reached at its top floor (-1), not at its basement anchor
		fs.visits_lost += 1
		return
	if utility_blocked(pl.uid):
		fs.visits_lost += 1  # no visit while power or water is missing
		return
	var p := Person.new()
	p.uid = _next_person_uid
	_next_person_uid += 1
	p.role = "visitor"
	p.home_uid = pl.uid
	p.home_floor = hub_top_floor(pl) if _fsim(pl.def_id).group == "transit_hub" else pl.cell.y  # hub visitors enter at its top floor
	p.home_x = pl.cell.x + pl.width * 0.5
	p.lane = p.uid % config.lane_count
	p.loc = Person.Loc.OFFSITE
	p.stress = 0.0
	p.day_peak = 0.0
	p.guest_phase = 1
	p.rest_since = float(_now)
	p.rest_rate_per_hour = _rest_rate(p)
	_persons[p.uid] = p
	_floor_index_dirty = true
	_visitor_count += 1
	person_spawned.emit(p.uid)
	_apply_rent_start(p)
	_street_trip(p, float(_now), true)
	if p.trip == null:
		_visitor_done(p, true)
	model.set_population(population())


## A visitor trip ended. Phase 1 (to the facility): dwell on success; phase 3 (back): leave.
func _visitor_done(p: Person, failed: bool) -> void:
	var fs: FacilityState = facility_state(p.home_uid)
	if p.guest_phase == 1:
		if failed:
			if fs != null:
				fs.visits_lost += 1
		elif p.stress >= config.visit_giveup_threshold:
			if fs != null:
				fs.visits_gave_up += 1
		else:
			p.guest_phase = 2
			p.loc = Person.Loc.OFFSITE  # inside the facility; drawn via _is_dwelling_visitor, not loc
			_floor_index_dirty = true
			var ev := Ev.new()
			ev.person_uid = p.uid
			ev.label = "visit_end"
			_enqueue(_now + maxi(1, _fsim(fs.def_id).dwell_min), ev)
			return
	_visitor_leave(p, fs)


## Dwell over: income, relief, then the walk back.
func _visit_end(p: Person, t: float) -> void:
	var fs: FacilityState = facility_state(p.home_uid)
	if fs == null:
		return
	var fsim: FacilitySim = _fsim(fs.def_id)
	fs.visits_served += 1
	_visitors_served_day += 1
	var visit_sale: int = roundi(float(fsim.price_per_visit) * rent_income(fs.uid))
	if not utility_blocked(fs.uid):  # income paused while power or water is down
		settlement.record_visit_sale(visit_sale)
		_post_income(fs.uid, visit_sale)
	_apply_neighbour_stress(p, fsim.dwell_min)
	_park_acc += (1.0 - 1.0 / _park_mult) * float(_park_fee)
	if _park_acc >= 1.0:
		var whole: int = floori(_park_acc)
		settlement.record_parking_fee(whole)
		_park_acc -= float(whole)
	p.stress = stress.clamp_stress(p.stress - fsim.relief)
	p.guest_phase = 3
	_floor_index_dirty = true
	_street_trip(p, t, false)
	if p.trip == null:
		_visitor_done(p, true)


func _visitor_leave(p: Person, fs: FacilityState) -> void:
	if fs != null:
		fs.samples += 1
		fs.peak_sum += p.day_peak
	_remove_person(p.uid)
	model.set_population(population())


# --- neighbours and rent levels (spec m5 3.8, 3.9) --------------------------------------

## Hook: the one stress-change function. Recovers the person to now (unless travelling), adds `amount`,
## clamps to 0-100. `tag` is "neighbour", "rent", "service" or "crowd" (informational; wishes read the tag).
func apply_stress_delta(p: Person, amount: float, _tag: String) -> void:
	var t: float = float(_now)
	if p.trip == null:
		p.stress = stress.recover(p.stress, p.rest_rate_per_hour, t - p.rest_since)
		p.rest_since = t
	p.stress = stress.clamp_stress(p.stress + amount)
	p.day_peak = maxf(p.day_peak, p.stress)


## True when neighbour effects apply (tier III or above).
func neighbours_active() -> bool:
	return model.tier >= neighbours.active_from_tier


## FN1 (D, L) of a placement as a Vector2 (zero while inactive or unknown).
func neighbour_dl(uid: int) -> Vector2:
	if not neighbours_active():
		return Vector2.ZERO
	_refresh_neighbours()
	return _nb_cache.get(uid, Vector2.ZERO) as Vector2


func rent_mult_n(uid: int) -> float:
	var dl: Vector2 = neighbour_dl(uid)
	return neighbours.rent_mult(dl.x, dl.y) if neighbours_active() else 1.0


func visit_mult_n(uid: int) -> float:
	var dl: Vector2 = neighbour_dl(uid)
	return neighbours.visit_mult(dl.x, dl.y) if neighbours_active() else 1.0


func rent_level(uid: int) -> String:
	return model.rent_level(uid)


func set_rent_level(uid: int, level: String) -> bool:
	return model.set_rent_level(uid, level)


func rent_income(uid: int) -> float:
	return rent_levels.income(model.rent_level(uid))


func rent_demand(uid: int) -> float:
	return rent_levels.demand(model.rent_level(uid))


## Sorted uids of placements the owner dislikes (strength below 0, weight above 0). Empty before tier III.
func neighbour_dislikes(uid: int) -> Array[int]:
	return _neighbour_uids(uid, true)


## Sorted uids of placements the owner likes. Empty before tier III.
func neighbour_likes(uid: int) -> Array[int]:
	return _neighbour_uids(uid, false)


## Info panel summary: {active, d, l, stress_per_day (480 min), rent_mult, visit_mult,
## dislikes: [{uid, def_id, strength, weight, effect}], likes: [...]} with effect = |strength| * weight
## (positive numbers in both lists). Sorted by uid.
func neighbour_summary(uid: int) -> Dictionary:
	var out: Dictionary = {"active": neighbours_active(), "d": 0.0, "l": 0.0, "stress_per_day": 0.0,
			"rent_mult": 1.0, "visit_mult": 1.0, "dislikes": [], "likes": []}
	var owner: TowerModel.Placement = model.placement(uid)
	if owner == null or not neighbours_active():
		return out
	var dl: Vector2 = neighbour_dl(uid)
	out["d"] = dl.x
	out["l"] = dl.y
	out["stress_per_day"] = neighbours.stress_day(dl.x, dl.y, neighbours.exposure_cap_min)
	out["rent_mult"] = neighbours.rent_mult(dl.x, dl.y)
	out["visit_mult"] = neighbours.visit_mult(dl.x, dl.y)
	var og: String = _group(owner)
	for other: TowerModel.Placement in model.placements():
		if other.uid == uid:
			continue
		var s: int = neighbours.strength(og, _group(other))
		var w: float = _nb_weight(owner, other)
		if s == 0 or w <= 0.0:
			continue
		var row: Dictionary = {"uid": other.uid, "def_id": other.def_id, "strength": s, "weight": w,
				"effect": absf(float(s)) * w}
		(out["dislikes"] if s < 0 else out["likes"]).append(row)
	return out


## Read-only: sorted uids of placements within `floors` rows and `cells` columns (edge to edge) of `uid`,
## optionally only those of neighbour group `group`.
func facilities_within(uid: int, floors: int, cells: int, group: String = "") -> Array[int]:
	var out: Array[int] = []
	var a: TowerModel.Placement = model.placement(uid)
	if a == null:
		return out
	for b: TowerModel.Placement in model.placements():
		if b.uid == uid or (group != "" and _group(b) != group):
			continue
		var row_dist: int = maxi(0, maxi(a.cell.y - (b.cell.y + b.floors_tall - 1), b.cell.y - (a.cell.y + a.floors_tall - 1)))
		var gap: int = maxi(0, maxi(a.cell.x - (b.cell.x + b.width), b.cell.x - (a.cell.x + a.width)))
		if row_dist <= floors and gap <= cells:
			out.append(b.uid)
	return out


## Read-only index: tenant/guest/visitor person uids of a facility (visitors only while present).
func facility_occupants(uid: int) -> Array[int]:
	var out: Array[int] = []
	for puid: int in _persons:
		if (_persons[puid] as Person).home_uid == uid:
			out.append(puid)
	return out


func _group(pl: TowerModel.Placement) -> String:
	return neighbours.group_of(pl.def_id, _fsim(pl.def_id).group)


func _nb_weight(a: TowerModel.Placement, b: TowerModel.Placement) -> float:
	return neighbours.weight(a.cell.x, a.width, a.cell.y, a.cell.y + a.floors_tall - 1,
			b.cell.x, b.width, b.cell.y, b.cell.y + b.floors_tall - 1)


func _neighbour_uids(uid: int, dislikes: bool) -> Array[int]:
	var out: Array[int] = []
	var owner: TowerModel.Placement = model.placement(uid)
	if owner == null or not neighbours_active():
		return out
	var og: String = _group(owner)
	for other: TowerModel.Placement in model.placements():
		if other.uid == uid:
			continue
		var s: int = neighbours.strength(og, _group(other))
		if (s < 0) == dislikes and s != 0 and _nb_weight(owner, other) > 0.0:
			out.append(other.uid)
	return out


## Rebuilds every (D, L) when the model version changed (edits only, never per minute).
func _refresh_neighbours() -> void:
	if _nb_version == model.version:
		return
	_nb_version = model.version
	_nb_cache.clear()
	var all: Array[TowerModel.Placement] = model.placements()
	for a: TowerModel.Placement in all:
		var ag: String = _group(a)
		var d: float = 0.0
		var l: float = 0.0
		for b: TowerModel.Placement in all:
			if a.uid == b.uid:
				continue
			var s: int = neighbours.strength(ag, _group(b))
			if s == 0:
				continue
			var w: float = _nb_weight(a, b)
			if s < 0:
				d += float(-s) * w
			else:
				l += float(s) * w
		_nb_cache[a.uid] = Vector2(minf(d, neighbours.dislike_cap), minf(l, neighbours.like_cap))


## FN2 daily stress for a person leaving their unit (no-op before tier III).
func _apply_neighbour_stress(p: Person, exposure_min: int) -> void:
	if not neighbours_active():
		return
	var dl: Vector2 = neighbour_dl(p.home_uid)
	var amount: float = neighbours.stress_day(dl.x, dl.y, exposure_min)
	if amount != 0.0:
		apply_stress_delta(p, amount, "neighbour")


func _apply_neighbour_stress_tenants() -> void:
	if not neighbours_active():
		return
	for uid: int in _persons:
		var p: Person = _persons[uid] as Person
		if p.role == "office_worker" or p.role == "resident":
			_apply_neighbour_stress(p, neighbours.exposure_cap_min)


## Start-of-stay or start-of-day stress of the home placement's rent level (0 for normal).
func _apply_rent_start(p: Person) -> void:
	var delta: float = rent_levels.start_stress(model.rent_level(p.home_uid))
	if delta != 0.0:
		apply_stress_delta(p, delta, "rent")


func _apply_rent_start_stress() -> void:
	for uid: int in _persons:
		var p: Person = _persons[uid] as Person
		if p.role == "office_worker" or p.role == "resident":
			_apply_rent_start(p)


# --- save state --------------------------------------------------------------------------

static func _num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


## Save state as JSON-safe data: clock, settlement, tier state, scalar counters and the census
## history, plus the people (persons, event queue, uid counter, crowd map), lifts and facility
## sections from the `_people_to_dict`, `_lifts_to_dict` and `_facilities_to_dict` hooks. There is no
## RNG state: all randomness is `SimHash` of config.rng_seed. The route planner and stress model are
## derived from the model and config.
func to_dict() -> Dictionary:
	var out: Dictionary = _to_dict_core()
	if supply != null and not supply.is_empty():  # optional key: nothing new is written when disabled
		out["supply_demand"] = supply.to_dict()
	if grandfather_until_day >= 0:  # optional key: nothing new is written without a grandfather window
		out["grandfather_until_day"] = grandfather_until_day
	return out


func _to_dict_core() -> Dictionary:
	return {"clock": clock.to_dict(), "settlement": settlement.to_dict(),
			"tier_state": tier_state.to_dict(), "now": _now,
			"census_days": _census_days_to_array(), "last_census": _census_to_dict(_last_census),
			"pending_grant": _pending_grant, "last_content": [_last_content.x, _last_content.y],
			"enq_floor": _enq_floor, "events": events.to_dict(), "event_log": event_log.to_dict(),
			"problem_feed": problem_feed.to_dict(), "event_state": _event_state_to_dict(),
			"people": _people_to_dict(), "lifts": _lifts_to_dict(), "facilities": _facilities_to_dict()}


## Restores `to_dict()` data. Returns false on malformed data and leaves the simulation as it was
## (own fields are validated first; if a sub-section then refuses, everything is rolled back).
func load_dict(d: Dictionary) -> bool:
	for key: String in ["clock", "settlement", "tier_state", "last_census", "people", "lifts", "facilities"]:
		if not (d.get(key) is Dictionary):
			return false
	for key: String in ["census_days", "last_content"]:
		if not (d.get(key) is Array):
			return false
	for key: String in ["now", "pending_grant", "enq_floor"]:
		if not _num(d.get(key)):
			return false
	var lc: Array = d["last_content"]
	if lc.size() != 2 or not _num(lc[0]) or not _num(lc[1]):
		return false
	var days: Array[Dictionary] = []
	for row: Variant in d["census_days"]:
		if not (row is Dictionary) or not _census_valid(row):
			return false
		days.append(_census_to_dict(row))
	if not (d["last_census"] as Dictionary).is_empty() and not _census_valid(d["last_census"]):
		return false
	for key: String in ["events", "event_log", "problem_feed"]:  # optional: saves from before M6 have none
		if d.has(key) and not (d[key] is Dictionary):
			return false
	var ev_backup: Dictionary = {"events": events.to_dict(), "event_log": event_log.to_dict(),
			"problem_feed": problem_feed.to_dict()}
	var backup: Dictionary = {"clock": clock.to_dict(), "settlement": settlement.to_dict(),
			"tier_state": tier_state.to_dict(), "people": _people_to_dict(),
			"lifts": _lifts_to_dict(), "facilities": _facilities_to_dict()}
	if supply != null:
		supply.load_dict(d["supply_demand"] as Dictionary if d.get("supply_demand") is Dictionary else {})
	var ok: bool = clock.load_dict(d["clock"]) and settlement.load_dict(d["settlement"]) \
			and tier_state.load_dict(d["tier_state"]) and _people_load_dict(d["people"]) \
			and _lifts_load_dict(d["lifts"]) and _facilities_load_dict(d["facilities"])
	if ok and d.has("events"):
		ok = events.load_dict(d["events"]) and event_log.load_dict(d.get("event_log", {"rows": []})) \
				and problem_feed.load_dict(d.get("problem_feed", {"entries": []}))
		if not ok:
			events.load_dict(ev_backup["events"])
			event_log.load_dict(ev_backup["event_log"])
			problem_feed.load_dict(ev_backup["problem_feed"])
	if not ok:
		clock.load_dict(backup["clock"])
		settlement.load_dict(backup["settlement"])
		tier_state.load_dict(backup["tier_state"])
		_people_load_dict(backup["people"])
		_lifts_load_dict(backup["lifts"])
		_facilities_load_dict(backup["facilities"])
		return false
	_now = int(d["now"])
	grandfather_until_day = int(d["grandfather_until_day"]) if _num(d.get("grandfather_until_day")) else -1
	_census_days = days
	_last_census = _census_to_dict(d["last_census"])
	_pending_grant = int(d["pending_grant"])
	_last_content = Vector2i(int(lc[0]), int(lc[1]))
	_enq_floor = int(d["enq_floor"])
	_event_state_load(d.get("event_state"))
	_reapply_power()
	_closed_set = {}
	refresh_closed_floors()
	return true


## Opens the grandfather window (ADR-0001 s4): rooms present when a pre-lines save gains `lines` count as
## served for `grandfather_days` days. Dead path while old saves are refused; kept for a future migration.
func start_grandfather() -> void:
	grandfather_until_day = _now / config.minutes_per_day + utilities.cfg.grandfather_days


func _event_state_to_dict() -> Dictionary:
	return {"income_last_q": _pairs(income_last_q), "income_cur": _pairs(_income_cur), "closed_until": _pairs(closed_until)}


static func _pairs(d: Dictionary) -> Array:
	var keys: Array = d.keys()
	keys.sort()
	var out: Array = []
	for k: Variant in keys:
		out.append([int(k), int(d[k])])
	return out


static func _unpairs(rows: Variant) -> Variant:
	var out: Dictionary = {}
	if not (rows is Array):
		return null
	for r: Variant in rows:
		if not (r is Array) or (r as Array).size() != 2 or not StateIO.is_num(r[0]) or not StateIO.is_num(r[1]):
			return null
		out[int(r[0])] = int(r[1])
	return out


func _event_state_load(d: Variant) -> void:
	income_last_q = {}
	_income_cur = {}
	closed_until = {}
	if not (d is Dictionary):
		return
	var a: Variant = _unpairs(d.get("income_last_q"))
	var b: Variant = _unpairs(d.get("income_cur"))
	var c: Variant = _unpairs(d.get("closed_until"))
	if a != null and b != null and c != null:
		income_last_q = a
		_income_cur = b
		closed_until = c


func _census_valid(c: Dictionary) -> bool:
	for k: String in ["day", "total", "worker", "resident", "guest", "visitor"]:
		if not _num(c.get(k)):
			return false
	return true


func _census_to_dict(c: Dictionary) -> Dictionary:
	if c.is_empty():
		return {}
	var out: Dictionary = {}
	for k: String in ["day", "total", "worker", "resident", "guest", "visitor"]:
		out[k] = int(c.get(k, 0))
	return out


func _census_days_to_array() -> Array:
	var out: Array = []
	for c: Dictionary in _census_days:
		out.append(_census_to_dict(c))
	return out


# --- save / load of people, lifts and facilities (SaveSystem sections) -------------------------

const _EV_NUMS: Array = ["kind", "person_uid", "trip_id", "floor_index", "x", "weight", "wait", "minutes", "at",
		"fac_uid", "lift_wait", "ride_stress"]


func _ev_to_dict(ev: Ev) -> Dictionary:
	var out: Dictionary = {"kind": int(ev.kind), "person_uid": ev.person_uid, "trip_id": ev.trip_id, "label": ev.label,
			"floor_index": ev.floor_index, "x": ev.x, "weight": ev.weight, "wait": ev.wait,
			"minutes": ev.minutes, "at": ev.at, "failed": ev.failed, "complete": ev.complete,
			"end_home": ev.end_home, "fac_uid": ev.fac_uid, "lift_wait": ev.lift_wait,
			"ride_stress": ev.ride_stress}
	if ev.lift_trip:
		out["lift_trip"] = true
	return out


func _ev_from_dict(d: Variant) -> Ev:
	if not (d is Dictionary):
		return null
	var dd: Dictionary = d
	if not StateIO.nums(dd, _EV_NUMS) or not StateIO.has_str(dd, "label"):
		return null
	for k: String in ["failed", "complete", "end_home"]:
		if not StateIO.has_bool(dd, k):
			return null
	if int(dd["kind"]) < 0 or int(dd["kind"]) > int(EvKind.VISIT_ARRIVE):
		return null
	var ev := Ev.new()
	ev.kind = int(dd["kind"]) as EvKind
	ev.person_uid = int(dd["person_uid"])
	ev.trip_id = int(dd["trip_id"])
	ev.label = String(dd["label"])
	ev.floor_index = int(dd["floor_index"])
	ev.x = float(dd["x"])
	ev.weight = float(dd["weight"])
	ev.wait = float(dd["wait"])
	ev.minutes = float(dd["minutes"])
	ev.at = float(dd["at"])
	ev.failed = bool(dd["failed"])
	ev.complete = bool(dd["complete"])
	ev.end_home = bool(dd["end_home"])
	ev.fac_uid = int(dd["fac_uid"])
	ev.lift_wait = float(dd["lift_wait"])
	ev.ride_stress = float(dd["ride_stress"])
	ev.lift_trip = bool(dd.get("lift_trip", false))
	return ev


func _seg_ref(trip: Person.Trip, seg: Person.Seg) -> Variant:
	if seg == null:
		return null
	if trip != null:
		var i: int = trip.segs.find(seg)
		if i >= 0:
			return i
	return seg.to_dict()


func _seg_unref(trip: Person.Trip, v: Variant, ok: Array) -> Person.Seg:
	if v == null:
		return null
	if v is Dictionary:
		var s: Person.Seg = Person.Seg.from_dict(v as Dictionary)
		ok[0] = ok[0] and s != null
		return s
	if StateIO.is_num(v) and trip != null and int(v) >= 0 and int(v) < trip.segs.size():
		return trip.segs[int(v)]
	ok[0] = false
	return null


func _run_to_dict(run: Run, trip: Person.Trip) -> Dictionary:
	var legs: Array = []
	for l: RoutePlanner.Leg in run.legs:
		legs.append(l.to_dict())
	var ph: Variant = null
	if run.ph != null:
		var walks: Array = []
		for w: Person.Seg in run.ph.walks:
			walks.append(w.to_dict())
		ph = {"t_end": run.ph.t_end, "wait": run.ph.wait, "failed": run.ph.failed, "walks": walks,
				"lift_wait": run.ph.lift_wait, "ride_stress": run.ph.ride_stress}
		if run.ph.lift_trip:
			(ph as Dictionary)["lift_trip"] = true
	return {"legs": legs, "idx": run.idx, "ph": ph, "t0": run.t0, "complete": run.complete,
			"end_home": run.end_home, "dest_floor": run.dest_floor, "dest_x": run.dest_x,
			"est_total": run.est_total, "waiting": run.waiting, "riding": run.riding,
			"wait_seg": _seg_ref(trip, run.wait_seg), "ride_seg": _seg_ref(trip, run.ride_seg),
			"shaft_uid": run.shaft_uid, "load": run.load, "replans": run.replans,
			"lunch_bar": run.lunch_bar, "lunch_seat": run.lunch_seat, "lunch_x": run.lunch_x,
			"back": run.back.to_dict() if run.back != null else null, "staff": run.staff}


func _run_from_dict(d: Variant, trip: Person.Trip) -> Variant:
	if not (d is Dictionary):
		return null
	var dd: Dictionary = d
	if not StateIO.nums(dd, ["idx", "t0", "dest_floor", "dest_x", "est_total", "shaft_uid", "load", "replans",
			"lunch_bar", "lunch_seat", "lunch_x"]) or not StateIO.has_arr(dd, "legs"):
		return null
	for k: String in ["complete", "end_home", "waiting", "riding", "staff"]:
		if not StateIO.has_bool(dd, k):
			return null
	if not dd.has("ph") or not dd.has("back") or not dd.has("wait_seg") or not dd.has("ride_seg"):
		return null
	var run := Run.new()
	for row: Variant in dd["legs"]:
		var leg: RoutePlanner.Leg = RoutePlanner.Leg.from_dict(row as Dictionary) if row is Dictionary else null
		if leg == null:
			return null
		run.legs.append(leg)
	if dd["ph"] != null:
		var pd: Variant = dd["ph"]
		if not (pd is Dictionary) or not StateIO.nums(pd, ["t_end", "wait", "lift_wait", "ride_stress"]) \
				or not StateIO.has_bool(pd, "failed") or not StateIO.has_arr(pd, "walks"):
			return null
		var ph := Phase.new()
		ph.t_end = float(pd["t_end"])
		ph.wait = float(pd["wait"])
		ph.failed = bool(pd["failed"])
		ph.lift_wait = float(pd["lift_wait"])
		ph.ride_stress = float(pd["ride_stress"])
		ph.lift_trip = bool(pd.get("lift_trip", false))
		for w: Variant in pd["walks"]:
			var seg: Person.Seg = Person.Seg.from_dict(w as Dictionary) if w is Dictionary else null
			if seg == null:
				return null
			ph.walks.append(seg)
		run.ph = ph
	if dd["back"] != null:
		var br: RoutePlanner.Route = RoutePlanner.Route.from_dict(dd["back"] as Dictionary) \
				if dd["back"] is Dictionary else null
		if br == null:
			return null
		run.back = br
	var ok: Array = [true]
	run.wait_seg = _seg_unref(trip, dd["wait_seg"], ok)
	run.ride_seg = _seg_unref(trip, dd["ride_seg"], ok)
	if not ok[0]:
		return null
	run.idx = int(dd["idx"])
	run.t0 = float(dd["t0"])
	run.complete = bool(dd["complete"])
	run.end_home = bool(dd["end_home"])
	run.dest_floor = int(dd["dest_floor"])
	run.dest_x = float(dd["dest_x"])
	run.est_total = float(dd["est_total"])
	run.waiting = bool(dd["waiting"])
	run.riding = bool(dd["riding"])
	run.shaft_uid = int(dd["shaft_uid"])
	run.load = float(dd["load"])
	run.replans = int(dd["replans"])
	run.lunch_bar = int(dd["lunch_bar"])
	run.lunch_seat = int(dd["lunch_seat"])
	run.lunch_x = float(dd["lunch_x"])
	run.staff = bool(dd["staff"])
	return run


## Save data of everybody: persons (with their lift runs), the event queue, the uid counter and the
## crowd map. JSON safe, ascending uid / minute order.
func _people_to_dict() -> Dictionary:
	var rows: Array = []
	for uid: int in _sorted_keys(_persons):
		var p: Person = _persons[uid] as Person
		var row: Dictionary = p.to_dict()
		row["run"] = _run_to_dict(p.run as Run, p.trip) if p.run != null else null
		rows.append(row)
	var queue: Array = []
	for minute: int in _sorted_keys(_queue):
		var evs: Array = []
		for ev: Ev in _queue[minute] as Array:
			evs.append(_ev_to_dict(ev))
		queue.append([minute, evs])
	return {"next_person_uid": _next_person_uid, "persons": rows, "queue": queue, "crowd": crowd.to_dict()}


## Restores people from `_people_to_dict()` data, updates the model population. False and
## unchanged when malformed.
func _people_load_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, ["next_person_uid"]) or not StateIO.has_arr(d, "persons") \
			or not StateIO.has_arr(d, "queue") or not StateIO.has_dict(d, "crowd"):
		return false
	var new_persons: Dictionary = {}
	var max_uid: int = 0
	for row: Variant in d["persons"]:
		if not (row is Dictionary) or not (row as Dictionary).has("run"):
			return false
		var p := Person.new()
		if not p.load_dict(row as Dictionary) or new_persons.has(p.uid):
			return false
		if row["run"] != null:
			var run: Variant = _run_from_dict(row["run"], p.trip)
			if run == null:
				return false
			p.run = run as Run
		new_persons[p.uid] = p
		max_uid = maxi(max_uid, p.uid)
	if int(d["next_person_uid"]) <= max_uid:
		return false
	var new_queue: Dictionary = {}
	for row2: Variant in d["queue"]:
		if not (row2 is Array) or (row2 as Array).size() != 2 or not StateIO.is_num(row2[0]) \
				or not (row2[1] is Array):
			return false
		var list: Array = []
		for e: Variant in row2[1]:
			var ev: Ev = _ev_from_dict(e)
			if ev == null:
				return false
			list.append(ev)
		new_queue[int(row2[0])] = list
	var new_crowd := CrowdMap.new(config.crowd_bucket_cells)
	if not new_crowd.load_dict(d["crowd"] as Dictionary):
		return false
	_persons = new_persons
	_staff_key = Vector2i(-1, -1)
	_clerk_n = 0
	_guard_n = 0
	_guard_version = -1
	for cp: Person in new_persons.values():
		if cp.role == "clerk":
			_clerk_n += 1
		elif cp.role == "guard":
			_guard_n += 1
	_floor_index_dirty = true
	_queue = new_queue
	_next_person_uid = int(d["next_person_uid"])
	crowd = new_crowd
	model.set_population(population())
	return true


## Save data of the lift shafts, cars, queues and ride bookkeeping.
func _lifts_to_dict() -> Dictionary:
	return lifts.to_dict()


## Restores the lifts. False and unchanged when malformed.
func _lifts_load_dict(d: Dictionary) -> bool:
	return lifts.load_dict(d)


## Save data of per-facility state (tenancy, counters, grade) and the stairs / snack-bar seat pools.
func _facilities_to_dict() -> Dictionary:
	var rows: Array = []
	for uid: int in _sorted_keys(_states):
		rows.append([uid, (_states[uid] as FacilityState).to_dict()])
	var stairs: Array = []
	for uid: int in _sorted_keys(_stairs_pools):
		stairs.append([uid, (_stairs_pools[uid] as ServerPool).to_dict()])
	var seats: Array = []
	for uid: int in _sorted_keys(_seat_pools):
		seats.append([uid, (_seat_pools[uid] as ServerPool).to_dict()])
	return {"states": rows, "stairs_pools": stairs, "seat_pools": seats}


## Restores facility state and rebuilds the live-placement index from the model.
## False and unchanged when malformed.
func _facilities_load_dict(d: Dictionary) -> bool:
	if not StateIO.has_arr(d, "states") or not StateIO.has_arr(d, "stairs_pools") \
			or not StateIO.has_arr(d, "seat_pools"):
		return false
	var new_states: Dictionary = {}
	for row: Variant in d["states"]:
		if not (row is Array) or (row as Array).size() != 2 or not StateIO.is_num(row[0]) \
				or not (row[1] is Dictionary):
			return false
		var fs := FacilityState.new()
		if not fs.load_dict(row[1] as Dictionary) or fs.uid != int(row[0]) or new_states.has(fs.uid):
			return false
		new_states[fs.uid] = fs
	var pools: Array[Dictionary] = [{}, {}]
	for i: int in range(2):
		for row2: Variant in d["stairs_pools" if i == 0 else "seat_pools"]:
			if not (row2 is Array) or (row2 as Array).size() != 2 or not StateIO.is_num(row2[0]) \
					or not (row2[1] is Dictionary):
				return false
			var pool := ServerPool.new(0)
			if not pool.load_dict(row2[1] as Dictionary):
				return false
			pools[i][int(row2[0])] = pool
	_states = new_states
	_state_keys_dirty = true
	_stairs_pools = pools[0]
	_seat_pools = pools[1]
	_live.clear()
	for pl: TowerModel.Placement in model.placements():
		_live[pl.uid] = pl
	_seen_version = model.version
	_reach_version = -1
	return true
