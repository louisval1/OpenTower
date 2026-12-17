class_name FireEvent
extends EventRecord
## Fire (spec m6 3.2, FF1). Warning until the hashed ignition minute, then the target burns, spreads every
## `spread_min`, burns a facility down after `burn_destroy_min`, and ends when extinguished (Security Post
## attempts, or the brigade order) or when nothing is left burning. Handled = nothing destroyed.

const TYPE: String = "fire"
const ORDER_BRIGADE: String = "call_brigade"

var ignition_min: int = 0
var ignited: bool = false
var burning: Array[int] = []  ## Placement uids in ignition order.
var ignite_at: Dictionary = {}  ## uid -> minute it ignited
var burn_floors: Dictionary = {}  ## uid -> Vector2i(bottom, top)
var scorched: Array[int] = []
var brigade_min: int = -1  ## Minute the brigade arrives (-1 not called).
var evacuated: Array[int] = []  ## Persons that already took the one-off evacuation stress.
var _burn_min: int = 180


static func register(dir: EventDirector) -> void:
	dir.register_kind(TYPE, func() -> EventRecord: return FireEvent.new(),
			func(sim: Simulation, day: int) -> Array[int]: return EventSites.eligible_targets(sim, day))


## FF1 per-attempt chance of a post at floor distance `d`.
static func p_try(cfg: EventConfig, d: int) -> float:
	return maxf(cfg.ev_float(TYPE, "security_p_min"), 1.0 - cfg.ev_float(TYPE, "security_floor_slope") * float(d))


## Minutes for a person to walk `dx` cells to the fire stair and descend `floors` floors (analytic evacuation).
static func evac_minutes(cfg: EventConfig, sim_cfg: SimConfig, dx: float, floors: int) -> float:
	return absf(dx) / sim_cfg.walk_speed + cfg.ev_float(TYPE, "evac_floor_min") * float(floors)


func on_start(sim: Simulation, dir: EventDirector) -> void:
	var tp: TowerModel.Placement = sim.model.placement(target_uid)
	floor_index = tp.cell.y if tp != null else 0
	var offset: int = 0
	if natural:
		var win: Array = dir.config.ev(TYPE, "ignition_window", [360, 1080]) as Array
		var span: int = maxi(int(win[1]) - int(win[0]), 1)
		offset = SimHash.hash_range(dir.seed_value, target_uid, start_min / sim.config.minutes_per_day, dir.config.slot_schedule, span)
	ignition_min = start_min + offset
	_burn_min = dir.config.ev_int(TYPE, "burn_destroy_min")
	deadline_min = ignition_min + dir.config.ev_int(TYPE, "burn_destroy_min")
	if offset == 0:
		_ignite(sim, dir, target_uid, start_min)
		phase = Phase.ACTIVE


func on_minute(sim: Simulation, dir: EventDirector, now: int) -> void:
	var cfg: EventConfig = dir.config
	if not ignited:
		if now < ignition_min:
			return
		if sim.model.placement(target_uid) == null:
			dir.end_event(sim, self, HANDLED, now, "site_removed")
			return
		_ignite(sim, dir, target_uid, now)
		dir.set_phase(self, Phase.ACTIVE, now)
	for u: int in burning.duplicate():  # bulldozed (firebreak or target): stops burning
		if sim.model.placement(u) == null:
			burning.erase(u)
	if burning.is_empty():
		_finish(sim, dir, now, "")
		return
	var t: int = now - ignition_min
	var auto_min: int = cfg.auto_brigade_min
	if auto_min > 0 and brigade_min < 0 and t >= auto_min:
		on_order(sim, dir, ORDER_BRIGADE, now)
	if brigade_min >= 0 and now >= brigade_min:  # arrival comes before this minute's spread
		_finish(sim, dir, now, "brigade")
		return
	var try_min: int = cfg.ev_int(TYPE, "security_try_min")
	if t > 0 and t % try_min == 0:
		for post: TowerModel.Placement in sim.security_posts():
			var d: int = _nearest_distance(post.cell.y)
			var thr: int = roundi(p_try(cfg, d) * float(cfg.roll_span))
			if SimHash.hash_range(dir.seed_value, post.uid, now, cfg.slot_response, cfg.roll_span) < thr:
				_finish(sim, dir, now, "security")
				return
	var burn_min: int = cfg.ev_int(TYPE, "burn_destroy_min")
	var changed: bool = false
	for u2: int in burning.duplicate():
		if now - int(ignite_at[u2]) >= burn_min:
			burning.erase(u2)
			destroyed += 1
			sim.destroy_facility(u2)
			changed = true
	if burning.is_empty():
		_finish(sim, dir, now, "all_destroyed")
		return
	var spread: int = cfg.ev_int(TYPE, "spread_min")
	if t > 0 and t % spread == 0 and burning.size() < cfg.ev_int(TYPE, "max_burning"):
		var nxt: int = _next_spread(sim)
		if nxt > 0:
			_ignite(sim, dir, nxt, now)
			changed = true
	if changed:
		_refresh_deadline()
		dir.refresh_feed(self, now)


