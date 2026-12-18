class_name StrategyMixed
extends StrategyOffice
## S4 mixed (run-007 next step): plays exactly like the office bot (S1) until the express lift unlocks (tier III),
## then fills new floors with offices and condos so residents reach `mixed_resident_target` of workers + residents.
## That gives the tier IV mix gate (no role above 0.60) and the capacity for content and wait. Lifts, sky lobbies,
## fire refill, the security post and the tier build lists (penthouse_critic, clinic, recycling_plant, transit_hub)
## come from S1. Condos are never rebuilt (re-let sale is $0), like S2 apartments.

const CONDO: String = "condo"
const HOTEL: String = "hotel_double"
const HUB: String = "transit_hub"
const LANDMARK_FROM_TIER: int = 5

var _converted_today: int = 0


func id() -> String:
	return "S4"


func act(s: BalanceSession) -> void:
	_converted_today = 0
	super.act(s)


func _step(s: BalanceSession) -> bool:
	if s.working_floor == 0:
		return s.advance_floor()
	if _build_step(s):
		return true
	if _landmark_step(s):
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
		kind = _other(s, kind)
		x = s.find_slot(kind, s.working_floor)
	if x >= 0 and _condo_ok(s, kind):
		return s.place(kind, Vector2i(x, s.working_floor))
	# Working floor full: refill holes below (fires) before opening a new floor.
	if _want_bar_mixed(s) and s.place_anywhere(BAR):
		return true
	if s.place_anywhere(pick_room(s)):
		return true
	if s.working_floor >= s.h_max():
		if _convert_office(s):
			return true
		s.note_idle_if_rich()
		return false
	return s.advance_floor()


## Landmark prerequisites once tier V is held (`landmark_from_tier`, 5): missing sky lobby runs on floors already built
## (concourse floors 30, 60, 90 get theirs as the tower climbs; this retries a refused one), then the Sky Garden.
## The garden's express stop is switched on by the model when it is placed. True when something was built.
func _landmark_step(s: BalanceSession) -> bool:
	if s.sim.tier() < LANDMARK_FROM_TIER or s.sim.tier_state.landmark_achieved:
		return false
	if s.sim.sky_lobby_count() < int(s.sim.prestige.landmark_sky_lobbies):
		for c: int in range(s.sky_first(), mini(s.working_floor, s.h_max()) + 1, s.sky_every()):
			if s.model.structure_at(Vector2i(0, c)) != "sky_lobby" and s.is_concourse(c) and s.ensure_concourse(c):
				return true
	if not s.sim.garden_ok():
		return s.place_garden()
	return false


## Room kind to place next: a condo while residents are under the target share, else an office.
## Offices only until condos unlock (tier III).
func pick_room(s: BalanceSession) -> String:
	if not _condos_open(s):
		return OFFICE
	if tier_v_mode(s):
		return _v_kind(s)
	if BalanceRules.want_resident(_residents(s), _workers(s), resident_target(s)):
		return CONDO
	return OFFICE


## True from tier IV (`mixed_v.from_tier`): the tower is steered to the tier V mix gate (no role above 0.50).
func tier_v_mode(s: BalanceSession) -> bool:
	return s.sim.tier() >= int((s.cfg["mixed_v"] as Dictionary)["from_tier"])


## Room for tier V mode: office, condo or hotel_double by `BalanceRules.tier_v_pick`.
func _v_kind(s: BalanceSession) -> String:
	var pick: String = BalanceRules.tier_v_pick(_workers(s), _residents(s), _guests(s), s.count(HOTEL),
			s.cfg["mixed_v"] as Dictionary)
	match pick:
		"hotel":
			return HOTEL
		"condo":
			return CONDO
	return OFFICE


## Guests booked tonight in the last census (0 before the first one).
func _guests(s: BalanceSession) -> int:
	return int(s.sim.last_census().get("guest", 0))


## Tower full and offices over the mix trigger: bulldoze the top-most office and put the picked room on its floor.
## At most `convert_per_day` a day. True when a room was placed.
func _convert_office(s: BalanceSession) -> bool:
	if not tier_v_mode(s):
		return false
	var v: Dictionary = s.cfg["mixed_v"] as Dictionary
	if _converted_today >= int(v["convert_per_day"]) \
			or not BalanceRules.office_over(_workers(s), _residents(s), _guests(s), float(v["convert_trigger"])):
		return false
	var kind: String = _v_kind(s)
	if kind == OFFICE:
		kind = HOTEL
	var cost: int = s.model.catalog.get_def(kind).cost
	if not BalanceRules.can_afford(s.model.funds, cost, s.reserve_cash()):
		return false
	var best: TowerModel.Placement = null
	for p: TowerModel.Placement in s.model.placements():
		if p.def_id == OFFICE and (best == null or p.cell.y > best.cell.y):
			best = p
	if best == null or s.model.bulldoze(best.cell) != TowerModel.Result.OK:
		return false
	_converted_today += 1
	var x: int = s.find_slot(kind, best.cell.y)
	return x >= 0 and s.place(kind, Vector2i(x, best.cell.y))


## The Transit Hub goes underground with its own stairs (`BalanceSession.place_hub`); other ids as the office bot.
func _place_build_id(s: BalanceSession, id: String) -> bool:
	if id == HUB:
		return s.place_hub()
	return super._place_build_id(s, id)


func resident_target(s: BalanceSession) -> float:
	return float(s.cfg.get("mixed_resident_target", 0.45))


func _other(s: BalanceSession, kind: String) -> String:
	if tier_v_mode(s):
		return HOTEL if kind == CONDO else CONDO  # tier V mode never falls back to an office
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
