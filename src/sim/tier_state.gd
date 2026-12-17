class_name TierState
extends RefCounted
## Prestige progress: current tier, consecutive qualifying quarters and the check history.

var current: int = 1
var hold_count: int = 0
## One dictionary per tier check: {quarter, target_tier, size, content, wait, mix, qualifies, hold_count, build_met, awarded}.
var history: Array[Dictionary] = []
## Quarter index at which each tier above I was awarded (tier -> quarter).
var awarded_quarter: Dictionary = {}
## Consecutive quarters with Size and Content at the Landmark gates (spec m7 FL1); counts from tier IV on.
var landmark_count: int = 0
## Latches true once the Landmark is achieved and is never cleared.
var landmark_achieved: bool = false
## Quarter in which the Landmark was achieved, -1 before.
var landmark_quarter: int = -1
## True from the achieving check until the ceremony plays at the next 06:00.
var landmark_ceremony_pending: bool = false


const _NUM_KEYS: Array[String] = ["size", "content", "wait", "mix"]
const _INT_KEYS: Array[String] = ["quarter", "target_tier", "hold_count"]
const _BOOL_KEYS: Array[String] = ["qualifies", "build_met", "awarded"]


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


## Save state as JSON-safe data. `awarded_quarter` is a sorted array of [tier, quarter] pairs
## (JSON object keys must be strings).
func to_dict() -> Dictionary:
	var hist: Array = []
	for h: Dictionary in history:
		var row: Dictionary = {}
		for k: String in _INT_KEYS:
			row[k] = int(h.get(k, 0))
		for k: String in _NUM_KEYS:
			row[k] = float(h.get(k, 0.0))
		for k: String in _BOOL_KEYS:
			row[k] = bool(h.get(k, false))
		hist.append(row)
	var tiers: Array = awarded_quarter.keys()
	tiers.sort()
	var awarded: Array = []
	for t: int in tiers:
		awarded.append([t, int(awarded_quarter[t])])
	return {"current": current, "hold_count": hold_count, "history": hist, "awarded_quarter": awarded,
			"landmark_count": landmark_count, "landmark_achieved": landmark_achieved,
			"landmark_quarter": landmark_quarter, "landmark_ceremony_pending": landmark_ceremony_pending}


## Restores `to_dict()` data. Returns false and changes nothing on malformed data.
func load_dict(d: Dictionary) -> bool:
	if not _is_num(d.get("current")) or not _is_num(d.get("hold_count")):
		return false
	if not (d.get("history") is Array) or not (d.get("awarded_quarter") is Array):
		return false
	var new_hist: Array[Dictionary] = []
	for row: Variant in d["history"]:
		if not (row is Dictionary):
			return false
		var r: Dictionary = row
		var h: Dictionary = {}
		for k: String in _INT_KEYS:
			if not _is_num(r.get(k)):
				return false
			h[k] = int(r[k])
		for k: String in _NUM_KEYS:
			if not _is_num(r.get(k)):
				return false
			h[k] = float(r[k])
		for k: String in _BOOL_KEYS:
			if typeof(r.get(k)) != TYPE_BOOL:
				return false
			h[k] = bool(r[k])
		new_hist.append(h)
	var new_awarded: Dictionary = {}
	for pair: Variant in d["awarded_quarter"]:
		if not (pair is Array) or (pair as Array).size() != 2 or not _is_num(pair[0]) or not _is_num(pair[1]):
			return false
		new_awarded[int(pair[0])] = int(pair[1])
	current = int(d["current"])
	hold_count = int(d["hold_count"])
	history = new_hist
	awarded_quarter = new_awarded
	# Saves from before M7 have no Landmark fields: defaults apply.
	landmark_count = int(d.get("landmark_count", 0)) if _is_num(d.get("landmark_count")) else 0
	landmark_achieved = bool(d.get("landmark_achieved", false)) if typeof(d.get("landmark_achieved")) == TYPE_BOOL else false
	landmark_quarter = int(d.get("landmark_quarter", -1)) if _is_num(d.get("landmark_quarter")) else -1
	landmark_ceremony_pending = bool(d.get("landmark_ceremony_pending", false)) \
			if typeof(d.get("landmark_ceremony_pending")) == TYPE_BOOL else false
	return true
