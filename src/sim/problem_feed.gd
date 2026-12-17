class_name ProblemFeed
extends RefCounted
## Ranked list of things that need attention (spec m6 3.8, formula FP2). Pure model, no nodes.
## Any system pushes with `push()` and clears with `resolve()`. Entries are dictionaries:
## {key, kind, severity (3 urgent, 2 warning, 1 info), source {floor, x, uid}, text_key, params,
## created_min, deadline_min (-1 none), merge_key, pinned, snoozed_until}.

signal changed  ## Any entry was added, replaced, removed or snoozed.

const URGENT: int = 3
const WARNING: int = 2
const INFO: int = 1

var capacity: int = 50
var snooze_minutes: int = 1440
var _entries: Dictionary = {}  ## key -> entry


## Adds an entry, or replaces the one with the same key (created_min and snooze are kept).
func push(key: String, kind: String, severity: int, text_key: String, created_min: int,
		source: Dictionary = {}, params: Dictionary = {}, deadline_min: int = -1,
		merge_key: String = "", pinned: bool = false) -> void:
	var entry: Dictionary = {"key": key, "kind": kind, "severity": clampi(severity, INFO, URGENT),
			"source": {"floor": int(source.get("floor", 0)), "x": float(source.get("x", 0.0)), "uid": int(source.get("uid", -1))},
			"text_key": text_key, "params": params.duplicate(), "created_min": created_min,
			"deadline_min": deadline_min, "merge_key": merge_key, "pinned": pinned, "snoozed_until": -1}
	if _entries.has(key):
		var old: Dictionary = _entries[key]
		entry["created_min"] = old["created_min"]
		if entry["severity"] < URGENT:
			entry["snoozed_until"] = old["snoozed_until"]
	_entries[key] = entry
	_trim()
	changed.emit()


## Removes the entry. Returns false when there was none.
func resolve(key: String) -> bool:
	if not _entries.erase(key):
		return false
	changed.emit()
	return true


func has_key(key: String) -> bool:
	return _entries.has(key)


## Keys of the entries whose key starts with `prefix` (for clearing a family of entries).
func keys_with_prefix(prefix: String) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in _entries.keys():
		if str(k).begins_with(prefix):
			out.append(str(k))
	return out


func entry(key: String) -> Dictionary:
	return (_entries[key] as Dictionary).duplicate(true) if _entries.has(key) else {}


func size() -> int:
	return _entries.size()


## Hides a non-urgent entry for `snooze_minutes`. Urgent entries cannot be snoozed (returns false).
func snooze(key: String, now_min: int) -> bool:
	if not _entries.has(key):
		return false
	var e: Dictionary = _entries[key]
	if int(e["severity"]) >= URGENT:
		return false
	e["snoozed_until"] = now_min + snooze_minutes
	changed.emit()
	return true


## Source {floor, x, uid} of an entry for the camera, or an empty dictionary.
func jump(key: String) -> Dictionary:
	if not _entries.has(key):
		return {}
	return ((_entries[key] as Dictionary)["source"] as Dictionary).duplicate()


## FP2: rank = (-pinned, -severity, deadline_or_inf, created_min, key) ascending.
static func rank_less(a: Dictionary, b: Dictionary) -> bool:
	var pa: int = 1 if bool(a["pinned"]) else 0
	var pb: int = 1 if bool(b["pinned"]) else 0
	if pa != pb:
		return pa > pb
	if int(a["severity"]) != int(b["severity"]):
		return int(a["severity"]) > int(b["severity"])
	var da: int = int(a["deadline_min"]) if int(a["deadline_min"]) >= 0 else 1 << 60
	var db: int = int(b["deadline_min"]) if int(b["deadline_min"]) >= 0 else 1 << 60
	if da != db:
		return da < db
	if int(a["created_min"]) != int(b["created_min"]):
		return int(a["created_min"]) < int(b["created_min"])
	return str(a["key"]) < str(b["key"])


## Visible entries in rank order, snoozed non-urgent ones hidden, identical merge keys collapsed into the
## best-ranked member with `count` (and `keys`). Every row also carries `count` (1 when not merged).
func ranked(now_min: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = _sorted()
	var out: Array[Dictionary] = []
	var merged: Dictionary = {}  ## merge_key -> row in out
	for e: Dictionary in all:
		if int(e["severity"]) < URGENT and int(e["snoozed_until"]) > now_min:
			continue
		var mk: String = str(e["merge_key"])
		if mk != "" and merged.has(mk):
			var row: Dictionary = merged[mk]
			row["count"] = int(row["count"]) + 1
			(row["keys"] as Array).append(e["key"])
			continue
		var r: Dictionary = e.duplicate(true)
		r["count"] = 1
		r["keys"] = [e["key"]]
		out.append(r)
		if mk != "":
			merged[mk] = r
	return out


## Number of visible urgent entries (badge).
func urgent_count(now_min: int) -> int:
	var n: int = 0
	for e: Dictionary in ranked(now_min):
		if int(e["severity"]) >= URGENT:
			n += 1
	return n


func _sorted() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for k: Variant in _entries:
		all.append(_entries[k] as Dictionary)
	all.sort_custom(ProblemFeed.rank_less)
	return all


## Drops the lowest-ranked non-urgent entries above capacity; urgent entries are never dropped.
func _trim() -> void:
	if _entries.size() <= capacity:
		return
	var all: Array[Dictionary] = _sorted()
	var i: int = all.size() - 1
	while _entries.size() > capacity and i >= 0:
		if int(all[i]["severity"]) < URGENT:
			_entries.erase(all[i]["key"])
		i -= 1


func to_dict() -> Dictionary:
	var rows: Array = []
	for e: Dictionary in _sorted():
		rows.append(e.duplicate(true))
	return {"entries": rows}


## Restores `to_dict()` data. Returns false and changes nothing on malformed data.
func load_dict(d: Dictionary) -> bool:
	if not (d.get("entries") is Array):
		return false
	var fresh: Dictionary = {}
	for row: Variant in d["entries"]:
		if not (row is Dictionary):
			return false
		var r: Dictionary = row
		if not (r.get("key") is String) or not (r.get("kind") is String) or not (r.get("text_key") is String) \
				or not (r.get("merge_key") is String) or not (r.get("source") is Dictionary) \
				or not (r.get("params") is Dictionary) or not (r.get("pinned") is bool) \
				or not StateIO.nums(r, ["severity", "created_min", "deadline_min", "snoozed_until"]):
			return false
		var s: Dictionary = r["source"]
		if not StateIO.nums(s, ["floor", "x", "uid"]):
			return false
		fresh[r["key"]] = {"key": r["key"], "kind": r["kind"], "severity": int(r["severity"]),
				"source": {"floor": int(s["floor"]), "x": float(s["x"]), "uid": int(s["uid"])},
				"text_key": r["text_key"], "params": (r["params"] as Dictionary).duplicate(),
				"created_min": int(r["created_min"]), "deadline_min": int(r["deadline_min"]),
				"merge_key": r["merge_key"], "pinned": r["pinned"], "snoozed_until": int(r["snoozed_until"])}
	_entries = fresh
	changed.emit()
	return true
