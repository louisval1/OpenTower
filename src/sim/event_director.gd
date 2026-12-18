class_name EventDirector
extends RefCounted
## Event framework (spec m6 sections 3.1 and 4 EV1): the daily 06:00 roll, fairness guards, lifecycle,
## orders, money charging and save state. Event kinds plug in by id with `register_kind()`; with no kind
## registered the director does nothing. Rolls are pure functions of (seed, type index, day): no engine RNG.

signal event_started(record: EventRecord)
signal event_phase_changed(record: EventRecord, old_phase: int, new_phase: int)
signal event_ended(record: EventRecord)

const SAVE_VERSION: int = 1
const _NEVER: int = -1000000

const _SIM_CONFIG_PATH := "res://assets/data/simulation.json"

var config: EventConfig
var seed_value: int = 0
var days_per_quarter: int = configured_days_per_quarter()  ## Overwritten by _init; the fallback is the config value, never a literal
var natural_rolls: bool = true  ## Daily rolls on; grace still applies. With no kinds registered nothing happens.
var capsules_found: int = 0  ## Time capsule counters (part A4 uses them; saved here so the format is stable).
var basements_built: Array[int] = []
var critic_good: bool = false
var critic_retry_quarter: int = -1
var critic_days: Array[int] = []  ## Days with a scheduled critic visit (quiet days guard).
var skipped_rolls: int = 0  ## Rolls that fired but failed a guard (never retried).
var last_skip: Dictionary = {}  ## {day, type, reason} of the latest skipped roll.

var _dailies: Array[Callable] = []  ## `func(sim, day, now)` hooks run at the daily roll minute (natural rolls on).
var _kinds: Dictionary = {}  ## type -> {factory: Callable, targets: Callable}
var _active: Array[EventRecord] = []
var _last_end_day: Dictionary = {}  ## type -> day the last event of the type ended
var _last_major_end_day: int = _NEVER
var _last_major_start_day: int = _NEVER
var _next_uid: int = 1
var _feed: ProblemFeed
var _log: EventLog


## `time.days_per_quarter` from simulation.json: the one quarter length (utilities 09 s2.2).
static func configured_days_per_quarter() -> int:
	return maxi(SimConfig.load_from_file(_SIM_CONFIG_PATH).days_per_quarter, 1)


func _init(p_config: EventConfig, p_seed: int, p_days_per_quarter: int, p_feed: ProblemFeed, p_log: EventLog) -> void:
	config = p_config
	seed_value = p_seed
	days_per_quarter = p_days_per_quarter
	_feed = p_feed
	_log = p_log


# --- registry --------------------------------------------------------------------------

## Plugs an event kind in. `factory` is `func() -> EventRecord`; `targets` (optional) is
## `func(sim: Simulation, day: int) -> Array[int]` returning eligible target uids (the director sorts
## them and picks by hash slot 12; an empty list skips the roll).
func register_kind(type: String, factory: Callable, targets: Callable = Callable()) -> void:
	_kinds[type] = {"factory": factory, "targets": targets}


## Plugs a daily hook in (pests spawn from neglected rooms); it runs with the rolls and only when they are on.
func register_daily(fn: Callable) -> void:
	_dailies.append(fn)


func has_kind(type: String) -> bool:
	return _kinds.has(type)


func registered_types() -> Array[String]:
	var out: Array[String] = []
	for t: Variant in _kinds:
		out.append(str(t))
	return out


# --- queries ---------------------------------------------------------------------------

func active() -> Array[EventRecord]:
	return _active.duplicate()


func event_by_uid(event_uid: int) -> EventRecord:
	for r: EventRecord in _active:
		if r.uid == event_uid:
			return r
	return null


func active_of_type(type: String) -> Array[EventRecord]:
	var out: Array[EventRecord] = []
	for r: EventRecord in _active:
		if r.type == type:
			out.append(r)
	return out


func active_major() -> EventRecord:
	for r: EventRecord in _active:
		if r.is_major:
			return r
	return null


## Index of a rolled type (the hash `uid`), -1 when not rolled.
func type_index(type: String) -> int:
	return config.rolled.find(type)


# --- EV1 and the roll ------------------------------------------------------------------

