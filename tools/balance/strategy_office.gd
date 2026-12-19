class_name StrategyOffice
extends BalanceStrategy
## S1 office-heavy (spec 2.1): offices fill each floor, snack bars keep seats >= food_seat_frac x workers,
## lifts (shared rules) and a security post for the tier III build gate. No apartments, no hotels.

const OFFICE: String = "office"
const BAR: String = "snack_bar"
const SECURITY: String = "security_post"
const CREW: String = "cleaning_crew"
const SUITE: String = "penthouse_critic"


func id() -> String:
	return "S1"


func is_implemented() -> bool:
	return true


func rebuildable_ids() -> Array[String]:
	return [OFFICE, BAR]


func act(s: BalanceSession) -> void:
	s.begin_day()
	s.run_rebuilds(rebuildable_ids())
	s.lift_step()
	var guard: int = 0
	while s.actions_today < s.action_cap() and guard < 300:
		guard += 1
		if not _step(s):
			break


## One rule evaluation in spec order; true when an action fired.
func _step(s: BalanceSession) -> bool:
	if s.working_floor == 0:
		return s.advance_floor()
	if _build_step(s):
		return true
	if _want_early_security(s) and s.place_anywhere(SECURITY):
		return true
	if _want_bar(s):
		var bx: int = s.find_slot(BAR, s.working_floor)
		if bx >= 0 and s.place(BAR, Vector2i(bx, s.working_floor)):
			return true
	var ox: int = s.find_slot(OFFICE, s.working_floor)
	if ox >= 0:
		return s.place(OFFICE, Vector2i(ox, s.working_floor))
	# Working floor full: refill holes left below by M6 fires (destroyed rooms) before opening a new floor.
	if _want_bar(s) and s.place_anywhere(BAR):
		return true
	if s.place_anywhere(OFFICE):
		return true
	if s.working_floor >= s.h_max():
		s.note_idle_if_rich()
		return false
	return s.advance_floor()


func _want_bar(s: BalanceSession) -> bool:
	if s.count_on_floor(BAR, s.working_floor) >= int(s.cfg["max_bars_per_floor"]):
		return false
	var workers: int = s.count(OFFICE) * s.occupants_of(OFFICE)
	return float(s.count(BAR) * s.seats_of(BAR)) < float(s.cfg["food_seat_frac"]) * float(workers + s.occupants_of(OFFICE))


## Security post before the tier whose build list names it, once population nears the size gate.
func _want_security(s: BalanceSession) -> bool:
	if s.count(SECURITY) > 0:
		return false
	var row: PrestigeConfig.Row = s.sim.prestige.row_for(s.sim.tier() + 1)
	if row == null or not row.build.has(SECURITY):
		return false
	if s.model.check_place(SECURITY, Vector2i(0, 1)) == TowerModel.Result.LOCKED:
		return false
	return float(s.sim.population()) >= float(s.cfg["security_pop_frac"]) * row.size


## M6: fires start at tier II, and a Security Post puts them out. Build one as soon as tier II is held,
## not only when the tier III build list names it near the size gate.
func _want_early_security(s: BalanceSession) -> bool:
	return s.sim.tier() >= 2 and s.count(SECURITY) == 0 \
			and s.model.check_place(SECURITY, Vector2i(0, 1)) != TowerModel.Result.LOCKED


## Next tier's build list (assets/data/prestige_tiers.json): places the first listed id that exists in the catalog,
## is unlocked, is not yet placed and whose population gate (security_pop_frac x size) is near. `sky_lobby` is
## built by the session at floor 30. Ids absent from facilities.json are recorded in `s.missing_ids` (data gap).
func _build_step(s: BalanceSession) -> bool:
	if crew_rule_enabled() and _crew_step(s):
		return true
	var row: PrestigeConfig.Row = s.sim.prestige.row_for(s.sim.tier() + 1)
	if row == null or float(s.sim.population()) < float(s.cfg["security_pop_frac"]) * row.size:
		return false
	for id: String in row.build:
		if id == "sky_lobby":
			continue
		if s.model.catalog.get_def(id) == null:
			s.missing_ids[id] = row.tier
			continue
		if s.count(id) > 0 or s.model.check_place(id, Vector2i(0, 1)) == TowerModel.Result.LOCKED:
			continue
		if _place_build_id(s, id):
			return true
	return false


