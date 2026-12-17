class_name StrategyResidential
extends StrategyOffice
## S2 residential (spec 2.2): offices on floors 1-4, apartments from floor 5 up, kept at apartment:office >= 3:1
## by room count; snack bars sized for workers + residents; security post for the tier III build gate.
## Apartments are never rebuilt (re-let sale is $0 by design), only lifts are fixed.

const APARTMENT: String = "apartment"


func id() -> String:
	return "S2"


func rebuildable_ids() -> Array[String]:
	return [OFFICE, BAR]


func _step(s: BalanceSession) -> bool:
	if s.working_floor == 0:
		return s.advance_floor()
	if _want_security(s) and s.place_anywhere(SECURITY):
		return true
	if _want_bar_residents(s):
		var bx: int = s.find_slot(BAR, s.working_floor)
		if bx >= 0 and s.place(BAR, Vector2i(bx, s.working_floor)):
			return true
	var f: int = s.working_floor
	var apartments_ok: bool = f > int(s.cfg["stairs_top_floor"]) and s.count(APARTMENT) < int(s.cfg["apartment_office_ratio"]) * s.count(OFFICE)
	var kind: String = APARTMENT if apartments_ok else OFFICE
	var x: int = s.find_slot(kind, f)
	if x >= 0:
		return s.place(kind, Vector2i(x, f))
	if f >= s.h_max():
		s.note_idle_if_rich()
		return false
	return s.advance_floor()


func _want_bar_residents(s: BalanceSession) -> bool:
	if s.count_on_floor(BAR, s.working_floor) >= int(s.cfg["max_bars_per_floor"]):
		return false
	var people: int = s.count(OFFICE) * s.occupants_of(OFFICE) + s.count(APARTMENT) * s.occupants_of(APARTMENT)
	var next_room: int = maxi(s.occupants_of(OFFICE), s.occupants_of(APARTMENT))
	var frac: float = float(s.cfg["food_seat_frac"]) * float(s.cfg["residential_food_mult"])
	return float(s.count(BAR) * s.seats_of(BAR)) < frac * float(people + next_room)
