class_name BalanceBands
extends RefCounted
## Pacing bands and verdict rules (design/quick-specs/balance-simulator.md section 4).
## Quarter convention: every quarter number here is the value of `Simulation.quarter_settled(quarter, ...)`
## and of `tier_state.awarded_quarter[tier]` (0-indexed in code, as in tests/integration/sim/tier3_session_test.gd,
## which compares `awarded_quarter` directly with the 4.4 bands). No +1 is applied anywhere.

const NOT_AWARDED: int = -1

var _bands: Dictionary = {}  ## tier (int) -> {lo, hi, slow_limit, stuck_q}


## Builds from the "bands" dictionary of balance_config.json (string tier keys).
static func from_config(bands_cfg: Dictionary) -> BalanceBands:
	var b := BalanceBands.new()
	for k: Variant in bands_cfg:
		var row: Dictionary = bands_cfg[k] as Dictionary
		b._bands[int(str(k))] = {"lo": int(row["lo"]), "hi": int(row["hi"]),
				"slow_limit": int(row["slow_limit"]), "stuck_q": int(row["stuck_q"])}
	return b


## True when a band exists for the tier.
func has_tier(tier: int) -> bool:
	return _bands.has(tier)


## Band row {lo, hi, slow_limit, stuck_q} for a tier, empty when unknown.
func band(tier: int) -> Dictionary:
	return (_bands[tier] as Dictionary).duplicate() if _bands.has(tier) else {}


## Verdict for one tier: too_fast, on_target, too_slow, stuck, incomplete or not_implemented.
## `award_q` is NOT_AWARDED when the tier was never awarded; `last_q` is the last quarter the run
## played; `implemented` is false when the tier needs data that does not exist yet.
## An award after `slow_limit` but before `stuck_q` is still too_slow (only the stuck quarter is a fail).
func verdict(tier: int, award_q: int, last_q: int, implemented: bool = true) -> String:
	if not implemented or not _bands.has(tier):
		return "not_implemented"
	var b: Dictionary = _bands[tier]
	if award_q != NOT_AWARDED:
		if award_q < int(b["lo"]):
			return "too_fast"
		if award_q <= int(b["hi"]):
			return "on_target"
		return "too_slow"
	return "stuck" if last_q >= int(b["stuck_q"]) else "incomplete"
