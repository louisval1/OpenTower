class_name BalanceStrategy
extends RefCounted
## Strategy interface of the balance bot. One instance plays one session; `act` runs once per day at 00:00.
## Subclasses override the methods below. The base class is the "not implemented" stub (verdict not_implemented).

## Short id used in run ids and files: "S1", "S2", "S3", "S4".
func id() -> String:
	return "S0"


## True when the strategy plays; false makes the runner report `not_implemented` without simulating.
func is_implemented() -> bool:
	return false


## Facility ids the red-facility rebuild rule may bulldoze and re-place (spec 2.0 rebuild step 3).
func rebuildable_ids() -> Array[String]:
	return []


## Daily decision: spend within the session's reserve rule and the per-day action cap.
func act(_s: BalanceSession) -> void:
	pass


## Builds a strategy by id ("S1"/"office", "S2"/"residential", "S3"/"hotel", "S4"/"mixed"); null when unknown.
static func create(name_or_id: String) -> BalanceStrategy:
	match name_or_id.to_lower():
		"s1", "office":
			return StrategyOffice.new()
		"s2", "residential":
			return StrategyResidential.new()
		"s3", "hotel":
			return StrategyHotel.new()
		"s4", "mixed":
			return StrategyMixed.new()
	return null
