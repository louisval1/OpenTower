class_name Settlement
extends RefCounted
## Spec F5: running quarter ledger and history. Apartment sales are credited to funds at
## move-in (recorded here); everything else is posted at quarter end.

var current: Ledger = Ledger.new()
var history: Array[Ledger] = []


## rent_i = rent_per_quarter * occupied_days / days_per_quarter (integer).
static func rent_for(rent_per_quarter: int, occupied_days: int, days_per_quarter: int) -> int:
	return rent_per_quarter * occupied_days / days_per_quarter


func record_apartment_sale(amount: int) -> void:
	current.apartment_sales += amount


func record_snack_sale(amount: int) -> void:
	current.snack_sales += amount


## Finishes the quarter with the given rent and upkeep totals; returns the closed ledger.
func close_quarter(quarter: int, rent: int, upkeep: int) -> Ledger:
	var closed: Ledger = current
	closed.quarter = quarter
	closed.rent = rent
	closed.upkeep = upkeep
	history.append(closed)
	current = Ledger.new()
	return closed


## Funds change still owed at quarter end (apartment sales were already credited at move-in).
static func amount_to_post(ledger: Ledger) -> int:
	return ledger.net() - ledger.apartment_sales
