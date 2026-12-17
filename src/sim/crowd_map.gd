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
