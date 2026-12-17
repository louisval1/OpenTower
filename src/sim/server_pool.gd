class_name ServerPool
extends RefCounted
## A server with N slots (stairs, snack bar seats). A reservation books one slot for a time
## interval; because trips are laid out analytically in advance, bookings are intervals (a booking
## far in the future must not block someone arriving now). Ties go to the lowest slot.

var _busy: Array[Array] = []  ## per slot: Vector2(start, end) sorted by start, never overlapping


func _init(capacity: int) -> void:
	for i: int in range(capacity):
		var intervals: Array[Vector2] = []
		_busy.append(intervals)


func capacity() -> int:
	return _busy.size()


## Earliest time >= `now` at which `slot` is free for `hold` minutes.
func start_in_slot(slot: int, now: float, hold: float) -> float:
	var s: float = now
	for iv: Vector2 in _busy[slot]:
		if iv.y <= s:
			continue
		if iv.x >= s + hold:
			break
		s = iv.y
	return s


## Slot that can start a `hold`-minute booking first when arriving at `now` (lowest index on ties).
func best_slot(now: float, hold: float) -> int:
	var best: int = 0
	var best_start: float = start_in_slot(0, now, hold)
	for i: int in range(1, _busy.size()):
		var s: float = start_in_slot(i, now, hold)
		if s < best_start:
			best = i
			best_start = s
	return best


## Minutes someone arriving at `now` would wait for a `hold`-minute booking. Does not reserve.
func peek_wait(now: float, hold: float) -> float:
	return start_in_slot(best_slot(now, hold), now, hold) - now


## Books the best slot from arrival `now` for `hold` minutes; returns the wait.
func reserve(now: float, hold: float) -> float:
	return reserve_slot(best_slot(now, hold), now, hold)


## Books a specific slot; returns the wait.
func reserve_slot(slot: int, now: float, hold: float) -> float:
	var start: float = start_in_slot(slot, now, hold)
	var list: Array[Vector2] = _busy[slot]
	var at: int = list.size()
	for i: int in range(list.size()):
		if list[i].x > start:
			at = i
			break
	list.insert(at, Vector2(start, start + hold))
	return start - now


## Forgets bookings that ended before `time` (call with the current sim minute).
func prune(time: float) -> void:
	for slot: int in range(_busy.size()):
		var list: Array[Vector2] = _busy[slot]
		while not list.is_empty() and list[0].y <= time:
			list.remove_at(0)


## Save data (JSON safe): per slot, a list of [start, end] bookings.
func to_dict() -> Dictionary:
	var slots: Array = []
	for list: Array[Vector2] in _busy:
		var rows: Array = []
		for iv: Vector2 in list:
			rows.append([iv.x, iv.y])
		slots.append(rows)
	return {"slots": slots}


## Replaces the bookings (slot count included). False and unchanged when malformed.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.has_arr(d, "slots"):
		return false
	var busy: Array[Array] = []
	for slot: Variant in d["slots"]:
		if not (slot is Array):
			return false
		var list: Array[Vector2] = []
		for iv: Variant in slot:
			if not StateIO.num_row(iv, 2):
				return false
			list.append(Vector2(float(iv[0]), float(iv[1])))
		busy.append(list)
	_busy = busy
	return true
