class_name AudioDucker
extends RefCounted
## Ducking envelopes (audio-direction 2.2). Each named rule ramps 0..1 with its attack while
## triggered and back with its release; offset_db(target) sums rule amount * target dB.
## Pure and time-injected: call update(delta) each frame while is_idle() is false.

var _rules: Dictionary = {}  ## name -> AudioEventTable.DuckRule
var _amount: Dictionary = {}  ## name -> float 0..1
var _hold: Dictionary = {}  ## name -> seconds left (< 0 means until release())


func _init(rules: Dictionary = {}) -> void:
	_rules = rules
	for n: Variant in _rules:
		_amount[n] = 0.0


## Starts (or extends) a rule. `hold_s` < 0 holds until release(); otherwise it auto-releases after hold_s.
func trigger(rule: String, hold_s: float = -1.0) -> void:
	if not _rules.has(rule):
		return
	if hold_s < 0.0 or not _hold.has(rule):
		_hold[rule] = hold_s
	elif float(_hold[rule]) >= 0.0:
		_hold[rule] = maxf(float(_hold[rule]), hold_s)


## Lets a rule release (ramps down with its release time).
func release(rule: String) -> void:
	_hold.erase(rule)


## Releases every rule; with `instant` the envelopes drop to zero immediately.
func release_all(instant: bool = false) -> void:
	_hold.clear()
	if instant:
		for n: Variant in _amount:
			_amount[n] = 0.0


## Advances envelopes by `delta` seconds.
func update(delta: float) -> void:
	for n: Variant in _rules:
		var rule: AudioEventTable.DuckRule = _rules[n]
		var a: float = float(_amount[n])
		if _hold.has(n):
			var h: float = float(_hold[n])
			if h >= 0.0:
				h -= delta
				if h <= 0.0:
					_hold.erase(n)
				else:
					_hold[n] = h
		if _hold.has(n):
			a = 1.0 if rule.attack_s <= 0.0 else minf(1.0, a + delta / rule.attack_s)
		else:
			a = 0.0 if rule.release_s <= 0.0 else maxf(0.0, a - delta / rule.release_s)
		_amount[n] = a


## Current dB offset for a target key ("ambience", "sfx", "music_bed", ...).
func offset_db(target: String) -> float:
	var total: float = 0.0
	for n: Variant in _rules:
		var rule: AudioEventTable.DuckRule = _rules[n]
		if rule.targets.has(target):
			total += float(rule.targets[target]) * float(_amount[n])
	return total


## True when a rule is currently triggered (not merely releasing).
func is_active(rule: String) -> bool:
	return _hold.has(rule)


## True when nothing is triggered and every envelope is back at zero.
func is_idle() -> bool:
	if not _hold.is_empty():
		return false
	for n: Variant in _amount:
		if float(_amount[n]) > 0.0:
			return false
	return true