## Places one tier build-list id; the office bot puts it on the first floor with a free slot. Overridden by bots
## that know rooms `place_anywhere` cannot reach (the mixed bot's underground Transit Hub).
func _place_build_id(s: BalanceSession, id: String) -> bool:
	var rs: Dictionary = s.reserved_slot(id)
	if not rs.is_empty() and int(rs["floor"]) <= s.working_floor and s.ensure_slab(int(rs["floor"]), int(rs["x"]), int(rs["w"])) \
			and s.place(id, Vector2i(int(rs["x"]), int(rs["floor"]))):
		return true
	return s.place_anywhere(id)


## Critic Suite and its crew on the slots reserved on a low floor (`critic_reserve`): crew first, then the suite.
## False when nothing is reserved or the slot is gone, so the caller falls back to `place_anywhere`.
func _reserved_critic_step(s: BalanceSession) -> bool:
	if s.count(CREW) == 0:
		var rc: Dictionary = s.reserved_slot(CREW)
		if not rc.is_empty() and s.place(CREW, Vector2i(int(rc["x"]), int(rc["floor"]))):
			return true
		return s.place_anywhere(CREW)
	var rs: Dictionary = s.reserved_slot(SUITE)
	if rs.is_empty() or int(rs["floor"]) > s.working_floor:
		return false
	return s.place(SUITE, Vector2i(int(rs["x"]), int(rs["floor"])))


## False for the hotel bot, which sizes its own crews (and service lift) from its hotel rooms.
func crew_rule_enabled() -> bool:
	return true


## Critic/hotel rooms placed (the rooms a cleaning crew serves).
func _guest_rooms(s: BalanceSession) -> int:
	var n: int = 0
	for id: String in ["hotel_single", "hotel_double", "hotel_penthouse"]:
		n += s.count(id)
	return n


## Builds a cleaning crew while fewer than BalanceRules.crews_wanted exist (above ground, first floor with a slot).
func _crew_step(s: BalanceSession) -> bool:
	var want: int = BalanceRules.crews_wanted(s.count("penthouse_critic"), _guest_rooms(s), int(s.cfg["rooms_per_crew"]))
	return s.count(CREW) < want and s.place_anywhere(CREW)


## Critic Suite (run-008): built once the last settled Size is >= `critic_size_frac` x the tier size, so it is clean
## and vacant at the first eligible quarter-start check. It sits on a low floor (<= `critic_max_floor`) beside its
## cleaning crew, which is built first (a visited suite is DIRTY and only a crew cleans it). With no low slot the
## suite waits until Size reaches the tier size, then goes anywhere.
func _critic_step(s: BalanceSession, tier_size: float) -> bool:
	if not _size_near(s, tier_size):
		return false
	var cap: int = mini(int(s.cfg.get("critic_max_floor", 20)), s.working_floor)
	if s.count(CREW) == 0:
		var cf: int = _low_floor_for_both(s, cap)
		if cf < 0:
			cf = _low_floor_with(s, CREW, cap)
		if cf >= 0:
			return s.place(CREW, Vector2i(s.find_slot(CREW, cf), cf))
		return s.place_anywhere(CREW)
	for f: int in range(1, cap + 1):
		var x: int = s.find_slot(SUITE, f)
		if x >= 0:
			return s.place(SUITE, Vector2i(x, f))
	if _last_size(s) >= tier_size:
		return s.place_anywhere(SUITE)
	return false


func _last_size(s: BalanceSession) -> float:
	var hist: Array = s.sim.tier_state.history
	return float((hist.back() as Dictionary).get("size", 0.0)) if not hist.is_empty() else 0.0


func _size_near(s: BalanceSession, tier_size: float) -> bool:
	return _last_size(s) >= float(s.cfg.get("critic_size_frac", 0.85)) * tier_size


func _low_floor_with(s: BalanceSession, id: String, cap: int) -> int:
	for f: int in range(1, cap + 1):
		if s.find_slot(id, f) >= 0:
			return f
	return -1


## Lowest floor <= cap with disjoint free slots for the crew and the suite (so both fit on one floor).
func _low_floor_for_both(s: BalanceSession, cap: int) -> int:
	var wc: int = s.model.catalog.get_def(CREW).width
	var ws: int = s.model.catalog.get_def(SUITE).width
	for f: int in range(1, cap + 1):
		var xc: int = s.find_slot(CREW, f)
		var xs: int = s.find_slot(SUITE, f)
		if xc >= 0 and xs >= 0 and (xs + ws <= xc or xc + wc <= xs):
			return f
	return -1
