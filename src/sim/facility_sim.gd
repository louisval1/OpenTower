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
var seats: int = 0


## Builds from the parsed "sim" dictionary (empty dictionary gives the all-zero defaults).
static func from_dict(d: Dictionary) -> FacilitySim:
	var s := FacilitySim.new()
	s.role = str(d.get("role", ""))
	s.occupants = int(d.get("occupants", 0))
	s.rent_per_quarter = int(d.get("rent_per_quarter", 0))
	s.sale_price = int(d.get("sale_price", 0))
	s.price_per_visit = int(d.get("price_per_visit", 0))
	s.upkeep_per_quarter = int(d.get("upkeep_per_quarter", 0))
	s.seats = int(d.get("seats", 0))
	return s


## Builds from a facility definition (null gives the defaults).
static func from_def(def: FacilityDef) -> FacilitySim:
	if def == null:
		return FacilitySim.new()
	return from_dict(def.sim)


## True when the facility moves tenants in.
func has_tenants() -> bool:
	return role != "" and occupants > 0


## True when the facility serves lunch.
func is_snack_bar() -> bool:
	return seats > 0
