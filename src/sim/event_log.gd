class_name EventLog
extends RefCounted
## Append-only record of events (spec m6 3.8). Rows: {event_uid, type, started_min, ended_min, floor,
## outcome ("handled", "lost", "found", "pending"), cost_full, cost_charged, loss, destroyed, note_key}.

signal changed

const PENDING: String = "pending"

var capacity: int = 200
var _rows: Array[Dictionary] = []


## Opens a row with outcome "pending".
func start(event_uid: int, type: String, started_min: int, floor_index: int, note_key: String = "") -> void:
	_rows.append({"event_uid": event_uid, "type": type, "started_min": started_min, "ended_min": -1,
			"floor": floor_index, "outcome": PENDING, "cost_full": 0, "cost_charged": 0, "loss": 0,
			"destroyed": 0, "note_key": note_key})
	while _rows.size() > capacity:
		_rows.pop_front()
	changed.emit()


## Adds to the cost of an open row (full amount asked and amount actually charged).
func add_cost(event_uid: int, full: int, charged: int, loss: bool = false) -> void:
	var i: int = _index(event_uid)
	if i < 0:
		return
	_rows[i]["cost_full"] = int(_rows[i]["cost_full"]) + full
	_rows[i]["cost_charged"] = int(_rows[i]["cost_charged"]) + charged
	if loss:
		_rows[i]["loss"] = int(_rows[i]["loss"]) + charged
	changed.emit()


## Closes a row. Returns false when the row was already dropped.
func finish(event_uid: int, ended_min: int, outcome: String, destroyed: int = 0, note_key: String = "") -> bool:
	var i: int = _index(event_uid)
	if i < 0:
		return false
	_rows[i]["ended_min"] = ended_min
	_rows[i]["outcome"] = outcome
	_rows[i]["destroyed"] = destroyed
	if note_key != "":
		_rows[i]["note_key"] = note_key
	changed.emit()
	return true


func size() -> int:
	return _rows.size()


## Rows oldest first, optionally only one type.
func rows(type_filter: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in _rows:
		if type_filter == "" or r["type"] == type_filter:
			out.append(r.duplicate())
	return out


## One row by event uid (empty when absent).
func row(event_uid: int) -> Dictionary:
	var i: int = _index(event_uid)
	return _rows[i].duplicate() if i >= 0 else {}


func _index(event_uid: int) -> int:
	for i: int in range(_rows.size() - 1, -1, -1):
		if int(_rows[i]["event_uid"]) == event_uid:
			return i
	return -1


const _INTS: Array[String] = ["event_uid", "started_min", "ended_min", "floor", "cost_full", "cost_charged", "loss", "destroyed"]


func to_dict() -> Dictionary:
	var out: Array = []
	for r: Dictionary in _rows:
		out.append(r.duplicate())
	return {"rows": out}


## Restores `to_dict()` data. Returns false and changes nothing on malformed data.
func load_dict(d: Dictionary) -> bool:
	if not (d.get("rows") is Array):
		return false
	var fresh: Array[Dictionary] = []
	for item: Variant in d["rows"]:
		if not (item is Dictionary):
			return false
		var r: Dictionary = item
		if not StateIO.nums(r, _INTS) or not (r.get("type") is String) or not (r.get("outcome") is String) \
				or not (r.get("note_key") is String):
			return false
		var o: Dictionary = {}
		for k: String in _INTS:
			o[k] = int(r[k])
		o["type"] = r["type"]
		o["outcome"] = r["outcome"]
		o["note_key"] = r["note_key"]
		fresh.append(o)
	while fresh.size() > capacity:
		fresh.pop_front()
	_rows = fresh
	changed.emit()
	return true
