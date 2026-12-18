class_name LineNetwork
extends RefCounted
## Utility line geometry (ADR-0001): per utility two sparse cell sets keyed Vector2i(x, floor), `branch` (floor
## cells) and `riser` (utility shaft channel cells). Pure data: validity against the tower is TowerModel's job
## (it knows slabs, rooms and shafts). `lines_version` bumps on every change; TowerModel.version does not.

const BRANCH: String = "branch"
const RISER: String = "riser"

var config: UtilityConfig
var lines_version: int = 0
var _sets: Dictionary = {}  ## "power|branch" -> {Vector2i: true}


func _init(p_config: UtilityConfig = null) -> void:
	config = p_config if p_config != null else UtilityConfig.load_default()


func is_utility(utility: String) -> bool:
	return config.utilities.has(utility)


static func is_layer(layer: String) -> bool:
	return layer == BRANCH or layer == RISER


func has_cell(utility: String, layer: String, cell: Vector2i) -> bool:
	return _cell_set(utility, layer).has(cell)


## Cells of one layer, sorted by floor then x.
func cells(utility: String, layer: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in _cell_set(utility, layer):
		out.append(c)
	out.sort_custom(_before)
	return out


func cell_count(utility: String, layer: String) -> int:
	return _cell_set(utility, layer).size()


## Stable tie-break id: (floor + 1024) << 16 | (x + 32768).
static func cell_id(cell: Vector2i) -> int:
	return ((cell.y + 1024) << 16) | (cell.x + 32768)


func cost_of(utility: String, layer: String) -> int:
	return config.cell_cost(utility, layer)


## Adds a cell; false when already present or unknown utility/layer. Geometry validity is checked by the caller.
func add_cell(utility: String, layer: String, cell: Vector2i) -> bool:
	if not is_utility(utility) or not is_layer(layer) or has_cell(utility, layer, cell):
		return false
	_cell_set(utility, layer)[cell] = true
	lines_version += 1
	return true


func remove_cell(utility: String, layer: String, cell: Vector2i) -> bool:
	if not has_cell(utility, layer, cell):
		return false
	_cell_set(utility, layer).erase(cell)
	lines_version += 1
	return true


func clear() -> void:
	_sets.clear()
	lines_version += 1


## {utility: {"branch": [[x, y]...], "riser": [[x, y]...]}}, sorted so equal states give equal output.
func to_dict() -> Dictionary:
	var out: Dictionary = {}
	for u: String in config.utilities:
		var per: Dictionary = {}
		for layer: String in [BRANCH, RISER]:
			var rows: Array = []
			for c: Vector2i in cells(u, layer):
				rows.append([c.x, c.y])
			per[layer] = rows
		out[u] = per
	return out


## Replaces the state from `to_dict()` data. False (state untouched) when malformed or an unknown utility.
func from_dict(d: Dictionary) -> bool:
	var fresh: Dictionary = {}
	for u: Variant in d:
		if not is_utility(String(u)) or not (d[u] is Dictionary):
			return false
		for layer: Variant in d[u]:
			if not is_layer(String(layer)) or not (d[u][layer] is Array):
				return false
			var set: Dictionary = {}
			for row: Variant in d[u][layer]:
				if not (row is Array) or (row as Array).size() != 2:
					return false
				set[Vector2i(int(row[0]), int(row[1]))] = true
			fresh["%s|%s" % [u, layer]] = set
	_sets = fresh
	lines_version += 1
	return true


func _cell_set(utility: String, layer: String) -> Dictionary:
	var key: String = "%s|%s" % [utility, layer]
	if not _sets.has(key):
		_sets[key] = {}
	return _sets[key]


static func _before(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)
