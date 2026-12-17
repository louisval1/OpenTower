class_name PestEvent
extends EventRecord
## Pests (spec m6 3.5). Hotel rooms left dirty for a day may become infested (daily spawn hook, natural rolls
## only); infestations spread, make rooms unrentable, stress nearby guests and, after `apartment_notice_days`,
## empty an adjacent apartment. The Cleaning Crew treats infested rooms first (`exterminate_min`); the
## exterminator order clears everything at the next 06:00. One event per outbreak.

const TYPE: String = "pests"
const ORDER_EXTERMINATOR: String = "call_exterminator"

var rooms: Dictionary = {}  ## Infested room uid -> first infested day (shared with Simulation.infested_rooms).
var vacated: int = 0  ## Apartments that gave notice.
var lost_nights: int = 0
var exterminator: bool = false


static func register(dir: EventDirector) -> void:
	dir.register_kind(TYPE, func() -> EventRecord: return PestEvent.new())
	dir.register_daily(PestEvent.daily_spawn.bind(dir))


## Daily 06:00 hook: neglected rooms (dirty >= `dirty_age_min`) may breed pests, at most `max_spawn_per_day`.
static func daily_spawn(sim: Simulation, day: int, now: int, dir: EventDirector) -> void:
	var cfg: EventConfig = dir.config
	if not cfg.has_type(TYPE) or dir.guard_reason(TYPE, day, dir.build_ctx(sim, day)) != "":
		return
	var rec: PestEvent = null
	var act: Array[EventRecord] = dir.active_of_type(TYPE)
	if not act.is_empty():
		rec = act[0] as PestEvent
	var thr: int = roundi(100.0 * cfg.ev_float(TYPE, "spawn_p"))
	var spawned: int = 0
	for pl: TowerModel.Placement in sim.hotel_rooms():
		if spawned >= cfg.ev_int(TYPE, "max_spawn_per_day") or (rec != null and rec.rooms.size() >= cfg.ev_int(TYPE, "max_infested_total")):
			break
		if (rec != null and rec.rooms.has(pl.uid)) or sim.dirty_age(pl.uid) < cfg.ev_int(TYPE, "dirty_age_min"):
			continue
		if SimHash.hash_range(dir.seed_value, pl.uid, day, cfg.slot_schedule, 100) >= thr:
			continue
		spawned += 1
		if rec == null:
			rec = dir._start(sim, TYPE, pl.uid, now, true) as PestEvent
		else:
			rec.infest(sim, dir, pl.uid, day)


func on_start(sim: Simulation, dir: EventDirector) -> void:
	var tp: TowerModel.Placement = sim.model.placement(target_uid)
	floor_index = tp.cell.y if tp != null else 0
	if tp != null and sim._fsim(tp.def_id).is_hotel():
		infest(sim, dir, target_uid, start_min / sim.config.minutes_per_day)
	sim.infested_rooms = rooms


## Infests a room: unrentable (dirty), a booked guest checks out at once with stress.
func infest(sim: Simulation, dir: EventDirector, uid: int, day: int) -> void:
	rooms[uid] = day
	sim.infested_rooms = rooms
	var pl: TowerModel.Placement = sim.model.placement(uid)
	var fs: FacilityState = sim._state_for(pl) if pl != null else null
	if fs == null or fs.room == FacilityState.Room.DIRTY or fs.room == FacilityState.Room.CLEANING:
		return
	for tu: int in fs.tenants.duplicate():
		var person: Person = sim.person(tu)
		if person != null:
			person.stress = sim.stress.clamp_stress(person.stress + dir.config.ev_float(TYPE, "pest_guest_stress"))
		sim._remove_person(tu)
	fs.tenants.clear()
	fs.room = FacilityState.Room.DIRTY
	fs.unservable = false
	sim.room_dirty_changed.emit(uid, true)


func on_minute(sim: Simulation, dir: EventDirector, now: int) -> void:
	sim.infested_rooms = rooms
	lost_nights += sim.take_pest_lost_nights()
	for u: int in _sorted(rooms.keys()):
		if sim.model.placement(u) == null:  # bulldozed: infestation removed
			rooms.erase(u)
	if rooms.is_empty():
		_finish(sim, dir, now, "")
		return
	var mpd: int = sim.config.minutes_per_day
	if now % mpd != dir.config.roll_minute:
		return
	if exterminator:
		rooms.clear()
		_finish(sim, dir, now, "exterminated")
		return
	var day: int = now / mpd
	_spread(sim, dir, day)
	_notice(sim, dir, day)
	_nearby_stress(sim, dir)
	dir.refresh_feed(self, now)


