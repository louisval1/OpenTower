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


## Zone stops of shaft `index` of `n` in a stack that starts at sky floor `base` and reaches `top`: the base
## itself plus floors [base + 1 + i*h/n .. base + (i+1)*h/n] with h = top - base.
static func stack_stops(index: int, n: int, base: int, top: int) -> Array[int]:
	var out: Array[int] = [base]
	var h: int = top - base
	for f: int in range(base + 1 + index * h / n, base + (index + 1) * h / n + 1):
		out.append(f)
	return out


## True for the sky-lobby floors `first`, `first` + every, ... when sky building is on (`first` <= 0: `every`).
static func is_concourse(f: int, every: int, sky_on: bool, first: int = -1) -> bool:
	var f0: int = first if first > 0 else every
	return sky_on and f >= f0 and (f - f0) % every == 0


## Condo rule of S2: another condo keeps the resident share of (residents + workers) at or under `max_share`.
static func condo_fits(residents: int, workers: int, condo_occupants: int, max_share: float) -> bool:
	var total: int = residents + workers + condo_occupants
	return float(residents + condo_occupants) <= max_share * float(total)


## Mixed bot (S4): true when another resident room is wanted, i.e. residents are under `target` of
## (residents + workers). With nobody yet it wants a resident only if target > 0.
static func want_resident(residents: int, workers: int, target: float) -> bool:
	return float(residents) < target * float(residents + workers)


## Cleaning crews a tower needs: none without a critic suite, else one plus one more per `per_crew` critic/hotel rooms.
## A critic visit needs its suite clean and vacant, which no crew means never happens (run-007).
static func crews_wanted(critic_rooms: int, hotel_rooms: int, per_crew: int) -> int:
	if critic_rooms <= 0:
		return 0
	return 1 + (critic_rooms + hotel_rooms) / maxi(per_crew, 1)


## Mixed bot at tier IV and up (tier V mix gate: no role above 0.50 of the census): which room to add next from the
## people already housed. "hotel" while guests are under `guest_target` of the total (and under `hotel_max` rooms),
## else "condo" while residents are under `res_max`, else "office" only while workers are under `office_max`, else
## "hotel". The shares are of (workers + residents + guests), at least 1.
static func tier_v_pick(workers: int, residents: int, guests: int, hotel_rooms: int, v: Dictionary) -> String:
	var total: float = maxf(float(workers + residents + guests), 1.0)
	if float(guests) < float(v["guest_share_target"]) * total and hotel_rooms < int(v["hotel_max_rooms"]):
		return "hotel"
	if float(residents) < float(v["resident_share_max"]) * total:
		return "condo"
	if float(workers) < float(v["office_share_max"]) * total:
		return "office"
	return "hotel"


## True when workers hold more than `trigger` of (workers + residents + guests): the tier V mix gate is at risk.
static func office_over(workers: int, residents: int, guests: int, trigger: float) -> bool:
	var total: int = workers + residents + guests
	return total > 0 and float(workers) > trigger * float(total)