## EV1: p_day = clamp(rate_q / days_per_quarter * scale * size_mult * ramp, 0, p_day_max).
func daily_chance(type: String, size: float, quarters_since_min_tier: int) -> float:
	var size_mult: float = clampf(1.0 + config.size_slope * (size - config.size_free) / 1000.0, 1.0, config.size_mult_max)
	var ramp: float = minf(1.0, 0.5 + 0.5 * float(quarters_since_min_tier) / float(maxi(config.ramp_quarters, 1)))
	var p: float = config.ev_float(type, "rate_q") / float(maxi(days_per_quarter, 1)) * config.event_rate_scale * size_mult * ramp
	return clampf(p, 0.0, config.p_day_max)


## Hash threshold of a chance, out of `roll_span`.
func threshold(p_day: float) -> int:
	return roundi(float(config.roll_span) * p_day)


## True when the roll of `type` on `day` fires (hash slot 11, uid = type index). Pure.
func roll_hit(type: String, day: int, p_day: float) -> bool:
	var idx: int = type_index(type)
	if idx < 0:
		return false
	return SimHash.hash_range(seed_value, idx, day, config.slot_roll, config.roll_span) < threshold(p_day)


## First guard that blocks a rolled event, or "" when none does. Order: grace, tier, quarter,
## one major, cooldown, major gap, quiet days. `ctx` = {tier, quarter, ceremony_day}.
func guard_reason(type: String, day: int, ctx: Dictionary) -> String:
	if day < config.grace_quarters * days_per_quarter:
		return "grace"
	if int(ctx.get("tier", 1)) < config.ev_int(type, "min_tier", 1):
		return "tier"
	if int(ctx.get("quarter", 0)) < config.ev_int(type, "min_quarter", 0):
		return "quarter"
	if not config.is_major(type):
		return ""
	if active_major() != null or _last_major_start_day == day:
		return "major_active"
	if _last_end_day.has(type) and day - int(_last_end_day[type]) < config.ev_int(type, "cooldown_days", 0):
		return "cooldown"
	if day - _last_major_end_day < config.major_gap_days:
		return "major_gap"
	if int(ctx.get("ceremony_day", _NEVER)) == day:
		return "ceremony"
	for cd: int in critic_days:
		if day >= cd - config.ev_int("critic", "quiet_days_before", 1) and day <= cd:
			return "critic_quiet"
	return ""


## Per-day context read from the simulation.
func build_ctx(sim: Simulation, day: int) -> Dictionary:
	var ceremony: int = _NEVER
	for tier: Variant in sim.tier_state.awarded_quarter:
		var d: int = (int(sim.tier_state.awarded_quarter[tier]) + 1) * days_per_quarter
		if d == day:
			ceremony = d
	return {"tier": sim.tier_state.current, "quarter": day / maxi(days_per_quarter, 1), "ceremony_day": ceremony}


## Quarters since the type's `min_tier` was awarded (large when it was never recorded, e.g. old saves).
func quarters_since_min_tier(sim: Simulation, type: String, day: int) -> int:
	var mt: int = config.ev_int(type, "min_tier", 1)
	if mt <= 1 or not sim.tier_state.awarded_quarter.has(mt):
		return 999
	return maxi(0, day / maxi(days_per_quarter, 1) - int(sim.tier_state.awarded_quarter[mt]) - 1)


## Minute step: the daily roll at `roll_minute`, then every active event advances one minute.
func tick(sim: Simulation, now: int) -> void:
	var mpd: int = sim.config.minutes_per_day
	if natural_rolls and not _kinds.is_empty() and now % mpd == config.roll_minute:
		_daily_roll(sim, now / mpd, now)
		if config.event_rate_scale > 0.0:
			for fn: Callable in _dailies:
				fn.call(sim, now / mpd, now)
	for r: EventRecord in _active.duplicate():
		if r.is_active() and r.start_min < now:
			r.on_minute(sim, self, now)


