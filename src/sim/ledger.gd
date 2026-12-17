class_name Ledger
extends RefCounted
## One quarter's money lines, kept for the later finance report (spec m4 FF1).

var quarter: int = 0
var rent: int = 0
var snack_sales: int = 0
var apartment_sales: int = 0
var hotel_stays: int = 0  ## Room income posted at check-out.
var visit_sales: int = 0  ## Visitor income (FV1).
var parking_fees: int = 0  ## Car park fees.
var upkeep: int = 0
var construction_spent: int = 0  ## Money spent building during the quarter.
var construction_refunded: int = 0  ## Refunds (bulldoze, undo, removed cars) during the quarter.
var grants: int = 0  ## Tier grants credited in the quarter.
var closing_funds: int = 0  ## Funds right after the quarter was posted.
var event_bonus: int = 0  ## Time capsule cash; credited to funds when found (not part of net()).
var event_costs: int = 0  ## Event orders paid (brigade, police, generator, ...); debited when paid.
var event_losses: int = 0  ## Event losses (scare, power cut); debited when charged.


## Operating net = rent + sales - upkeep (may be negative; construction is not included).
func net() -> int:
	return income_total() - upkeep


func income_total() -> int:
	return rent + snack_sales + apartment_sales + hotel_stays + visit_sales + parking_fees


func construction_net() -> int:
	return construction_spent - construction_refunded


func costs_total() -> int:
	return construction_net() + upkeep


## FF1 net = income_total - costs_total (grants are separate).
func total_net() -> int:
	return income_total() - costs_total()


## Event money net: bonus - costs - losses. Already applied to funds when it happened, so it is
## never part of the quarter-end posting (`net()` and `income_total()` leave it out).
func event_net() -> int:
	return event_bonus - event_costs - event_losses


const _EVENT_FIELDS: Array[String] = ["event_bonus", "event_costs", "event_losses"]
const _FIELDS: Array[String] = ["quarter", "rent", "snack_sales", "apartment_sales", "hotel_stays",
		"upkeep", "construction_spent", "construction_refunded", "grants", "closing_funds"]


## Save state as JSON-safe data: every money line as an int.
func to_dict() -> Dictionary:
	var out: Dictionary = {}
	for f: String in _FIELDS:
		out[f] = int(get(f))
	for f: String in _EVENT_FIELDS:
		out[f] = int(get(f))
	return out


## Restores `to_dict()` data. Returns false and changes nothing unless every field is a number.
func load_dict(d: Dictionary) -> bool:
	for f: String in _FIELDS:
		var v: Variant = d.get(f)
		if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
			return false
	for f: String in _FIELDS:
		set(f, int(d[f]))
	for f: String in _EVENT_FIELDS:  # optional: saves from before M6 have none
		var ev: Variant = d.get(f, 0)
		set(f, int(ev) if typeof(ev) == TYPE_INT or typeof(ev) == TYPE_FLOAT else 0)
	return true
