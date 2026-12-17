class_name LiftQueue
extends RefCounted
## FIFO of people waiting at one (floor, direction) hall button. A person who leaves early is
## tombstoned and skipped when the head advances; the logical size ignores tombstones.

class Entry extends RefCounted:
	var uid: int = 0
	var dest: int = 0
	var join_step: int = 0
	var removed: bool = false
	var expire_step: int = -1  ## Last step the person waits; they give up after it. -1 = not worked out yet.

var _items: Array[Entry] = []
var _head: int = 0
var _count: int = 0
var _index: Dictionary = {}  ## uid -> Entry
var min_expire: int = -1  ## No live entry gives up at or before this step. -1 = unknown (scan to find out).


## Appends a person at the tail.
func push(uid: int, dest: int, join_step: int, limit_steps: int = -1) -> void:
	var e := Entry.new()
	e.uid = uid
	e.dest = dest
	e.join_step = join_step
	if limit_steps >= 0:
		e.expire_step = join_step + limit_steps
		if _count == 0:
			min_expire = e.expire_step
		elif min_expire >= 0:
			min_expire = mini(min_expire, e.expire_step)
	_items.append(e)
	_index[uid] = e
	_count += 1


## Number of live (non-tombstoned) entries.
func size() -> int:
	return _count


func is_empty() -> bool:
	return _count == 0


## Head entry or null.
func front() -> Entry:
	while _head < _items.size() and _items[_head].removed:
		_head += 1
	return _items[_head] if _head < _items.size() else null


## Removes and returns the head entry, or null.
func pop() -> Entry:
	var e: Entry = front()
	if e == null:
		return null
	_head += 1
	_count -= 1
	_index.erase(e.uid)
	if _head > 32 and _head * 2 > _items.size():
		_items = _items.slice(_head)
		_head = 0
	return e


## Tombstones a person; false when not queued here.
func remove(uid: int) -> bool:
	var e: Entry = _index.get(uid, null) as Entry
	if e == null:
		return false
	e.removed = true
	_index.erase(uid)
	_count -= 1
	return true


## True when the person is queued here.
func has(uid: int) -> bool:
	return _index.has(uid)


## Live entries in FIFO order.
func live_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for i: int in range(_head, _items.size()):
		if not _items[i].removed:
			out.append(_items[i])
	return out


## Save data (JSON safe): live entries in FIFO order as [uid, dest, join_step] (tombstones are dropped).
func to_dict() -> Dictionary:
	var rows: Array = []
	for e: Entry in live_entries():
		rows.append([e.uid, e.dest, e.join_step])
	return {"entries": rows}


## Replaces the queue from `to_dict()` data and rebuilds the uid index. False and unchanged when malformed.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.has_arr(d, "entries"):
		return false
	var items: Array[Entry] = []
	var index: Dictionary = {}
	for row: Variant in d["entries"]:
		if not StateIO.num_row(row, 3) or index.has(int(row[0])):
			return false
		var e := Entry.new()
		e.uid = int(row[0])
		e.dest = int(row[1])
		e.join_step = int(row[2])
		items.append(e)
		index[e.uid] = e
	_items = items
	_index = index
	min_expire = -1
	_head = 0
	_count = items.size()
	return true