func _daily_roll(sim: Simulation, day: int, now: int) -> void:
	if config.event_rate_scale <= 0.0:
		return
	var ctx: Dictionary = build_ctx(sim, day)
	var size: float = float(sim._last_census.get("total", 0))
	for type: String in config.rolled:
		if not _kinds.has(type):
			continue
		var p: float = daily_chance(type, size, quarters_since_min_tier(sim, type, day))
		if not roll_hit(type, day, p):
			continue
		var reason: String = guard_reason(type, day, ctx)
		var target: int = -1
		if reason == "":
			var tfn: Callable = (_kinds[type] as Dictionary)["targets"]
			if tfn.is_valid():
				var list: Array[int] = []
				for u: Variant in tfn.call(sim, day):
					list.append(int(u))
				list.sort()
				if list.is_empty():
					reason = "no_target"
				else:
					target = list[SimHash.hash_range(seed_value, type_index(type), day, config.slot_target, list.size())]
		if reason != "":
			skipped_rolls += 1
			last_skip = {"day": day, "type": type, "reason": reason}
			continue  # skipped, never deferred
		_start(sim, type, target, now, true)


## Test hook: starts an event of `type` now, skipping the roll and every guard (the same code path as a
## natural start after the roll). Returns null when no kind is registered for the type.
func force(sim: Simulation, type: String, target_uid: int = -1, now: int = -1) -> EventRecord:
	if not _kinds.has(type):
		return null
	return _start(sim, type, target_uid, sim.clock.minute if now < 0 else now)


func _start(sim: Simulation, type: String, target: int, now: int, natural: bool = false) -> EventRecord:
	var rec: EventRecord = (_kinds[type] as Dictionary)["factory"].call() as EventRecord
	rec.uid = _next_uid
	_next_uid += 1
	rec.type = type
	rec.is_major = config.is_major(type)
	rec.phase = EventRecord.Phase.WARNING
	rec.start_min = now
	rec.target_uid = target
	rec.natural = natural
	_active.append(rec)
	if rec.is_major:
		_last_major_start_day = now / sim.config.minutes_per_day
	rec.on_start(sim, self)
	_log.start(rec.uid, type, now, rec.floor_index, rec.note_key)
	refresh_feed(rec, now)
	event_started.emit(rec)
	if rec.is_major and config.auto_slow_on_event and sim.speed() > config.auto_slow_to:
		sim.set_speed(config.auto_slow_to)
	return rec


## (Re)writes the event's feed line from its record (kinds call it after changing deadline or phase).
func refresh_feed(rec: EventRecord, now: int) -> void:
	_feed.push(rec.feed_key(), rec.type, config.severity_of(rec.type), rec.feed_text_key(), rec.start_min,
			{"floor": rec.floor_index, "uid": rec.target_uid}, {"phase": int(rec.phase)},
			rec.deadline_min, "", rec.is_major)
	if now < 0:
		return


func set_phase(rec: EventRecord, new_phase: EventRecord.Phase, now: int) -> void:
	if rec.phase == new_phase:
		return
	var old: int = int(rec.phase)
	rec.phase = new_phase
	refresh_feed(rec, now)
	event_phase_changed.emit(rec, old, int(new_phase))


## Ends an event with an outcome ("handled", "lost", "found"). Later calls on an ended event do nothing.
func end_event(sim: Simulation, rec: EventRecord, outcome: String, now: int, note: String = "") -> void:
	if not rec.is_active():
		return
	var old: int = int(rec.phase)
	rec.phase = EventRecord.Phase.RESOLVED
	rec.outcome = outcome
	rec.ended_min = now
	if note != "":
		rec.note_key = note
	var day: int = now / sim.config.minutes_per_day
	_last_end_day[rec.type] = day
	if rec.is_major:
		_last_major_end_day = day
	_active.erase(rec)
	_feed.resolve(rec.feed_key())
	_log.finish(rec.uid, now, outcome, rec.destroyed, rec.note_key)
	rec.on_end(sim, self)
	event_phase_changed.emit(rec, old, int(EventRecord.Phase.RESOLVED))
	event_ended.emit(rec)


## A player order for an active event, stamped at `now`. Returns false when refused or ignored.
func order(sim: Simulation, event_uid: int, order_id: String, now: int) -> bool:
	var rec: EventRecord = event_by_uid(event_uid)
	if rec == null or not rec.is_active():
		return false
	if not rec.on_order(sim, self, order_id, now):
		return false
	rec.orders.append({"id": order_id, "minute": now})
	return true


