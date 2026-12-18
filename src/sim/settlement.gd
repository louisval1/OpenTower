class_name Settlement
extends RefCounted
## Spec F5: running quarter ledger and history. Apartment sales are credited to funds at
## move-in (recorded here); everything else is posted at quarter end.

var current: Ledger = Ledger.new()
var history: Array[Ledger] = []
var max_history: int = 0  ## Quarters kept (oldest trimmed); 0 keeps all.

## Staff ledger VIEW (utilities Stage A). Display only: the wages are already inside each facility's
## `upkeep_per_quarter`, so nothing here is charged, saved or hashed.
const STAFF_TRADES: Array[String] = ["technical", "cleaning", "security", "service"]
## Facility id -> staff trade. Technical (maintenance offices) and service (desks, porters) have no
## facility yet, so they read 0 until later stages add them. The Service Lift is a shaft, not wages.
const STAFF_TRADE_OF: Dictionary = {"cleaning_crew": "cleaning", "security_post": "security"}


## rent_i = rent_per_quarter * occupied_days / days_per_quarter (integer).
static func rent_for(rent_per_quarter: int, occupied_days: int, days_per_quarter: int) -> int:
	return rent_per_quarter * occupied_days / days_per_quarter


func record_apartment_sale(amount: int) -> void:
	current.apartment_sales += amount


func record_hotel_stay(amount: int) -> void:
	current.hotel_stays += amount


func record_visit_sale(amount: int) -> void:
	current.visit_sales += amount


func record_parking_fee(amount: int) -> void:
	current.parking_fees += amount


func record_snack_sale(amount: int) -> void:
	current.snack_sales += amount


## Finishes the quarter with the given rent and upkeep totals; returns the closed ledger.
func close_quarter(quarter: int, rent: int, upkeep: int, construction: Dictionary = {}) -> Ledger:
	var closed: Ledger = current
	closed.quarter = quarter
	closed.rent = rent
	closed.upkeep = upkeep
	closed.construction_spent = int(construction.get("spent", 0))
	closed.construction_refunded = int(construction.get("refunded", 0))
	history.append(closed)
	while max_history > 0 and history.size() > max_history:
		history.pop_front()
	current = Ledger.new()
	return closed


## Funds change still owed at quarter end (apartment sales were already credited at move-in).
static func amount_to_post(ledger: Ledger) -> int:
	return ledger.net() - ledger.apartment_sales


func record_event_cost(amount: int) -> void:
	current.event_costs += amount


func record_event_loss(amount: int) -> void:
	current.event_losses += amount


func record_event_bonus(amount: int) -> void:
	current.event_bonus += amount


func record_grant(amount: int) -> void:
	current.grants += amount


## Trend arrow of net vs the previous quarter: 1 up, -1 down, 0 flat (within flat_band of |previous|).
static func trend(net: int, previous_net: int, flat_band: float) -> int:
	var diff: int = net - previous_net
	if absf(float(diff)) <= flat_band * absf(float(previous_net)):
		return 0
	return 1 if diff > 0 else -1


## Save state as JSON-safe data: the running ledger and the history (oldest first).
## `max_history` is config-derived and not saved.
func to_dict() -> Dictionary:
	var hist: Array = []
	for l: Ledger in history:
		hist.append(l.to_dict())
	return {"current": current.to_dict(), "history": hist}


## Restores `to_dict()` data. Returns false and changes nothing on malformed data.
func load_dict(d: Dictionary) -> bool:
	if not (d.get("current") is Dictionary) or not (d.get("history") is Array):
		return false
	var cur := Ledger.new()
	if not cur.load_dict(d["current"]):
		return false
	var hist: Array[Ledger] = []
	for row: Variant in d["history"]:
		var l := Ledger.new()
		if not (row is Dictionary) or not l.load_dict(row):
			return false
		hist.append(l)
	current = cur
	history = hist
	return true


## Splits staffed-facility upkeep by trade. `rows` is [{def_id: String, upkeep: int}]; returns
## {technical, cleaning, security, service, total} (ints). Unstaffed facilities are ignored, and the
## total is exactly the sum of the sub-lines.
static func staff_split(rows: Array) -> Dictionary:
	var out: Dictionary = {"technical": 0, "cleaning": 0, "security": 0, "service": 0, "total": 0}
	for r: Variant in rows:
		var trade: String = String(STAFF_TRADE_OF.get(String((r as Dictionary).get("def_id", "")), ""))
		if trade == "":
			continue
		var amount: int = int((r as Dictionary).get("upkeep", 0))
		out[trade] = int(out[trade]) + amount
		out["total"] = int(out["total"]) + amount
	return out


## Base `upkeep_per_quarter` of every placed facility, as `staff_split` rows (before the size
## multiplier that the quarter close applies to the whole upkeep).
static func staff_rows(model: TowerModel) -> Array:
	var rows: Array = []
	for pl: TowerModel.Placement in model.placements():
		if STAFF_TRADE_OF.has(pl.def_id):
			rows.append({"def_id": pl.def_id, "upkeep": int(model.catalog.get_def(pl.def_id).sim.get("upkeep_per_quarter", 0))})
	return rows
