class_name CrowdMap
extends RefCounted
## Count of walking people per (floor, bucket of crowd_bucket_cells cells). Updated only on
## leg start and leg end events, never per frame.

var _bucket_cells: int
var _counts: Dictionary = {}  ## Vector2i(floor, bucket) -> int


func _init(bucket_cells: int) -> void:
	_bucket_cells = maxi(bucket_cells, 1)


func bucket_of(x: float) -> int:
	return floori(x / float(_bucket_cells))


## Someone starts walking at (floor, x). Returns the count in that bucket including them.
func enter(floor_index: int, x: float) -> int:
	var key := Vector2i(floor_index, bucket_of(x))
	var n: int = int(_counts.get(key, 0)) + 1
	_counts[key] = n
	return n


## Someone stops walking in the bucket of (floor, x). Returns the remaining count.
func leave(floor_index: int, x: float) -> int:
	var key := Vector2i(floor_index, bucket_of(x))
	var n: int = maxi(int(_counts.get(key, 0)) - 1, 0)
	if n == 0:
		_counts.erase(key)
	else:
		_counts[key] = n
	return n


func count_at(floor_index: int, x: float) -> int:
	return int(_counts.get(Vector2i(floor_index, bucket_of(x)), 0))


## Total walkers on all floors.
func total() -> int:
	var n: int = 0
	for key: Vector2i in _counts:
		n += int(_counts[key])
	return n


## Save data (JSON safe): buckets sorted as [floor, bucket, count].
func to_dict() -> Dictionary:
	var keys: Array = _counts.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	var rows: Array = []
	for k: Vector2i in keys:
		rows.append([k.x, k.y, int(_counts[k])])
	return {"bucket_cells": _bucket_cells, "counts": rows}


## Replaces the counts. False and unchanged when malformed or the bucket size differs.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, ["bucket_cells"]) or not StateIO.has_arr(d, "counts") \
			or int(d["bucket_cells"]) != _bucket_cells:
		return false
	var counts: Dictionary = {}
	for row: Variant in d["counts"]:
		if not StateIO.num_row(row, 3) or int(row[2]) <= 0:
			return false
		counts[Vector2i(int(row[0]), int(row[1]))] = int(row[2])
	_counts = counts
	return true