func on_order(sim: Simulation, dir: EventDirector, order_id: String, now: int) -> bool:
	if order_id != ORDER_BRIGADE or brigade_min >= 0:
		return false
	var cost: int = dir.config.ev_int(TYPE, "brigade_cost")
	if sim.model.funds - cost < dir.config.funds_floor:
		return false  # refused: would pass the funds floor (edge 9)
	dir.charge(sim, self, cost, false)
	brigade_min = now + dir.config.ev_int(TYPE, "brigade_arrival_min")
	return true


func closed_floors() -> Array[int]:
	var out: Array[int] = []
	for u: int in burning:
		var r: Vector2i = burn_floors[u]
		for f: int in range(r.x, r.y + 1):
			if not out.has(f):
				out.append(f)
	return out


func _nearest_distance(post_floor: int) -> int:
	var best: int = 1 << 20
	for u: int in burning:
		var r: Vector2i = burn_floors[u]
		best = mini(best, EventSites.floor_distance(post_floor, r.x, r.y))
	return best


func _ignite(sim: Simulation, dir: EventDirector, uid: int, now: int) -> void:
	var p: TowerModel.Placement = sim.model.placement(uid)
	if p == null:
		return
	ignited = true
	burning.append(uid)
	ignite_at[uid] = now
	burn_floors[uid] = Vector2i(p.cell.y, p.cell.y + p.floors_tall - 1)
	var stress_add: float = dir.config.ev_float(TYPE, "evac_stress")
	for pu: int in EventSites.people_on_floors(sim, p.cell.y, p.cell.y + p.floors_tall - 1):
		if not evacuated.has(pu):  # stress once per person and event
			evacuated.append(pu)
			var person: Person = sim.person(pu)
			person.stress = sim.stress.clamp_stress(person.stress + stress_add)
	_refresh_deadline()


func _refresh_deadline() -> void:
	var first: int = 1 << 60
	for u: int in burning:
		first = mini(first, int(ignite_at[u]))
	if first < (1 << 60):
		deadline_min = first + int(_burn_min)


## Lowest-uid neighbour of any burning facility that is not burning or scorched (0 none).
func _next_spread(sim: Simulation) -> int:
	var best: int = 0
	for u: int in burning:
		var p: TowerModel.Placement = sim.model.placement(u)
		if p == null:
			continue
		for n: int in EventSites.neighbours(sim, p):
			if burning.has(n) or scorched.has(n):
				continue
			if best == 0 or n < best:
				best = n
			break  # neighbours are ascending
	return best


## Extinguishes everything: survivors are scorched (repair cost, timed closure) and the event ends.
func _finish(sim: Simulation, dir: EventDirector, now: int, note: String) -> void:
	var cfg: EventConfig = dir.config
	for u: int in burning:
		scorched.append(u)
		var p: TowerModel.Placement = sim.model.placement(u)
		if p == null:
			continue
		var def: FacilityDef = sim.model.catalog.get_def(p.def_id)
		dir.charge(sim, self, roundi(cfg.ev_float(TYPE, "repair_pct") * float(def.cost)), false)
		var r: Vector2i = burn_floors[u]
		for f: int in range(r.x, r.y + 1):
			sim.close_floor_until(f, now + cfg.ev_int(TYPE, "repair_closed_min"))
	burning.clear()
	dir.end_event(sim, self, HANDLED if destroyed == 0 else LOST, now, note)


func extra_to_dict() -> Dictionary:
	var rows: Array = []
	for u: int in burning:
		var r: Vector2i = burn_floors[u]
		rows.append([u, int(ignite_at[u]), r.x, r.y])
	return {"ignition_min": ignition_min, "ignited": ignited, "burning": rows, "scorched": scorched.duplicate(),
			"brigade_min": brigade_min, "evacuated": evacuated.duplicate(), "burn_min": _burn_min}


func extra_from_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, ["ignition_min", "brigade_min", "burn_min"]) or not StateIO.has_bool(d, "ignited") \
			or not StateIO.has_arr(d, "burning") or not StateIO.has_arr(d, "scorched") or not StateIO.has_arr(d, "evacuated"):
		return false
	var b: Array[int] = []
	var at: Dictionary = {}
	var fl: Dictionary = {}
	for row: Variant in d["burning"]:
		if not (row is Array) or (row as Array).size() != 4:
			return false
		for v: Variant in row:
			if not StateIO.is_num(v):
				return false
		b.append(int(row[0]))
		at[int(row[0])] = int(row[1])
		fl[int(row[0])] = Vector2i(int(row[2]), int(row[3]))
	var sc: Array[int] = []
	for v2: Variant in d["scorched"]:
		if not StateIO.is_num(v2):
			return false
		sc.append(int(v2))
	var ev: Array[int] = []
	for v3: Variant in d["evacuated"]:
		if not StateIO.is_num(v3):
			return false
		ev.append(int(v3))
	ignition_min = int(d["ignition_min"])
	ignited = d["ignited"]
	brigade_min = int(d["brigade_min"])
	_burn_min = int(d["burn_min"])
	burning = b
	ignite_at = at
	burn_floors = fl
	scorched = sc
	evacuated = ev
	return true
