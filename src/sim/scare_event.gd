class_name ScareEvent
extends EventRecord
## Security scare (spec m6 3.3, FS1). A suspicious package is reported; a Security Post within range finds it
## at 30 + 4.5 * d minutes, police (order) 60 minutes after the call, or the player evacuates (orders), or
## nothing happens and a forced evacuation at the deadline costs the full loss. Found in time = handled.

const TYPE: String = "security_scare"
const ORDER_POLICE: String = "call_police"
const ORDER_EVACUATE: String = "evacuate"

var police_min: int = -1  ## Minute the police arrive (-1 not called).


static func register(dir: EventDirector) -> void:
	dir.register_kind(TYPE, func() -> EventRecord: return ScareEvent.new(),
			func(sim: Simulation, day: int) -> Array[int]: return EventSites.eligible_targets(sim, day))


## FS1: minutes a post at floor distance `d` needs, or -1 when out of range.
static func search_minutes(cfg: EventConfig, d: int) -> int:
	if d < 0 or d > cfg.ev_int(TYPE, "post_range"):
		return -1
	return ceili(cfg.ev_float(TYPE, "search_base_min") + cfg.ev_float(TYPE, "search_per_floor_min") * float(d))


## Loss of an evacuation: mult * frac * income of the floors, capped by `loss_cap` (the funds floor applies on charge).
static func evac_loss(cfg: EventConfig, mult: float, income: int) -> int:
	return mini(roundi(mult * cfg.ev_float(TYPE, "loss_quarter_frac") * float(income)), cfg.ev_int(TYPE, "loss_cap"))


func on_start(sim: Simulation, dir: EventDirector) -> void:
	var tp: TowerModel.Placement = sim.model.placement(target_uid)
	floor_index = tp.cell.y if tp != null else 0
	deadline_min = start_min + dir.config.ev_int(TYPE, "deadline_min")


## Minute the best Security Post finds the package (-1 when no post is in range).
func post_found_min(sim: Simulation, dir: EventDirector) -> int:
	var best: int = -1
	for post: TowerModel.Placement in sim.security_posts():
		var t: int = search_minutes(dir.config, absi(post.cell.y - floor_index))
		if t >= 0 and (best < 0 or t < best):
			best = t
	return -1 if best < 0 else start_min + best


func on_minute(sim: Simulation, dir: EventDirector, now: int) -> void:
	if sim.model.placement(target_uid) == null:
		dir.end_event(sim, self, HANDLED, now, "site_removed")
		return
	var found: int = post_found_min(sim, dir)
	if found >= 0 and now >= found and found <= deadline_min:
		dir.end_event(sim, self, HANDLED, now, "found_by_post")
		return
	if police_min >= 0 and now >= police_min and police_min <= deadline_min:
		dir.end_event(sim, self, HANDLED, now, "found_by_police")
		return
	if now >= deadline_min:
		_evacuate(sim, dir, now, dir.config.ev_float(TYPE, "evac_forced_loss_mult"),
				dir.config.ev_float(TYPE, "evac_stress_forced"), "evacuation_forced")


func on_order(sim: Simulation, dir: EventDirector, order_id: String, now: int) -> bool:
	var cfg: EventConfig = dir.config
	if order_id == ORDER_POLICE:
		var cost: int = cfg.ev_int(TYPE, "police_cost")
		if police_min >= 0 or sim.model.funds - cost < cfg.funds_floor:
			return false
		dir.charge(sim, self, cost, false)
		police_min = now + cfg.ev_int(TYPE, "police_arrival_min")
		return true
	if order_id == ORDER_EVACUATE:
		_evacuate(sim, dir, now, cfg.ev_float(TYPE, "evac_ordered_loss_mult"), cfg.ev_float(TYPE, "evac_stress_ordered"),
				"evacuation_ordered")
		return true
	return false


func _evacuate(sim: Simulation, dir: EventDirector, now: int, mult: float, stress_add: float, note: String) -> void:
	var cfg: EventConfig = dir.config
	var r: int = cfg.ev_int(TYPE, "evac_radius_floors")
	var lo: int = floor_index - r
	var hi: int = floor_index + r
	var loss: int = evac_loss(cfg, mult, EventSites.income_on_floors(sim, lo, hi))
	dir.charge(sim, self, loss, true)
	for f: int in range(lo, hi + 1):
		sim.close_floor_until(f, now + cfg.ev_int(TYPE, "evac_closed_min"))
	for pu: int in EventSites.people_on_floors(sim, lo, hi):
		var person: Person = sim.person(pu)
		person.stress = sim.stress.clamp_stress(person.stress + stress_add)
	dir.end_event(sim, self, LOST, now, note)


func extra_to_dict() -> Dictionary:
	return {"police_min": police_min}


func extra_from_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, ["police_min"]):
		return false
	police_min = int(d["police_min"])
	return true
