class_name LiftQueue
extends RefCounted
## FIFO of people waiting at one (floor, direction) hall button. A person who leaves early is
## tombstoned and skipped when the head advances; the logical size ignores tombstones.

class Entry extends RefCounted:
	var uid: int = 0
	var dest: int = 0
	var join_step: int = 0
	var removed: bool = false

var _items: Array[Entry] = []
var _head: int = 0
var _count: int = 0
var _index: Dictionary = {}  ## uid -> Entry


## Appends a person at the tail.
func push(uid: int, dest: int, join_step: int) -> void:
	var e := Entry.new()
	e.uid = uid
	e.dest = dest
	e.join_step = join_step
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
