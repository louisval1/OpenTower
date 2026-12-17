class_name StrategyMixed
extends StrategyOffice
## S4 mixed (run-007 next step): plays exactly like the office bot (S1) until the express lift unlocks (tier III),
## then fills new floors with offices and condos so residents reach `mixed_resident_target` of workers + residents.
## That gives the tier IV mix gate (no role above 0.60) and the capacity for content and wait. Lifts, sky lobbies,
## fire refill, the security post and the tier build lists (penthouse_critic, clinic, recycling_plant, transit_hub)
## come from S1. Condos are never rebuilt (re-let sale is $0), like S2 apartments.

const CONDO: String = "condo"


func id() -> String:
	return "S4"


func _step(s: BalanceSession) -> bool:
	if s.working_floor == 0:
		return s.advance_floor()
	if _build_step(s):
		return true
	if _want_early_security(s) and s.place_anywhere(SECURITY):
		return true
	if _want_bar_mixed(s):
		var bx: int = s.find_slot(BAR, s.working_floor)
		if bx >= 0 and s.place(BAR, Vector2i(bx, s.working_floor)):
			return true
	var kind: String = pick_room(s)
	var x: int = s.find_slot(kind, s.working_floor)
	if x < 0:
		kind = _other(kind)
		x = s.find_slot(kind, s.working_floor)
	if x >= 0 and _condo_ok(s, kind):
		return s.place(kind, Vector2i(x, s.working_floor))
	# Working floor full: refill holes below (fires) before opening a new floor.
	if _want_bar_mixed(s) and s.place_anywhere(BAR):
		return true
	if s.place_anywhere(pick_room(s)):
		return true
	if s.working_floor >= s.h_max():
		s.note_idle_if_rich()
		return false
	return s.advance_floor()


## Room kind to place next: a condo while residents are under the target share, else an office.
## Offices only until condos unlock (tier III).
func pick_room(s: BalanceSession) -> String:
	if not _condos_open(s):
		return OFFICE
	if BalanceRules.want_resident(_residents(s), _workers(s), resident_target(s)):
		return CONDO
	return OFFICE


func resident_target(s: BalanceSession) -> float:
	return float(s.cfg.get("mixed_resident_target", 0.45))


func _other(kind: String) -> String:
	return OFFICE if kind == CONDO else CONDO


func _condo_ok(s: BalanceSession, kind: String) -> bool:
	return kind != CONDO or _condos_open(s)


func _condos_open(s: BalanceSession) -> bool:
	return s.model.catalog.get_def(CONDO) != null \
			and s.model.check_place(CONDO, Vector2i(0, 1)) != TowerModel.Result.LOCKED


func _residents(s: BalanceSession) -> int:
	return s.count(CONDO) * s.occupants_of(CONDO)


func _workers(s: BalanceSession) -> int:
	return s.count(OFFICE) * s.occupants_of(OFFICE)


func _want_bar_mixed(s: BalanceSession) -> bool:
	if s.count_on_floor(BAR, s.working_floor) >= int(s.cfg["max_bars_per_floor"]):
		return false
	var people: int = _workers(s) + _residents(s)
	var frac: float = float(s.cfg["food_seat_frac"])
	if _residents(s) > 0:
		frac *= float(s.cfg["residential_food_mult"])
	return float(s.count(BAR) * s.seats_of(BAR)) < frac * float(people + s.occupants_of(OFFICE))
