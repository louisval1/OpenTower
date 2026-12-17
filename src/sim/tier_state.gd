class_name TierState
extends RefCounted
## Prestige progress: current tier, consecutive qualifying quarters and the check history.

var current: int = 1
var hold_count: int = 0
## One dictionary per tier check: {quarter, target_tier, size, content, wait, mix, qualifies, hold_count, build_met, awarded}.
var history: Array[Dictionary] = []
## Quarter index at which each tier above I was awarded (tier -> quarter).
var awarded_quarter: Dictionary = {}
