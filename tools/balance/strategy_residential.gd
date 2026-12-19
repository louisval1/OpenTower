class_name StrategyResidential
extends StrategyOffice
## S2 residential (spec 2.2): offices on floors 1-4, apartments from floor 5 up, kept at apartment:office >= 3:1
## by room count; snack bars sized for workers + residents; security post for the tier III build gate.
## Apartments are never rebuilt (re-let sale is $0 by design), only lifts are fixed.

const APARTMENT: String = "apartment"
const CONDO: String = "condo"


func id() -> String:
	return "S2"


func rebuildable_ids() -> Array[String]:
	return [OFFICE, BAR]


## Residential rooms are small (condo 1 occupant per 8 cells, apartment 1 per 14, office 2 per 9), so one floor takes
## ~10 actions and the shared 40 actions/day cap (80 per 2-day quarter) paced the tower at ~8 floors/quarter with
## ~2M idle. While cash is idle (funds > `residential_rich_mult` x reserve) the bot gets `residential_rich_actions`
## extra actions a day; the lift/reserve rules still gate every purchase, so this only removes the artificial cap.
func act(s: BalanceSession) -> void:
	s.begin_day()
	s.action_bonus = 0
	if s.model.funds > float(s.cfg.get("residential_rich_mult", 6.0)) * float(s.reserve_cash()):
		s.action_bonus = int(s.cfg.get("residential_rich_actions", 80))
	s.run_rebuilds(rebuildable_ids())
	s.lift_step()
	var guard: int = 0
	while s.actions_today < s.action_cap() and guard < 300:
		guard += 1
		if not _step(s):
			break


func _step(s: BalanceSession) -> bool:
	if s.working_floor == 0:
		return s.advance_floor()
	if _build_step(s):
		return true
	if _want_bar_residents(s):
		var bx: int = s.find_slot(BAR, s.working_floor)
		if bx >= 0 and s.place(BAR, Vector2i(bx, s.working_floor)):
			return true
	var f: int = s.working_floor
	var above_stairs: bool = f > int(s.cfg["stairs_top_floor"])
	var kind: String = OFFICE
	if _condos_open(s):
		if above_stairs and BalanceRules.condo_fits(_residents(s), s.count(OFFICE) * s.occupants_of(OFFICE),
				s.occupants_of(CONDO), _max_resident_share(s)):
			kind = CONDO
	elif above_stairs and float(s.count(APARTMENT)) < _apartment_ratio(s) * float(s.count(OFFICE)):
		kind = APARTMENT
	var x: int = s.find_slot(kind, f)
	if x >= 0:
		return s.place(kind, Vector2i(x, f))
	if f >= s.h_max():
		s.note_idle_if_rich()
		return false
	return s.advance_floor()


## Apartment:office room ratio. Until the express lift unlocks (tier III) the tower is capped at h_max floors, where
## apartments (0.14 occupants per cell) cannot reach the tier III size gate at the spec 3:1 ratio, so the bot builds
## `apartment_office_ratio_pre_t3` until then (run-005: 3:1 stalls at 456 people on 29 floors).
func _apartment_ratio(s: BalanceSession) -> float:
	if s.h_max() <= int(s.cfg["h_max"]):
		return float(s.cfg.get("apartment_office_ratio_pre_t3", s.cfg["apartment_office_ratio"]))
	return float(s.cfg["apartment_office_ratio"])


## Condos replace apartments as the resident room once tier III unlocks them.
func _condos_open(s: BalanceSession) -> bool:
	return s.model.catalog.get_def(CONDO) != null and s.model.check_place(CONDO, Vector2i(0, 1)) != TowerModel.Result.LOCKED


func _residents(s: BalanceSession) -> int:
	return s.count(APARTMENT) * s.occupants_of(APARTMENT) + s.count(CONDO) * s.occupants_of(CONDO)


## Largest resident share of (residents + workers) the bot allows: the next tier's mix cap minus a margin,
## at most `condo_res_share`, at least 0.5 (two roles cannot both be under 0.5; guests and visitors must close it).
func _max_resident_share(s: BalanceSession) -> float:
	var share: float = float(s.cfg["condo_res_share"])
	var row: PrestigeConfig.Row = s.sim.prestige.row_for(s.sim.tier() + 1)
	if row != null and row.mix > 0.0:
		share = minf(share, row.mix - float(s.cfg["condo_mix_margin"]))
	return maxf(share, 0.5)


func _want_bar_residents(s: BalanceSession) -> bool:
	if s.count_on_floor(BAR, s.working_floor) >= int(s.cfg["max_bars_per_floor"]):
		return false
	var people: int = s.count(OFFICE) * s.occupants_of(OFFICE) + _residents(s)
	var next_room: int = maxi(s.occupants_of(OFFICE), s.occupants_of(CONDO if _condos_open(s) else APARTMENT))
	var frac: float = float(s.cfg["food_seat_frac"]) * float(s.cfg["residential_food_mult"])
	return float(s.count(BAR) * s.seats_of(BAR)) < frac * float(people + next_room)
