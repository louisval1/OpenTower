class_name StrategyOffice
extends BalanceStrategy
## S1 office-heavy (spec 2.1): offices fill each floor, snack bars keep seats >= food_seat_frac x workers,
## lifts (shared rules) and a security post for the tier III build gate. No apartments, no hotels.

const OFFICE: String = "office"
const BAR: String = "snack_bar"
const SECURITY: String = "security_post"
const CREW: String = "cleaning_crew"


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
		if s.place_anywhere(id):
			return true
	return false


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
