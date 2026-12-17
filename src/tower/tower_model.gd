class_name TowerModel
extends RefCounted
## Authoritative tower state: structure cells, placed facilities, funds and undo.
## Presentation never mutates state directly; it calls place/bulldoze/undo.

signal changed
signal funds_changed(funds: int)

enum Result {
	OK, UNKNOWN_ITEM, LOCKED, NO_FUNDS, OUT_OF_LOT, WRONG_FLOOR, NO_SUPPORT,
	NO_FLOOR, OCCUPIED, ALREADY_BUILT, NOTHING_THERE, SUPPORTS_BUILDING,
}

## One placed facility. `cell` is the left cell on the bottom floor.
class Placement extends RefCounted:
	var uid: int = 0
	var def_id: String = ""
	var cell: Vector2i = Vector2i.ZERO
	var width: int = 1
	var floors_tall: int = 1

	## True when the footprint covers the given cell.
	func covers(c: Vector2i) -> bool:
		return c.x >= cell.x and c.x < cell.x + width \
				and c.y >= cell.y and c.y < cell.y + floors_tall

var catalog: FacilityCatalog
## Incremented every time `changed` is emitted; caches (RoutePlanner) key on it.
var version: int = 0
var funds: int = 0
var tier: int = 1
var min_build_floor: int = 0  ## underground unlocks in M7

var _structures: Dictionary = {}  ## Vector2i -> String (def id)
var _placements: Dictionary = {}  ## uid -> Placement
var _owner: Dictionary = {}  ## Vector2i -> uid (facility footprint cells)
var _next_uid: int = 1
var _population: int = 0
var _undo_stack: Array[Dictionary] = []  ## {structs: Array[Vector2i], uids: Array[int], spent: int}


func _init(p_catalog: FacilityCatalog) -> void:
	catalog = p_catalog
	funds = catalog.start_funds
	for x: int in range(catalog.start_lobby_x, catalog.start_lobby_x + catalog.start_lobby_width):
		_structures[Vector2i(x, 0)] = "lobby"


## Short player-facing sentence for a Result.
static func result_text(r: Result) -> String:
	match r:
		Result.OK: return "OK."
		Result.UNKNOWN_ITEM: return "Unknown item."
		Result.LOCKED: return "Not unlocked yet."
		Result.NO_FUNDS: return "Not enough money."
		Result.OUT_OF_LOT: return "Outside the lot."
		Result.WRONG_FLOOR: return "Can't build on this floor."
		Result.NO_SUPPORT: return "Needs a floor below."
		Result.NO_FLOOR: return "Needs floor under the whole footprint."
		Result.OCCUPIED: return "Something is already here."
		Result.ALREADY_BUILT: return "Already built."
		Result.NOTHING_THERE: return "Nothing to remove here."
		Result.SUPPORTS_BUILDING: return "Remove what it supports first."
	return ""


## Checks whether `def_id` can be placed at `cell` without changing anything.
func check_place(def_id: String, cell: Vector2i) -> Result:
	var def: FacilityDef = catalog.get_def(def_id)
	if def == null:
		return Result.UNKNOWN_ITEM
	if def.tier > tier:
		return Result.LOCKED
	var w: int = 1 if def.is_structure() else def.width
	var h: int = 1 if def.is_structure() else def.floors_tall
	if cell.x < 0 or cell.x + w > TowerGrid.LOT_CELLS or cell.y < min_build_floor \
			or cell.y + h - 1 > TowerGrid.MAX_FLOOR:
		return Result.OUT_OF_LOT
	match def.floors:
		"ground":
			if cell.y != 0:
				return Result.WRONG_FLOOR
		"above":
			if cell.y < 1:
				return Result.WRONG_FLOOR
		_:
			if cell.y < 0:
				return Result.WRONG_FLOOR
	if def.is_structure():
		if _structures.has(cell):
			return Result.ALREADY_BUILT
		if cell.y > 0 and not _structures.has(Vector2i(cell.x, cell.y - 1)):
			return Result.NO_SUPPORT
		if cell.y < 0 and not _structures.has(Vector2i(cell.x, cell.y + 1)):
			return Result.NO_SUPPORT
	else:
		for x: int in range(cell.x, cell.x + w):
			for f: int in range(cell.y, cell.y + h):
				if not _structures.has(Vector2i(x, f)):
					return Result.NO_FLOOR
		for x: int in range(cell.x, cell.x + w):
			for f: int in range(cell.y, cell.y + h):
				if _owner.has(Vector2i(x, f)):
					return Result.OCCUPIED
	if funds < def.cost:
		return Result.NO_FUNDS
	return Result.OK


## Places one item; records one undo entry on success.
func place(def_id: String, cell: Vector2i) -> Result:
	var r: Result = check_place(def_id, cell)
	if r != Result.OK:
		return r
	var entry: Dictionary = _new_entry()
	_apply_place(def_id, cell, entry)
	_undo_stack.append(entry)
	version += 1
	changed.emit()
	funds_changed.emit(funds)
	return Result.OK


