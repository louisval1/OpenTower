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
var default_depart_wait_s: int = -1  ## shafts: door hold default, -1 = the lifts default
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


## True when the facility serves lunch.
func is_snack_bar() -> bool:
	return seats > 0
