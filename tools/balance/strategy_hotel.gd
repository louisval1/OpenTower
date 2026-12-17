class_name StrategyHotel
extends StrategyOffice
## S3 hotel/leisure (spec 2.3): plays S1 until tier II is awarded, then new floors alternate 60 % hotel / 40 % office
## by floor count. The first hotel floor gets a cleaning crew and a service lift column (kept free of rooms);
## one crew per 20 rooms, one snack bar per hotel floor, security post after the first hotel floor.
## Penthouses only above floor 20, one per hotel floor.

const SINGLE: String = "hotel_single"
const DOUBLE: String = "hotel_double"
const PENTHOUSE: String = "hotel_penthouse"
const CREW: String = "cleaning_crew"

var _floor_kind: Dictionary = {}  ## floor -> "hotel" | "office"
var _hotel_floors: int = 0
var _office_floors_b: int = 0  ## Office floors started in phase B.


func id() -> String:
	return "S3"


func rebuildable_ids() -> Array[String]:
	return [OFFICE, BAR]


func _rooms(s: BalanceSession) -> int:
	return s.count(SINGLE) + s.count(DOUBLE) + s.count(PENTHOUSE)


func _kind_of(s: BalanceSession, f: int) -> String:
	if not _floor_kind.has(f):
		var hotel: bool = false
		if s.model.check_place(SINGLE, Vector2i(0, 1)) != TowerModel.Result.LOCKED and s.sim.tier() >= 2:
			hotel = float(_hotel_floors) < float(s.cfg["hotel_floor_frac"]) * float(_hotel_floors + _office_floors_b + 1)
			if hotel:
				_hotel_floors += 1
			else:
				_office_floors_b += 1
		_floor_kind[f] = "hotel" if hotel else "office"
		if hotel:
			_start_hotel_floor(s, f)
	return str(_floor_kind[f])


## Crew, service lift and snack bar of a freshly started hotel floor (cost-gated; retried by _step otherwise).
func _start_hotel_floor(s: BalanceSession, f: int) -> void:
	if s.count(CREW) == 0:
		var cx: int = s.find_slot(CREW, f)
		if cx >= 0:
			s.place(CREW, Vector2i(cx, f))
	if s.service_top < 0 and s.count_on_floor(CREW, f) > 0:
		s.place_service_lift(f, mini(s.h_max(), f + int(s.cfg["shaft_chunk_floors"]) - 1))


func _step(s: BalanceSession) -> bool:
	if s.working_floor == 0:
		return s.advance_floor()
	var f: int = s.working_floor
	var kind: String = _kind_of(s, f)
	if kind == "hotel" and _hotel_support(s, f):
		return true
	if (_want_security(s) or (_hotel_floors > 0 and s.count(SECURITY) == 0 and _rooms(s) > 0)) and s.place_anywhere(SECURITY):
		return true
	if _want_bar(s):
		var bx: int = s.find_slot(BAR, f)
		if bx >= 0 and s.place(BAR, Vector2i(bx, f)):
			return true
	if kind == "hotel":
		var room: String = _next_room(s, f)
		var x: int = s.find_slot(room, f) if room != "" else -1
		if x < 0 and room == PENTHOUSE:
			room = SINGLE
			x = s.find_slot(room, f)
		if x >= 0:
			return s.place(room, Vector2i(x, f))
	else:
		var ox: int = s.find_slot(OFFICE, f)
		if ox >= 0:
			return s.place(OFFICE, Vector2i(ox, f))
	if f >= s.h_max():
		s.note_idle_if_rich()
		return false
	if s.service_top >= 0 and s.service_top < f + 1 and s.service_top < s.h_max():
		var top: int = mini(s.h_max(), f + int(s.cfg["shaft_chunk_floors"]))
		if not s.extend_service_lift(top):
			return false
	return s.advance_floor()


## Crew / service lift / bar upkeep of the hotel side; true when an action fired.
func _hotel_support(s: BalanceSession, f: int) -> bool:
	if s.count(CREW) == 0 or s.service_top < 0:
		_start_hotel_floor(s, f)
		return false
	if s.count(CREW) * int(s.cfg["rooms_per_crew"]) < _rooms(s):
		var cx: int = s.find_slot(CREW, f)
		if cx >= 0 and s.place(CREW, Vector2i(cx, f)):
			return true
	if s.count_on_floor(BAR, f) == 0:
		var bx: int = s.find_slot(BAR, f)
		if bx >= 0 and s.place(BAR, Vector2i(bx, f)):
			return true
	return false


## Alternating single / double, one penthouse per hotel floor above floor 20; "" when the floor is at the cap.
func _next_room(s: BalanceSession, f: int) -> String:
	if f > int(s.cfg["penthouse_min_floor"]) and s.count_on_floor(PENTHOUSE, f) == 0:
		return PENTHOUSE
	var singles: int = s.count_on_floor(SINGLE, f)
	var doubles: int = s.count_on_floor(DOUBLE, f)
	if singles + doubles >= int(s.cfg["max_hotel_rooms_per_floor"]):
		return ""
	return SINGLE if singles <= doubles else DOUBLE