func on_order(sim: Simulation, dir: EventDirector, order_id: String, _now: int) -> bool:
	if order_id != ORDER_EXTERMINATOR or exterminator:
		return false
	var cost: int = dir.config.ev_int(TYPE, "exterminator_cost")
	if sim.model.funds - cost < dir.config.funds_floor:
		return false
	dir.charge(sim, self, cost, false)
	exterminator = true
	return true


func on_end(sim: Simulation, _dir: EventDirector) -> void:
	rooms.clear()
	sim.infested_rooms = {}


func _spread(sim: Simulation, dir: EventDirector, day: int) -> void:
	var cfg: EventConfig = dir.config
	var thr: int = roundi(100.0 * cfg.ev_float(TYPE, "spread_p"))
	var hotels: Array[TowerModel.Placement] = sim.hotel_rooms()
	for u: int in _sorted(rooms.keys()):
		if rooms.size() >= cfg.ev_int(TYPE, "max_infested_total"):
			return
		var p: TowerModel.Placement = sim.model.placement(u)
		if p == null:
			continue
		for q: TowerModel.Placement in hotels:  # ascending uid: the lowest-uid neighbour
			if rooms.has(q.uid) or not EventSites.adjacent(p, q):
				continue
			if SimHash.hash_range(dir.seed_value, u + 100000, day, cfg.slot_schedule, 100) < thr:
				infest(sim, dir, q.uid, day)
			break


## One apartment per day, lowest uid, beside a room infested for `apartment_notice_days`.
func _notice(sim: Simulation, dir: EventDirector, day: int) -> void:
	var ids: Array = dir.config.ev(TYPE, "apartment_ids", []) as Array
	var need: int = dir.config.ev_int(TYPE, "apartment_notice_days")
	var apts: Array[TowerModel.Placement] = []
	for pl: TowerModel.Placement in sim.model.placements():
		if ids.has(pl.def_id):
			apts.append(pl)
	apts.sort_custom(func(a: TowerModel.Placement, b: TowerModel.Placement) -> bool: return a.uid < b.uid)
	for apt: TowerModel.Placement in apts:
		var fs: FacilityState = sim.facility_state(apt.uid)
		if fs == null or not fs.occupied:
			continue
		for u: int in _sorted(rooms.keys()):
			var room: TowerModel.Placement = sim.model.placement(u)
			if room != null and day - int(rooms[u]) >= need and EventSites.adjacent(apt, room):
				sim._vacate(fs, day, apt.uid)
				vacated += 1
				return


func _nearby_stress(sim: Simulation, dir: EventDirector) -> void:
	var cfg: EventConfig = dir.config
	var nf: int = cfg.ev_int(TYPE, "nearby_floors")
	var nc: float = cfg.ev_float(TYPE, "nearby_cells")
	var add: float = cfg.ev_float(TYPE, "pest_nearby_stress")
	for pu: int in sim.person_ids():
		var person: Person = sim.person(pu)
		if person.role != "guest" or rooms.has(person.home_uid):
			continue
		for u: int in _sorted(rooms.keys()):
			var room: TowerModel.Placement = sim.model.placement(u)
			if room != null and absi(person.home_floor - room.cell.y) <= nf \
					and absf(person.home_x - (float(room.cell.x) + float(room.width) * 0.5)) <= nc:
				person.stress = sim.stress.clamp_stress(person.stress + add)
				break


func _finish(sim: Simulation, dir: EventDirector, now: int, note: String) -> void:
	var ok: bool = vacated == 0 and lost_nights <= dir.config.ev_int(TYPE, "lost_nights_handled")
	dir.end_event(sim, self, HANDLED if ok else LOST, now, note)


static func _sorted(a: Array) -> Array[int]:
	var out: Array[int] = []
	for v: Variant in a:
		out.append(int(v))
	out.sort()
	return out


func extra_to_dict() -> Dictionary:
	var rows: Array = []
	for u: int in _sorted(rooms.keys()):
		rows.append([u, int(rooms[u])])
	return {"rooms": rows, "vacated": vacated, "lost_nights": lost_nights, "exterminator": exterminator}


func extra_from_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, ["vacated", "lost_nights"]) or not StateIO.has_bool(d, "exterminator") or not StateIO.has_arr(d, "rooms"):
		return false
	var r: Dictionary = {}
	for row: Variant in d["rooms"]:
		if not (row is Array) or (row as Array).size() != 2 or not StateIO.is_num(row[0]) or not StateIO.is_num(row[1]):
			return false
		r[int(row[0])] = int(row[1])
	rooms = r
	vacated = int(d["vacated"])
	lost_nights = int(d["lost_nights"])
	exterminator = d["exterminator"]
	return true
