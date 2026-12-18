class_name FacilitySim
extends RefCounted
## Per-facility simulation numbers (the optional "sim" object in facilities.json).
## A facility without one has no people, no income and no upkeep.

var role: String = ""  ## "office_worker", "resident" or "" (no tenants)
var occupants: int = 0
var rent_per_quarter: int = 0
var sale_price: int = 0
var price_per_visit: int = 0
var upkeep_per_quarter: int = 0
var price_per_night: int = 0  ## hotel rooms
var clean_minutes: int = 0  ## hotel rooms
var seats: int = 0
var cars_min: int = 0  ## shafts
var cars_max: int = 0
var car_cost: int = 0
var upkeep_per_floor_per_quarter: int = 0
var upkeep_per_car_per_quarter: int = 0
var speed_mult: float = 1.0  ## shafts: car speed factor (express 3.0)
var car_capacity: int = 0  ## shafts: riders per car, 0 = the lifts.car_capacity default
var default_depart_wait_s: int = -1  ## shafts: door hold default in game seconds (legacy, pace inactive), -1 = the lifts default
## shafts: door hold default in SCREEN seconds at the default speed (two-clock pace, motion class). Used instead of
## default_depart_wait_s when pace is active (converted via G, see LiftSystem.depart_wait_for). -1 = not set.
var depart_wait_screen_s: float = -1.0
var group: String = ""  ## Neighbour/visit group id
var visit_seats: int = 0  ## Visit facilities: seats per sitting (cap_w)
var dwell_min: int = 0
var relief: float = 0.0  ## Stress taken off a served visitor
var v_day: int = 0  ## Visits per day at pull 1.0
var weekend_mult: float = 1.0
var windows: Array[Dictionary] = []  ## Weekday windows {from, to, weight}
var weekend_windows: Array[Dictionary] = []  ## Empty = the weekday windows
var spaces: int = 0  ## Car park
var fee_per_visit: int = 0  ## Car park
var stop_floor_kind: Array[String] = []  ## shafts: structure ids a stop floor must have under all cells, empty = any


## Builds from the parsed "sim" dictionary (empty dictionary gives the all-zero defaults).
static func from_dict(d: Dictionary) -> FacilitySim:
	var s := FacilitySim.new()
	s.role = str(d.get("role", ""))
	s.occupants = int(d.get("occupants", 0))
	s.rent_per_quarter = int(d.get("rent_per_quarter", 0))
	s.sale_price = int(d.get("sale_price", 0))
	s.price_per_visit = int(d.get("price_per_visit", 0))
	s.upkeep_per_quarter = int(d.get("upkeep_per_quarter", 0))
	s.price_per_night = int(d.get("price_per_night", 0))
	s.clean_minutes = int(d.get("clean_minutes", 0))
	s.seats = int(d.get("seats", 0))
	s.cars_min = int(d.get("cars_min", 0))
	s.cars_max = int(d.get("cars_max", 0))
	s.car_cost = int(d.get("car_cost", 0))
	s.upkeep_per_floor_per_quarter = int(d.get("upkeep_per_floor_per_quarter", 0))
	s.upkeep_per_car_per_quarter = int(d.get("upkeep_per_car_per_quarter", 0))
	s.speed_mult = float(d.get("speed_mult", 1.0))
	s.car_capacity = int(d.get("car_capacity", 0))
	s.default_depart_wait_s = int(d.get("default_depart_wait_s", -1))
	s.depart_wait_screen_s = float(d.get("depart_wait_screen_s", -1.0))
	s.group = str(d.get("group", ""))
	s.visit_seats = int(d.get("visit_seats", 0))
	s.dwell_min = int(d.get("dwell_min", 0))
	s.relief = float(d.get("relief", 0.0))
	s.v_day = int(d.get("v_day", 0))
	s.weekend_mult = float(d.get("weekend_mult", 1.0))
	s.spaces = int(d.get("spaces", 0))
	s.fee_per_visit = int(d.get("fee_per_visit", 0))
	for w: Variant in d.get("windows", []):
		s.windows.append(w as Dictionary)
	for w2: Variant in d.get("weekend_windows", []):
		s.weekend_windows.append(w2 as Dictionary)
	for k: Variant in d.get("stop_floor_kind", []):
		s.stop_floor_kind.append(str(k))
	return s


## Builds from a facility definition (null gives the defaults).
static func from_def(def: FacilityDef) -> FacilitySim:
	if def == null:
		return FacilitySim.new()
	return from_dict(def.sim)


## True when the facility moves tenants in.
func has_tenants() -> bool:
	return role != "" and role != "guest" and role != "guard" and occupants > 0


## True for hotel rooms (guests come from bookings, not tenancy).
func is_hotel() -> bool:
	return role == "guest" and price_per_night > 0


## True for visit facilities (bistro, boutique, event hall, cinema, clinic): external visitors.
func is_visit_facility() -> bool:
	return v_day > 0 and dwell_min > 0 and not windows.is_empty()


## Windows of the day type (weekend falls back to the weekday windows).
func windows_for(weekend: bool) -> Array[Dictionary]:
	return weekend_windows if weekend and not weekend_windows.is_empty() else windows


## True when the facility serves lunch.
func is_snack_bar() -> bool:
	return seats > 0


const _INT_KEYS: Array = ["occupants", "rent_per_quarter", "sale_price", "price_per_visit", "upkeep_per_quarter",
		"price_per_night", "clean_minutes", "seats", "cars_min", "cars_max", "car_cost",
		"upkeep_per_floor_per_quarter", "upkeep_per_car_per_quarter"]


## Save data (JSON safe). Same keys as the "sim" object in facilities.json.
func to_dict() -> Dictionary:
	var out: Dictionary = {"role": role}
	for k: String in _INT_KEYS:
		out[k] = get(k)
	return out


## Replaces the numbers. False and unchanged when malformed.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.has_str(d, "role") or not StateIO.nums(d, _INT_KEYS):
		return false
	role = String(d["role"])
	for k: String in _INT_KEYS:
		set(k, int(d[k]))
	return true
