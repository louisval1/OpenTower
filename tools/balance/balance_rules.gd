class_name BalanceRules
extends RefCounted
## Pure shared rules of the balance bot (spec 2.0), kept free of engine state so they unit-test.


## Cash the bot must keep after any purchase: upkeep_mult x last-quarter upkeep + queue_mult x queued
## construction, never below reserve_min; only reserve_min before the first ledger exists.
static func reserve(last_upkeep: int, queue: int, has_ledger: bool, cfg: Dictionary) -> int:
	var rmin: int = int(cfg["reserve_min"])
	if not has_ledger:
		return rmin
	var r: float = float(cfg["reserve_upkeep_mult"]) * float(last_upkeep) \
			+ float(cfg["reserve_queue_mult"]) * float(queue)
	return maxi(rmin, int(ceilf(r)))


## True when buying something for `cost` leaves at least `reserve_cash` in funds.
static func can_afford(funds: int, cost: int, reserve_cash: int) -> bool:
	return funds - cost >= reserve_cash


## Zone stops of shaft `index` (0-based) of `n` shafts reaching `top`: lobby plus floors
## [1 + i*top/n .. (i+1)*top/n] (spec 2.0 zoning), integer division.
static func zone_stops(index: int, n: int, top: int) -> Array[int]:
	var out: Array[int] = [0]
	var lo: int = 1 + index * top / n
	var hi: int = (index + 1) * top / n
	for f: int in range(lo, hi + 1):
		out.append(f)
	return out
