class_name CriticEvent
extends EventRecord
## Critic visit (spec m6 3.6, FC1). Scheduled at a quarter-aligned 06:00 once the tier IV buildings and a clean,
## vacant Penthouse exist; the visit comes 1-3 days later (the feed line is the notice). At `arrival_minute` the
## critic rides lobby to Penthouse as a normal public lift user, is scored on arrival (R = 0 when the trip failed),
## stays `stay_min`, then leaves. A good review (R >= `pass_score`) sets `EventDirector.critic_good`, which the
## tier IV `penthouse_critic` build requirement reads. Minor event: never blocked by the major guards.

const TYPE: String = "critic"
const ORDER_RUSH: String = "rush_clean"
const PSEUDO_ID: String = "penthouse_critic"  ## Tier IV build id: the Critic Suite placed and reachable, plus a good review.
const PENTHOUSE_ID: String = "penthouse_critic"  ## The room a visit judges (the Critic Suite, a real facility).

var visit_day: int = 0
var critic_uid: int = 0  ## Person uid once the critic is on the way (0 not yet).
var arrived: bool = false
var score: float = -1.0  ## FC1 result (-1 not scored).
var components: Dictionary = {}  ## {trip_min, trip_pen, stress, clean, clean_pen, neighbour, neighbour_pen}
var leave_min: int = -1
var rush: bool = false


static func register(dir: EventDirector) -> void:
	dir.register_kind(TYPE, func() -> EventRecord: return CriticEvent.new())
	dir.register_daily(CriticEvent.daily_schedule.bind(dir))


## FC1: R = clamp(100 - trip_pen * max(0, T - free) - S - clean_pen * [not clean] - nb_pen * [disliked], 0, 100).
static func fc1(cfg: EventConfig, trip_min: float, stress_arrive: float, clean: bool, disliked: bool) -> float:
	var r: float = 100.0 - cfg.ev_float(TYPE, "trip_penalty") * maxf(0.0, trip_min - cfg.ev_float(TYPE, "trip_free_min")) \
			- stress_arrive - (0.0 if clean else cfg.ev_float(TYPE, "clean_penalty")) \
			- (cfg.ev_float(TYPE, "neighbour_penalty") if disliked else 0.0)
	return clampf(r, 0.0, 100.0)


## The Penthouse a visit would judge: lowest uid, clean, vacant and reachable (0 none).
static func candidate(sim: Simulation) -> int:
	for pl: TowerModel.Placement in sim.model.placements():
		if pl.def_id == PENTHOUSE_ID and sim.critic_ready(pl.uid) and sim.planner.is_reachable_from_street(pl):
			return pl.uid
	return 0


## Daily 06:00 hook: on a quarter-aligned day, schedules a visit when the conditions hold (spec 3.6).
static func daily_schedule(sim: Simulation, day: int, now: int, dir: EventDirector) -> void:
	var cfg: EventConfig = dir.config
	if not cfg.has_type(TYPE) or dir.critic_good or not dir.active_of_type(TYPE).is_empty():
		return
	var dpq: int = maxi(dir.days_per_quarter, 1)
	if day % dpq != 0 or day / dpq < dir.critic_retry_quarter:
		return
	if dir.guard_reason(TYPE, day, dir.build_ctx(sim, day)) != "":
		return
	for id: Variant in cfg.ev(TYPE, "required_ids", []) as Array:
		var ok: bool = false
		for pl: TowerModel.Placement in sim.model.placements():
			if pl.def_id == str(id) and sim.planner.is_reachable_from_street(pl):
				ok = true
				break
		if not ok:
			return
	var row: PrestigeConfig.Row = sim.prestige.row_for(cfg.ev_int(TYPE, "gate_tier", 4)) if sim.prestige.loaded else null
	if row == null or sim.tier_state.history.is_empty():
		return
	if float((sim.tier_state.history[sim.tier_state.history.size() - 1] as Dictionary).get("size", 0.0)) < float(row.size):
		return
	var pent: int = candidate(sim)
	if pent != 0:
		dir._start(sim, TYPE, pent, now, true)


func on_start(sim: Simulation, dir: EventDirector) -> void:
	var tp: TowerModel.Placement = sim.model.placement(target_uid)
	floor_index = tp.cell.y if tp != null else 0
	var day: int = start_min / sim.config.minutes_per_day
	var dd: Array = dir.config.ev(TYPE, "delay_days", [1, 3]) as Array
	var lo: int = int(dd[0])
	var span: int = maxi(int(dd[1]) - lo + 1, 1)
	visit_day = day + lo + SimHash.hash_range(dir.seed_value, 0, day, dir.config.slot_schedule, span)
	deadline_min = _arrival_min(sim, dir)
	dir.critic_days.append(visit_day)


func _arrival_min(sim: Simulation, dir: EventDirector) -> int:
	return visit_day * sim.config.minutes_per_day + dir.config.ev_int(TYPE, "arrival_minute")