# --- money (guard 6) -------------------------------------------------------------------

## Amount the funds floor lets through: min(amount, max(0, funds - floor)).
func charged_amount(amount: int, funds: int) -> int:
	return mini(amount, maxi(0, funds - config.funds_floor))


## Charges an event cost (`as_loss` false: ledger `event_costs`) or loss (`event_losses`) against the
## funds floor, books it on the ledger, the record and the log. Returns the charged amount.
func charge(sim: Simulation, rec: EventRecord, amount: int, as_loss: bool) -> int:
	var charged: int = charged_amount(maxi(amount, 0), sim.model.funds)
	if charged > 0:
		sim.model.credit(-charged)
	if as_loss:
		sim.settlement.record_event_loss(charged)
		rec.loss += charged
	else:
		sim.settlement.record_event_cost(charged)
	rec.cost_full += amount
	rec.cost_charged += charged
	_log.add_cost(rec.uid, amount, charged, as_loss)
	return charged


## Pays a bonus (ledger `event_bonus`); never guarded.
func pay_bonus(sim: Simulation, rec: EventRecord, amount: int) -> void:
	sim.model.credit(amount)
	sim.settlement.record_event_bonus(amount)
	_log.add_cost(rec.uid, -amount, -amount)


# --- save state ------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var act: Array = []
	for r: EventRecord in _active:
		act.append(r.to_dict())
	var ends: Array = []
	var keys: Array = _last_end_day.keys()
	keys.sort()
	for k: Variant in keys:
		ends.append([str(k), int(_last_end_day[k])])
	return {"version": SAVE_VERSION, "active": act, "last_end_day": ends, "last_major_end_day": _last_major_end_day,
			"last_major_start_day": _last_major_start_day, "next_uid": _next_uid,
			"capsules_found": capsules_found, "basements_built": basements_built.duplicate(),
			"critic_good": critic_good, "critic_retry_quarter": critic_retry_quarter,
			"critic_days": critic_days.duplicate(), "skipped_rolls": skipped_rolls}


## Restores `to_dict()` data. Returns false and changes nothing on malformed data or an event kind that
## is not registered.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, ["version", "last_major_end_day", "last_major_start_day", "next_uid",
			"capsules_found", "critic_retry_quarter", "skipped_rolls"]) or int(d["version"]) != SAVE_VERSION:
		return false
	if not StateIO.has_arr(d, "active") or not StateIO.has_arr(d, "last_end_day") or not StateIO.has_arr(d, "basements_built") \
			or not StateIO.has_arr(d, "critic_days") or not StateIO.has_bool(d, "critic_good"):
		return false
	var recs: Array[EventRecord] = []
	for row: Variant in d["active"]:
		if not (row is Dictionary) or not (row.get("type") is String) or not _kinds.has(row["type"]):
			return false
		var rec: EventRecord = (_kinds[row["type"]] as Dictionary)["factory"].call() as EventRecord
		rec.type = row["type"]
		rec.is_major = config.is_major(rec.type)
		if not rec.load_dict(row):
			return false
		recs.append(rec)
	var ends: Dictionary = {}
	for pair: Variant in d["last_end_day"]:
		if not (pair is Array) or (pair as Array).size() != 2 or not (pair[0] is String) or not StateIO.is_num(pair[1]):
			return false
		ends[pair[0]] = int(pair[1])
	var bb: Array[int] = []
	for v: Variant in d["basements_built"]:
		if not StateIO.is_num(v):
			return false
		bb.append(int(v))
	var cd: Array[int] = []
	for v: Variant in d["critic_days"]:
		if not StateIO.is_num(v):
			return false
		cd.append(int(v))
	_active = recs
	_last_end_day = ends
	_last_major_end_day = int(d["last_major_end_day"])
	_last_major_start_day = int(d["last_major_start_day"])
	_next_uid = int(d["next_uid"])
	capsules_found = int(d["capsules_found"])
	basements_built = bb
	critic_good = d["critic_good"]
	critic_retry_quarter = int(d["critic_retry_quarter"])
	critic_days = cd
	skipped_rolls = int(d["skipped_rolls"])
	return true
