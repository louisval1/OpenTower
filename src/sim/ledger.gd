class_name Ledger
extends RefCounted
## One quarter's money lines, kept for the later finance report.

var quarter: int = 0
var rent: int = 0
var snack_sales: int = 0
var apartment_sales: int = 0
var upkeep: int = 0


## net = rent + sales - upkeep (may be negative).
func net() -> int:
	return rent + snack_sales + apartment_sales - upkeep
