class_name TimeCapsuleEvent
extends EventRecord
## Time capsule (spec m6 3.7): a one-off cash bonus, always positive, never subject to the major guards or the
## grace period. Trigger `basement_first_built(floor)` rolls `p` (hash slot 15) with a pity on the `pity_floor`-th
## distinct basement floor. While basements are not buildable (`TowerModel.min_build_floor >= 0`, true in M6) the
## spec's milestone fallback applies instead: one capsule when the tower first reaches each of `milestone_floors`
## (20 and 40). At most `max` capsules per tower. The record is created and closed in one step ("found"); the
## bonus goes to the ledger line `event_bonus` and the Events log keeps the entry.

const TYPE: String = "time_capsule"
const NOTE_BASEMENT: String = "capsule_basement"
const NOTE_MILESTONE: String = "capsule_milestone"


static func register(dir: EventDirector) -> void:
	dir.register_kind(TYPE, func() -> EventRecord: return TimeCapsuleEvent.new())
	dir.register_daily(TimeCapsuleEvent.daily_milestones.bind(dir))


func on_start(_sim: Simulation, _dir: EventDirector) -> void:
	floor_index = target_uid


## Hook for the build system: basement `floor_index` (< 0) was built for the first time. Returns true when a
## capsule was found. Each distinct floor counts once (`basements_built`, saved).
static func basement_first_built(sim: Simulation, dir: EventDirector, floor_index_built: int, now: int) -> bool:
	if floor_index_built >= 0 or dir.basements_built.has(floor_index_built) or not dir.config.has_type(TYPE):
		return false
	dir.basements_built.append(floor_index_built)
	var distinct: int = 0
	for f: int in dir.basements_built:
		if f < 0:
			distinct += 1
	var cfg: EventConfig = dir.config
	var day: int = now / sim.config.minutes_per_day
	var hit: bool = distinct == cfg.ev_int(TYPE, "pity_floor") \
			or SimHash.hash_range(dir.seed_value, floor_index_built, day, cfg.slot_capsule, 100) < roundi(100.0 * cfg.ev_float(TYPE, "p"))
	return hit and _find(sim, dir, floor_index_built, now, NOTE_BASEMENT)


## Daily 06:00 fallback while basements cannot be built: the tower first reaching 20 and 40 floors.
static func daily_milestones(sim: Simulation, _day: int, now: int, dir: EventDirector) -> void:
	if not dir.config.has_type(TYPE) or sim.model.min_build_floor < 0:
		return
	var top: int = sim.model.top_floor()
	for m: Variant in dir.config.ev(TYPE, "milestone_floors", []) as Array:
		var mf: int = int(m)
		if top >= mf and not dir.basements_built.has(mf):
			dir.basements_built.append(mf)  # positive entries are reached milestones
			_find(sim, dir, mf, now, NOTE_MILESTONE)


static func _find(sim: Simulation, dir: EventDirector, key: int, now: int, note: String) -> bool:
	if dir.capsules_found >= dir.config.ev_int(TYPE, "max"):
		return false
	var rec: EventRecord = dir._start(sim, TYPE, key, now, true)
	dir.capsules_found += 1
	dir.pay_bonus(sim, rec, dir.config.ev_int(TYPE, "bonus"))
	dir.end_event(sim, rec, FOUND, now, note)
	return true