func on_minute(sim: Simulation, dir: EventDirector, now: int) -> void:
	if not arrived and critic_uid == 0:
		if sim.model.placement(target_uid) == null:
			_unscored(sim, dir, now)
			return
		if rush:
			sim.rush_room_uid = target_uid
		if now < _arrival_min(sim, dir):
			return
		if dir.active_major() != null:  # a major already active: the visit moves one day later (edge 8)
			dir.critic_days.erase(visit_day)
			visit_day += 1
			dir.critic_days.append(visit_day)
			deadline_min = _arrival_min(sim, dir)
			dir.refresh_feed(self, now)
			return
		critic_uid = sim.spawn_critic(target_uid)
		dir.set_phase(self, Phase.ACTIVE, now)
		if critic_uid < 0:
			_unscored(sim, dir, now)
		elif sim.person(critic_uid) != null and sim.person(critic_uid).trip == null and not arrived:
			arrived_at(sim, dir, true, 0.0, now)  # no route: R = 0
		return
	if not arrived:
		if sim.person(critic_uid) == null:  # the Penthouse was bulldozed while the critic travelled
			_unscored(sim, dir, now)
		return
	if now >= leave_min:
		sim.remove_critic(critic_uid)
		dir.end_event(sim, self, HANDLED if score >= dir.config.ev_float(TYPE, "pass_score") else LOST, now, note_key)


## The critic reached the Penthouse (or the trip failed): FC1 scoring. Called by the Simulation.
func arrived_at(sim: Simulation, dir: EventDirector, failed: bool, trip_min: float, now: int) -> void:
	if arrived or not is_active():
		return
	arrived = true
	var cfg: EventConfig = dir.config
	var person: Person = sim.person(critic_uid)
	if failed or person == null:
		score = 0.0
		components = {"trip_min": 0.0, "stress": 0.0, "clean": false, "neighbour": false}
		note_key = "critic_unreachable"
	else:
		var fs: FacilityState = sim.facility_state(target_uid)
		var clean: bool = fs != null and fs.room == FacilityState.Room.CLEAN
		var disliked: bool = _disliked_near(sim, cfg)
		score = fc1(cfg, trip_min, person.stress, clean, disliked)
		components = {"trip_min": trip_min, "stress": person.stress, "clean": clean, "neighbour": disliked}
		note_key = "critic_good" if score >= cfg.ev_float(TYPE, "pass_score") else "critic_poor"
	if score >= cfg.ev_float(TYPE, "pass_score"):
		dir.critic_good = true
	else:
		dir.critic_retry_quarter = now / sim.config.minutes_per_day / maxi(dir.days_per_quarter, 1) + cfg.ev_int(TYPE, "retry_quarters")
	leave_min = now + cfg.ev_int(TYPE, "stay_min")
	dir.refresh_feed(self, now)
	if failed:
		sim.remove_critic(critic_uid)
		dir.end_event(sim, self, LOST, now, note_key)


func _disliked_near(sim: Simulation, cfg: EventConfig) -> bool:
	var pent: TowerModel.Placement = sim.model.placement(target_uid)
	if pent == null:
		return false
	var span: int = cfg.ev_int(TYPE, "neighbour_floors")
	for u: int in sim.neighbour_dislikes(target_uid):
		var q: TowerModel.Placement = sim.model.placement(u)
		if q != null and absi(q.cell.y - pent.cell.y) <= span:
			return true
	return false


## Nobody to review: not scored, rescheduled after `retry_quarters`.
func _unscored(sim: Simulation, dir: EventDirector, now: int) -> void:
	if critic_uid > 0:
		sim.remove_critic(critic_uid)
	dir.critic_retry_quarter = now / sim.config.minutes_per_day / maxi(dir.days_per_quarter, 1) + dir.config.ev_int(TYPE, "retry_quarters")
	dir.end_event(sim, self, LOST, now, "critic_nobody")


## Order "rush_clean": the crew cleans the Penthouse before any other job (cost `rush_clean_cost`).
func on_order(sim: Simulation, dir: EventDirector, order_id: String, _now: int) -> bool:
	if order_id != ORDER_RUSH or rush or arrived:
		return false
	var cost: int = dir.config.ev_int(TYPE, "rush_clean_cost")
	if sim.model.funds - cost < dir.config.funds_floor:
		return false
	dir.charge(sim, self, cost, false)
	rush = true
	sim.rush_room_uid = target_uid
	return true


func on_end(sim: Simulation, dir: EventDirector) -> void:
	dir.critic_days.erase(visit_day)
	if sim.rush_room_uid == target_uid:
		sim.rush_room_uid = 0
	if critic_uid > 0:
		sim.remove_critic(critic_uid)


## Review card data for the UI: {scored, score, good, components}.
func review() -> Dictionary:
	return {"scored": score >= 0.0, "score": score, "components": components.duplicate()}


func extra_to_dict() -> Dictionary:
	return {"visit_day": visit_day, "critic_uid": critic_uid, "arrived": arrived, "score": score,
			"leave_min": leave_min, "rush": rush, "components": components.duplicate()}


func extra_from_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, ["visit_day", "critic_uid", "score", "leave_min"]) or not StateIO.has_bool(d, "arrived") \
			or not StateIO.has_bool(d, "rush") or not (d.get("components") is Dictionary):
		return false
	visit_day = int(d["visit_day"])
	critic_uid = int(d["critic_uid"])
	arrived = d["arrived"]
	score = float(d["score"])
	leave_min = int(d["leave_min"])
	rush = d["rush"]
	components = (d["components"] as Dictionary).duplicate()
	return true