## Places several items in order (failures skipped) as ONE undo entry. Returns count placed.
func place_many(def_id: String, cells: Array[Vector2i]) -> int:
	var entry: Dictionary = _new_entry()
	var count: int = 0
	for cell: Vector2i in cells:
		if check_place(def_id, cell) == Result.OK:
			_apply_place(def_id, cell, entry)
			count += 1
	if count > 0:
		_undo_stack.append(entry)
		version += 1
		changed.emit()
		funds_changed.emit(funds)
	return count


## Removes the facility covering `cell`, else the structure cell. Clears undo history.
func bulldoze(cell: Vector2i) -> Result:
	var r: Result = _bulldoze_raw(cell)
	if r == Result.OK:
		_undo_stack.clear()
		version += 1
		changed.emit()
		funds_changed.emit(funds)
	return r


## Bulldozes several cells in order; returns how many were removed.
func bulldoze_many(cells: Array[Vector2i]) -> int:
	var count: int = 0
	for cell: Vector2i in cells:
		if _bulldoze_raw(cell) == Result.OK:
			count += 1
	if count > 0:
		_undo_stack.clear()
		version += 1
		changed.emit()
		funds_changed.emit(funds)
	return count


## Reverses the last place/place_many, refunding exactly what it spent.
func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	var entry: Dictionary = _undo_stack.pop_back()
	for uid: int in entry["uids"]:
		var p: Placement = _placements.get(uid, null) as Placement
		if p != null:
			_remove_placement(p)
	for cell: Vector2i in entry["structs"]:
		_structures.erase(cell)
	funds += int(entry["spent"])
	version += 1
	changed.emit()
	funds_changed.emit(funds)
	return true


## True when there is something to undo.
func can_undo() -> bool:
	return not _undo_stack.is_empty()


## Structure id at a cell ("" none, else "lobby"/"floor").
func structure_at(cell: Vector2i) -> String:
	return _structures.get(cell, "") as String


## Facility placement covering a cell, or null.
func placement_at(cell: Vector2i) -> Placement:
	var uid: int = _owner.get(cell, 0)
	return _placements.get(uid, null) as Placement if uid != 0 else null


## All facility placements (ascending uid).
func placements() -> Array[Placement]:
	var out: Array[Placement] = []
	var uids: Array = _placements.keys()
	uids.sort()
	for uid: int in uids:
		out.append(_placements[uid] as Placement)
	return out


## Copy of the structure map (Vector2i -> String).
func structure_cells() -> Dictionary:
	return _structures.duplicate()


## Highest floor with structure (0 if only the lobby).
func top_floor() -> int:
	var top: int = 0
	for cell: Vector2i in _structures:
		top = maxi(top, cell.y)
	return top


## Current live person count (kept up to date by the Simulation; 0 without one).
func population() -> int:
	return _population


## Called by the Simulation whenever people are added or removed.
func set_population(count: int) -> void:
	_population = maxi(count, 0)


## Adds (or, when negative, removes) money without touching the structure; emits funds_changed only.
func credit(amount: int) -> void:
	funds += amount
	funds_changed.emit(funds)


func _new_entry() -> Dictionary:
	var structs: Array[Vector2i] = []
	var uids: Array[int] = []
	return {"structs": structs, "uids": uids, "spent": 0}


func _apply_place(def_id: String, cell: Vector2i, entry: Dictionary) -> void:
	var def: FacilityDef = catalog.get_def(def_id)
	funds -= def.cost
	entry["spent"] = int(entry["spent"]) + def.cost
	if def.is_structure():
		_structures[cell] = def_id
		(entry["structs"] as Array[Vector2i]).append(cell)
		return
	var p := Placement.new()
	p.uid = _next_uid
	_next_uid += 1
	p.def_id = def_id
	p.cell = cell
	p.width = def.width
	p.floors_tall = def.floors_tall
	_placements[p.uid] = p
	for x: int in range(cell.x, cell.x + p.width):
		for f: int in range(cell.y, cell.y + p.floors_tall):
			_owner[Vector2i(x, f)] = p.uid
	(entry["uids"] as Array[int]).append(p.uid)


func _remove_placement(p: Placement) -> void:
	for x: int in range(p.cell.x, p.cell.x + p.width):
		for f: int in range(p.cell.y, p.cell.y + p.floors_tall):
			_owner.erase(Vector2i(x, f))
	_placements.erase(p.uid)


func _bulldoze_raw(cell: Vector2i) -> Result:
	var p: Placement = placement_at(cell)
	if p != null:
		funds += catalog.refund_for(catalog.get_def(p.def_id))
		_remove_placement(p)
		return Result.OK
	var sid: String = structure_at(cell)
	if sid == "":
		return Result.NOTHING_THERE
	var above: Vector2i = Vector2i(cell.x, cell.y + 1) if cell.y >= 0 else Vector2i(cell.x, cell.y - 1)
	if _structures.has(above) or _owner.has(cell):
		return Result.SUPPORTS_BUILDING
	funds += catalog.refund_for(catalog.get_def(sid))
	_structures.erase(cell)
	return Result.OK
