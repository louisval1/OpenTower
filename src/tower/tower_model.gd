class_name TowerModel
extends RefCounted
## Authoritative tower state: structure cells, placed facilities, funds and undo.
## Presentation never mutates state directly; it calls place/bulldoze/undo.

signal changed
signal funds_changed(funds: int)
signal undone  ## A successful undo() finished (after changed and funds_changed).
## A basement floor (`floor_index` < 0) received its first structure or facility; the Simulation forwards it to
## the M6 time capsule hook. Emitted after the operation's state is complete, before `changed`.
signal basement_floor_built(floor_index: int)
## Tier I auto-branch drew lines for `rooms` rooms in one place/place_many (`cells` line cells in all). Emitted after
## the operation's state is complete; the Simulation posts the `feed.auto_connected` line.
signal auto_connected(rooms: int, cells: int)
signal rent_level_changed(uid: int, level: String)  ## A placement's rent level was set (no re-plan, `version` is untouched).

enum Result {
	OK, UNKNOWN_ITEM, LOCKED, NO_FUNDS, OUT_OF_LOT, WRONG_FLOOR, NO_SUPPORT,
	NO_FLOOR, OCCUPIED, ALREADY_BUILT, NOTHING_THERE, SUPPORTS_BUILDING,
	TOO_SHORT, TOO_TALL, INVALID_VALUE, BAD_FLOOR, TOO_NARROW, TOO_MANY, NOT_MOVABLE,
}

const SKY_LOBBY_ID: String = "sky_lobby"
const SLAB_ID: String = "floor"
const SHAFT_DEPART_MAX_S: int = 60
const SHAFT_DEPART_STEP_S: int = 5

## One placed facility. `cell` is the left cell on the bottom floor.
class Placement extends RefCounted:
	var uid: int = 0
	var def_id: String = ""
	var cell: Vector2i = Vector2i.ZERO
	var width: int = 1
	var floors_tall: int = 1
	## Shafts only: {"cars": int, "stops": Array[int] (absolute floors), "depart_wait_s": int (optional),
	## "modes": {block id: mode} (optional overrides)}. Empty for other facilities.
	var config: Dictionary = {}
	## Sprite variant (index into RoomVariants for `def_id`), chosen once when placed and kept for the
	## placement's life (design/art-bible.md section 7). 0 for facilities without variants. No save format
	## exists yet; when one does, store this field with the placement.
	var variant: int = 0

	## True when the footprint covers the given cell.
	func covers(c: Vector2i) -> bool:
		return c.x >= cell.x and c.x < cell.x + width \
				and c.y >= cell.y and c.y < cell.y + floors_tall

var catalog: FacilityCatalog
## Incremented every time `changed` is emitted; caches (RoutePlanner) key on it.
var version: int = 0
var funds: int = 0
var tier: int = 1
## Incremented when only economy settings change (rent levels); route caches do not key on it.
var econ_version: int = 0
## Money spent on building and money refunded (bulldoze, undo, car removal) since the last take_construction_totals().
var construction_spent: int = 0
var construction_refunded: int = 0
## Saved lower bound kept from M6 (0). The effective lowest floor is `lowest_build_floor()`, which also honours
## the underground rule from endgame.json, so old saves (min_build_floor 0) still allow basements.
var min_build_floor: int = 0
## Underground rules (endgame.json "underground"); tests may replace it.
var endgame: EndgameConfig = EndgameConfig.load_default()
## Valid time-block ids for set_shaft_mode (the Simulation fills it from SimConfig); empty = not checked.
var lift_block_ids: Array[String] = []
## Lift depart-wait override under the two-clock pace (two-clock-pace R5). 0 = pace inactive (legacy 0-60 game s,
## 5 s steps). Otherwise game seconds per screen second at the default speed; the override is entered in screen
## seconds (steps DEPART_PACE_STEP_S) between depart_pace_min_s and depart_pace_max_s game s. The Simulation fills these.
var depart_pace_g: float = 0.0
var depart_pace_min_s: int = 0
var depart_pace_max_s: int = 0
const DEPART_PACE_STEP_S: float = 0.1
const DEPART_PACE_MAX_SCREEN_S: float = 2.0
## Sky lobby rules (sim config "sky" section; the Simulation overwrites these from SimConfig).
var sky_lobby_every: int = 15
var sky_lobby_min_width: int = 20
## Room sprite variants used to choose Placement.variant; empty = every placement gets variant 0.
var variants: RoomVariants = RoomVariants.new()

var _structures: Dictionary = {}  ## Vector2i -> String (def id)
var _placements: Dictionary = {}  ## uid -> Placement
var _placements_sorted: Array[Placement] = []  ## cache of placements() order; rebuilt lazily
var _placements_dirty: bool = true
var _owner: Dictionary = {}  ## Vector2i -> uid (facility footprint cells)
var _next_uid: int = 1
var _pending_basements: Array[int] = []  ## floors first built in the current operation
var _population: int = 0
var _undo_stack: Array[Dictionary] = []  ## {structs: Array[Vector2i], uids: Array[int], spent: int}
## Utility line geometry (ADR-0001). Edits bump `lines.lines_version`, never `version` (no route re-plan).
var lines: LineNetwork = LineNetwork.new()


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
		Result.TOO_SHORT: return "Shaft is too short."
		Result.TOO_TALL: return "Shaft is too tall."
		Result.INVALID_VALUE: return "Invalid setting."
		Result.BAD_FLOOR: return "Sky lobbies go on floors 15, 30, 45 and so on."
		Result.TOO_NARROW: return "Sky lobby is too narrow."
		Result.TOO_MANY: return "The tower already has the most of these it can hold."
		Result.NOT_MOVABLE: return "This can't be moved."
	return ""


## Checks whether `def_id` can be placed at `cell` without changing anything. A lift is one fixed
## 4x1 segment: touching a lift segment of the same column above or below it merges into one shaft.
## `ignore_uid` (> 0) treats that placement as absent (its footprint does not block, it does not count toward
## the hub limit); `check_move` uses it so a facility can slide over its own cells.
func check_place(def_id: String, cell: Vector2i, ignore_uid: int = 0) -> Result:
	var def: FacilityDef = catalog.get_def(def_id)
	if def == null:
		return Result.UNKNOWN_ITEM
	if def.tier > tier:
		return Result.LOCKED
	var w: int = 1 if def.is_structure() else def.width
	var h: int = 1 if def.is_structure() else def.floors_tall
	var cost: int = cost_at(def, cell.y)
	var nb: Dictionary = {}
	if def.is_vertical_run():  # lifts and the Utility Shaft share placement, pricing and merging
		nb = _shaft_neighbors(def_id, cell)
		var total: int = 1 + _shaft_floors(nb["below"]) + _shaft_floors(nb["above"])
		if total > def.floors_max:
			return Result.TOO_TALL
		if def.is_shaft() and nb["below"] == null and nb["above"] == null:
			cost += FacilitySim.from_def(def).car_cost  # a lift's first segment buys its car
	var bottom: int = footprint_bottom(def, cell)
	if cell.x < 0 or cell.x + w > TowerGrid.LOT_CELLS or bottom < lowest_build_floor() \
			or bottom + h - 1 > TowerGrid.MAX_FLOOR:
		return Result.OUT_OF_LOT
	match def.floors:
		"ground":
			if cell.y != 0:
				return Result.WRONG_FLOOR
		"above":
			if cell.y < 1:
				return Result.WRONG_FLOOR
		"below":
			if cell.y > -1:
				return Result.WRONG_FLOOR
		"sky":
			if not is_sky_floor(cell.y):
				return Result.BAD_FLOOR
		_:
			# "any": every floor, but ground holds the lobby only (a slab or shaft cell is not a lobby).
			if def.is_structure() and cell.y == 0:
				return Result.WRONG_FLOOR
	if def.min_floor != FacilityDef.NO_MIN_FLOOR and cell.y < def.min_floor:
		return Result.WRONG_FLOOR  # e.g. the Sky Garden needs floor 50 or higher
	if bool(def.sim.get("hub", false)):
		if cell.y != endgame.hub_top_floor:
			return Result.WRONG_FLOOR  # the hub's top floor sits directly under the lobby
		var hubs: int = hub_count()
		if ignore_uid > 0:
			var moving: Placement = placement(ignore_uid)
			if moving != null and moving.def_id == def_id:
				hubs -= 1
		if hubs >= endgame.max_hubs:
			return Result.TOO_MANY
	if def.is_structure():
		if _structures.has(cell):
			if not _is_convertible(def, cell):
				return Result.ALREADY_BUILT
			if _owner.has(cell):
				return Result.OCCUPIED
			cost = _net_cost(def, cell)
		if cell.y > 0 and not _structures.has(Vector2i(cell.x, cell.y - 1)):
			return Result.NO_SUPPORT
		if cell.y < 0 and not _structures.has(Vector2i(cell.x, cell.y + 1)):
			return Result.NO_SUPPORT
	else:
		for x: int in range(cell.x, cell.x + w):
			for f: int in range(bottom, bottom + h):
				if not _structures.has(Vector2i(x, f)):
					return Result.NO_FLOOR
		var members: Array[Placement] = []
		if def.stackable and ignore_uid == 0:
			members = _stack_members(def_id, cell.x, bottom, bottom + h - 1)
		for x: int in range(cell.x, cell.x + w):
			for f: int in range(bottom, bottom + h):
				var owner_uid: int = _owner.get(Vector2i(x, f), 0)
				if owner_uid != 0 and owner_uid != ignore_uid and not _is_member(members, owner_uid):
					return Result.OCCUPIED
		if def.stackable and ignore_uid == 0:
			var sr: Result = _check_stack(def, bottom, bottom + h - 1, members)
			if sr != Result.OK:
				return sr
			cost = _stack_cost(def, bottom, bottom + h - 1, members)
	if funds < cost:
		return Result.NO_FUNDS
	return Result.OK


## Why placement `uid` cannot be moved at all: NOTHING_THERE (unknown uid), NOT_MOVABLE (lifts, shafts and
## defs with `movable: false`), else OK.
func move_block_reason(uid: int) -> Result:
	var pl: Placement = placement(uid)
	if pl == null:
		return Result.NOTHING_THERE
	var def: FacilityDef = catalog.get_def(pl.def_id)
	if def == null or not def.is_movable():
		return Result.NOT_MOVABLE
	if def.stackable and pl.floors_tall != def.floors_tall:
		return Result.NOT_MOVABLE  # a merged stack is not a one-piece facility any more
	return Result.OK


## Checks moving placement `uid` so its anchor is `to_cell` (same convention as `check_place`: the bottom floor,
## or the top floor for `below` facilities). A move is free, so funds and tier are not checked; footprint, floor
## rules and support are, ignoring the placement's own cells. The Sky Garden may only slide on its own floor.
func check_move(uid: int, to_cell: Vector2i) -> Result:
	var blocked: Result = move_block_reason(uid)
	if blocked != Result.OK:
		return blocked
	var pl: Placement = placement(uid)
	var def: FacilityDef = catalog.get_def(pl.def_id)
	if def.id == "sky_garden" and to_cell.y != pl.cell.y:
		return Result.WRONG_FLOOR
	var saved_tier: int = tier
	tier = maxi(tier, def.tier)  # an owned facility stays movable after a tier change
	var r: Result = check_place(pl.def_id, to_cell, uid)
	tier = saved_tier
	return Result.OK if r == Result.NO_FUNDS else r


## Moves placement `uid` to `to_cell` for free (see `check_move`). Keeps uid, variant and config. One undo
## entry; moving onto its own cell is a no-op that returns OK. Emits `changed` and `funds_changed`.
func move_placement(uid: int, to_cell: Vector2i) -> Result:
	var r: Result = check_move(uid, to_cell)
	if r != Result.OK:
		return r
	var pl: Placement = placement(uid)
	var def: FacilityDef = catalog.get_def(pl.def_id)
	var new_cell: Vector2i = Vector2i(to_cell.x, footprint_bottom(def, to_cell))
	if new_cell == pl.cell:
		return Result.OK
	var entry: Dictionary = _new_entry()
	(entry["moved"] as Array).append({"uid": uid, "cell": pl.cell})
	_remove_placement(pl)
	pl.cell = new_cell
	_insert_placement(pl)
	_undo_stack.append(entry)
	version += 1
	changed.emit()
	funds_changed.emit(funds)
	return Result.OK


## The Sky Garden placement anchored (base floor) on `f`, or null.
func garden_base_at(f: int) -> Placement:
	for pl: Placement in placements_cached():
		if pl.cell.y == f:
			var d: FacilityDef = catalog.get_def(pl.def_id)
			if d != null and bool(d.sim.get("landmark", false)) and d.id == "sky_garden":
				return pl
	return null


## True when an express shaft has an enabled stop on the base floor of Sky Garden `pl` (the Landmark's
## "Express Lift stop on its floor"). The stop is on by default when the garden is placed.
func garden_has_express_stop(pl: Placement) -> bool:
	for s: Placement in placements_cached():
		if s.config.is_empty():
			continue
		var fs: FacilitySim = FacilitySim.from_def(catalog.get_def(s.def_id))
		if not fs.stop_floor_kind.has(EndgameConfig.GARDEN_STOP_KIND):
			continue
		if pl.cell.y < s.cell.y or pl.cell.y > s.cell.y + s.floors_tall - 1:
			continue
		if (s.config.get("stops", []) as Array).has(pl.cell.y) and stop_floor_valid(s, pl.cell.y):
			return true
	return false


## Number of Transit Hubs (facilities with `sim.hub`) in the tower.
func hub_count() -> int:
	var n: int = 0
	for pl: Placement in placements():
		var d: FacilityDef = catalog.get_def(pl.def_id)
		if d != null and bool(d.sim.get("hub", false)):
			n += 1
	return n


## Lowest buildable floor index: the lower of the saved `min_build_floor` and the underground rule.
func lowest_build_floor() -> int:
	return mini(min_build_floor, endgame.min_floor)


## Bottom floor a placement of `def` at `cell` occupies. `below` facilities are anchored at their TOP floor
## (`cell.y`) and extend downward; everything else anchors at its bottom floor (spec m7 3.1).
func footprint_bottom(def: FacilityDef, cell: Vector2i) -> int:
	if def.floors == "below" and not def.is_structure() and not def.is_shaft():
		return cell.y - def.floors_tall + 1
	return cell.y


## Price of `def` anchored at floor `floor_index`: base cost times `endgame.cost_mult` for basements (floor < 0).
## Above-ground floors keep the base price in A1 (the height slope there is not applied yet; see report).
func cost_at(def: FacilityDef, floor_index: int) -> int:
	if floor_index >= 0:
		return def.cost
	return roundi(def.cost * endgame.cost_mult(floor_index))


## Places `floors` lift segments bottom-up from `cell` (one undo entry, all or nothing). Convenience for
## tests and tools; the editor places one segment per click with place().
func place_shaft(def_id: String, cell: Vector2i, floors: int) -> Result:
	var entry: Dictionary = _new_entry()
	for i: int in range(floors):
		var c: Vector2i = Vector2i(cell.x, cell.y + i)
		var r: Result = check_place(def_id, c)
		if r != Result.OK:
			_revert_entry(entry)
			_pending_basements.clear()
			return r
		_apply_place(def_id, c, entry)
	if floors <= 0:
		return Result.TOO_SHORT
	_undo_stack.append(entry)
	version += 1
	_flush_basements()
	changed.emit()
	funds_changed.emit(funds)
	return Result.OK


## Outcome of a vertical run (see `preview_run`).
## `result`: what `place_run` would return. `cost`: money the run would spend (valid even when `result` is
## NO_FUNDS; 0 when it fails for another reason). `new_floors` / `skipped_floors`: floors the run builds and floors
## already holding the same lift/stairs column (skipped, not charged). `total_floors`: height of the whole
## merged column the run ends up in.
func preview_run(def_id: String, bottom_cell: Vector2i, top_floor: int) -> Dictionary:
	var out: Dictionary = {"result": Result.OK, "cost": 0, "new_floors": 0, "skipped_floors": 0, "total_floors": 0}
	var def: FacilityDef = catalog.get_def(def_id)
	if def == null:
		out["result"] = Result.UNKNOWN_ITEM
		return out
	if not (def.is_shaft() or def.stackable):
		out["result"] = Result.INVALID_VALUE
		return out
	var lo: int = mini(bottom_cell.y, top_floor)
	var hi: int = maxi(bottom_cell.y, top_floor)
	# Dry run on the real state with unlimited funds, then rolled back, so the cost is exact (merges, car
	# refunds, basement multipliers) and NO_FUNDS is judged on the whole run, not floor by floor.
	var saved: Dictionary = {"funds": funds, "uid": _next_uid, "spent": construction_spent,
			"refunded": construction_refunded}
	var pending_before: Array[int] = _pending_basements.duplicate()
	funds = 1 << 60
	var entry: Dictionary = _new_entry()
	var r: Result = _apply_run(def, bottom_cell.x, lo, hi, entry, out)
	if r == Result.OK:
		var col: Placement = placement_at(Vector2i(bottom_cell.x, lo))
		out["total_floors"] = 0 if col == null else col.floors_tall
		var min_h: int = maxi(2, def.floors_min) if def.is_shaft() else 2
		if col == null or col.floors_tall < min_h:
			r = Result.TOO_SHORT
		elif int(out["new_floors"]) == 0:
			r = Result.ALREADY_BUILT
	var spent: int = int(entry["spent"])
	_revert_entry(entry)
	funds = int(saved["funds"])
	_next_uid = int(saved["uid"])
	construction_spent = int(saved["spent"])
	construction_refunded = int(saved["refunded"])
	_pending_basements = pending_before
	out["cost"] = spent if r == Result.OK else 0
	if r == Result.OK and funds < spent:
		r = Result.NO_FUNDS
	out["result"] = r
	return out


## Checks a whole vertical run of a lift/shaft or stairs column from `bottom_cell` (x and one end floor) to
## `top_floor` (either order) without changing anything. Floors that already hold the same column are skipped, the
## rest are built and merged with neighbours exactly as `place` would; the run is judged as a whole (shaft
## `floors_max`, minimum height, floor support, occupancy, total cost against funds). Returns OK or the first
## failure; UNKNOWN_ITEM / INVALID_VALUE for ids that are neither shafts nor stackable.
func check_place_run(def_id: String, bottom_cell: Vector2i, top_floor: int) -> Result:
	return preview_run(def_id, bottom_cell, top_floor)["result"] as Result


## Money `place_run` would spend (0 when the run is invalid for a reason other than funds). Use `preview_run`
## to get the result, skipped floors and total height together.
func run_cost(def_id: String, bottom_cell: Vector2i, top_floor: int) -> int:
	return int(preview_run(def_id, bottom_cell, top_floor)["cost"])


## Builds a whole vertical run (see `check_place_run`) as ONE undo entry, all or nothing. Returns the result;
## nothing changes unless it is OK. Emits `changed` and `funds_changed` once.
func place_run(def_id: String, bottom_cell: Vector2i, top_floor: int) -> Result:
	var pv: Dictionary = preview_run(def_id, bottom_cell, top_floor)
	if int(pv["result"]) != Result.OK:
		return pv["result"] as Result
	var def: FacilityDef = catalog.get_def(def_id)
	var entry: Dictionary = _new_entry()
	var r: Result = _apply_run(def, bottom_cell.x, mini(bottom_cell.y, top_floor), maxi(bottom_cell.y, top_floor), entry, {})
	if r != Result.OK:  # cannot happen after a clean preview; keep the all-or-nothing promise anyway
		_revert_entry(entry)
		_pending_basements.clear()
		return r
	_undo_stack.append(entry)
	version += 1
	_flush_basements()
	changed.emit()
	funds_changed.emit(funds)
	return Result.OK


## Applies a run floor range [lo, hi] of column `x` into `entry` (no signals, no undo push). Stairs go in as one
## stack span; lifts one segment per floor, bottom-up, skipping floors that already hold this shaft column.
## Fills `stats` (new_floors, skipped_floors) when given. On failure the caller reverts `entry`.
func _apply_run(def: FacilityDef, x: int, lo: int, hi: int, entry: Dictionary, stats: Dictionary) -> Result:
	var new_n: int = 0
	var skip_n: int = 0
	if def.stackable:
		var members: Array[Placement] = _stack_members(def.id, x, lo, hi)
		var r: Result = _check_stack_span(def, x, lo, hi, members)
		if r != Result.OK:
			return r
		for f: int in range(lo, hi + 1):
			if _stack_covers(members, f):
				skip_n += 1
			else:
				new_n += 1
		_apply_stack(def, x, lo, hi, entry)
	else:
		for f: int in range(lo, hi + 1):
			var c := Vector2i(x, f)
			var ex: Placement = placement_at(c)
			if ex != null and ex.def_id == def.id and ex.cell.x == x and not ex.config.is_empty():
				skip_n += 1
				continue
			var r2: Result = check_place(def.id, c)
			if r2 != Result.OK:
				return r2
			_apply_place(def.id, c, entry)
			new_n += 1
	stats["new_floors"] = new_n
	stats["skipped_floors"] = skip_n
	return Result.OK


## Places one item (a lift: one segment, merging with neighbours); records one undo entry on success.
func place(def_id: String, cell: Vector2i) -> Result:
	var r: Result = check_place(def_id, cell)
	if r != Result.OK:
		return r
	var entry: Dictionary = _new_entry()
	_apply_place(def_id, cell, entry)
	var drawn: int = auto_branch_cells(def_id, cell, entry)
	_undo_stack.append(entry)
	version += 1
	_flush_basements()
	changed.emit()
	funds_changed.emit(funds)
	if drawn > 0:
		auto_connected.emit(1, drawn)
	return Result.OK


## Places several items in order (failures skipped) as ONE undo entry. Returns count placed.
func place_many(def_id: String, cells: Array[Vector2i]) -> int:
	var sky_def: FacilityDef = catalog.get_def(def_id)
	if sky_def != null and sky_def.floors == "sky":
		return cells.size() if place_sky_run(def_id, cells) == Result.OK else 0
	var entry: Dictionary = _new_entry()
	var count: int = 0
	var rooms: int = 0
	var drawn: int = 0
	for cell: Vector2i in cells:
		if check_place(def_id, cell) == Result.OK:
			_apply_place(def_id, cell, entry)
			count += 1
			var n: int = auto_branch_cells(def_id, cell, entry)
			if n > 0:
				rooms += 1
				drawn += n
	if count > 0:
		_undo_stack.append(entry)
		version += 1
		_flush_basements()
		changed.emit()
		funds_changed.emit(funds)
		if drawn > 0:
			auto_connected.emit(rooms, drawn)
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


## True when `f` may hold a sky lobby: a multiple of `sky_lobby_every` and at least that high.
func is_sky_floor(f: int) -> bool:
	return sky_lobby_every > 0 and f >= sky_lobby_every and f % sky_lobby_every == 0


## Contiguous runs of sky lobby structure cells, one per run (a run is one floor, cells side by side).
## Sky lobbies are structures with no Placement, so this reads the structure map. Cheap: one pass, no state.
func sky_lobby_run_count() -> int:
	var n: int = 0
	for cell: Vector2i in _structures:
		if _structures[cell] == SKY_LOBBY_ID and _structures.get(Vector2i(cell.x - 1, cell.y), "") != SKY_LOBBY_ID:
			n += 1
	return n


## Checks a drag-sized sky lobby run (cells of one floor, already built sky lobby cells count toward the
## width). Order of refusals: LOCKED, BAD_FLOOR, TOO_NARROW, first bad cell, NO_FUNDS (net of slab refunds).
func check_place_sky_run(def_id: String, cells: Array[Vector2i]) -> Result:
	var def: FacilityDef = catalog.get_def(def_id)
	if def == null:
		return Result.UNKNOWN_ITEM
	if def.tier > tier:
		return Result.LOCKED
	if cells.is_empty():
		return Result.TOO_NARROW
	var floor_y: int = cells[0].y
	var seen: Dictionary = {}
	for c: Vector2i in cells:
		if c.y != floor_y or c.x < 0 or c.x >= TowerGrid.LOT_CELLS or not is_sky_floor(c.y):
			return Result.BAD_FLOOR
		seen[c] = true
	if seen.size() < sky_lobby_min_width:
		return Result.TOO_NARROW
	var total: int = 0
	for c: Vector2i in seen:
		if _structures.get(c, "") == def_id:
			continue
		var r: Result = check_place(def_id, c)
		if r != Result.OK and r != Result.NO_FUNDS:
			return r
		total += _net_cost(def, c)
	if funds < total:
		return Result.NO_FUNDS
	return Result.OK


## Places a sky lobby run as one undo entry (all or nothing); slab cells are converted with a full slab refund.
func place_sky_run(def_id: String, cells: Array[Vector2i]) -> Result:
	var r: Result = check_place_sky_run(def_id, cells)
	if r != Result.OK:
		return r
	var entry: Dictionary = _new_entry()
	var done: Dictionary = {}
	for c: Vector2i in cells:
		if done.has(c) or _structures.get(c, "") == def_id:
			continue
		done[c] = true
		_apply_place(def_id, c, entry)
	_undo_stack.append(entry)
	version += 1
	_flush_basements()
	changed.emit()
	funds_changed.emit(funds)
	return Result.OK


## Reverses the last place/place_many, refunding exactly what it spent.
func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	var entry: Dictionary = _undo_stack.pop_back() as Dictionary
	_revert_entry(entry)
	if not bool(entry.get("lines_only", false)):
		version += 1
	changed.emit()
	funds_changed.emit(funds)
	undone.emit()
	return true


## True when there is something to undo.
## Removes a placement with no refund (a fire destroyed it; the slab stays). False for shafts and unknown uids.
func destroy_placement(uid: int) -> bool:
	var p: Placement = _placements.get(uid, null) as Placement
	if p == null or not p.config.is_empty():
		return false
	var dp: FacilityDef = catalog.get_def(p.def_id)
	if dp != null and dp.is_utility_shaft():
		return false  # like lifts, a fire does not take the shaft
	_remove_placement(p)
	_undo_stack.clear()
	version += 1
	changed.emit()
	return true


## Forgets the undo history (the starter core is not undoable).
func clear_undo_history() -> void:
	_undo_stack.clear()


func can_undo() -> bool:
	return not _undo_stack.is_empty()


## Placement by uid, or null.
func placement(uid: int) -> Placement:
	return _placements.get(uid, null) as Placement


## True when the placement earns money from its price (rent, sale, night, visit or fee), so a rent level applies.
func rent_level_applies(uid: int) -> bool:
	var pl: Placement = placement(uid)
	if pl == null:
		return false
	var def: FacilityDef = catalog.get_def(pl.def_id)
	if def == null:
		return false
	for key: String in ["rent_per_quarter", "sale_price", "price_per_night", "price_per_visit", "fee_per_visit"]:
		if int(def.sim.get(key, 0)) > 0:
			return true
	return false


## Rent level of a placement ("normal" when unset or unknown uid).
func rent_level(uid: int) -> String:
	var pl: Placement = placement(uid)
	if pl == null:
		return RentLevels.NORMAL
	return str(pl.config.get("rent_level", RentLevels.NORMAL))


## Sets the rent level (low, normal, high). False for an unknown uid, an invalid level or a facility
## that earns nothing. Bumps `econ_version` (not `version`: no re-plan), clears undo and emits `rent_level_changed`.
func set_rent_level(uid: int, level: String) -> bool:
	if not RentLevels.is_valid(level) or not rent_level_applies(uid):
		return false
	var pl: Placement = placement(uid)
	if rent_level(uid) == level:
		return true
	if level == RentLevels.NORMAL:
		pl.config.erase("rent_level")
	else:
		pl.config["rent_level"] = level
	econ_version += 1
	_undo_stack.clear()
	rent_level_changed.emit(uid, level)
	return true


## Structure id at a cell ("" none, else "lobby"/"floor").
func structure_at(cell: Vector2i) -> String:
	return _structures.get(cell, "") as String


## Facility placement covering a cell, or null.
func placement_at(cell: Vector2i) -> Placement:
	var uid: int = _owner.get(cell, 0)
	return _placements.get(uid, null) as Placement if uid != 0 else null


## All facility placements (ascending uid). Returns a fresh array the caller may modify.
func placements() -> Array[Placement]:
	return placements_cached().duplicate()


## Read-only view of the cached, uid-sorted placement list. The array is shared and rebuilt only when a
## placement is added or removed: callers must not modify it nor keep it across model edits.
## Example: `for p in model.placements_cached(): ...` (hot draw paths).
func placements_cached() -> Array[Placement]:
	if _placements_dirty:
		var uids: Array = _placements.keys()
		uids.sort()
		_placements_sorted = []
		for uid: int in uids:
			_placements_sorted.append(_placements[uid] as Placement)
		_placements_dirty = false
	return _placements_sorted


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


## Returns the construction ledger totals {spent, refunded} and resets them (the Simulation calls it at quarter end).
func take_construction_totals() -> Dictionary:
	var out: Dictionary = {"spent": construction_spent, "refunded": construction_refunded}
	construction_spent = 0
	construction_refunded = 0
	return out


func _spend(amount: int) -> void:
	funds -= amount
	construction_spent += amount


func _refund(amount: int) -> void:
	funds += amount
	construction_refunded += amount


## Save state as JSON-safe data: structures [x, y, id], placements, funds, tier, uid counter.
## Undo history is not saved. Arrays are sorted so equal states give equal output.
func to_dict() -> Dictionary:
	var structs: Array = []
	var cells: Array = _structures.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c: Vector2i in cells:
		structs.append([c.x, c.y, _structures[c]])
	var placed: Array = []
	for p: Placement in placements():
		var row: Dictionary = {"uid": p.uid, "def": p.def_id, "x": p.cell.x, "y": p.cell.y}
		var pdef: FacilityDef = catalog.get_def(p.def_id)
		if pdef != null and pdef.stackable and p.floors_tall != pdef.floors_tall:
			row["floors"] = p.floors_tall  # merged stairs stack; absent = default height (old saves)
		placed.append(row)
	return {"funds": funds, "tier": tier, "min_build_floor": min_build_floor,
			"next_uid": _next_uid, "structures": structs, "placements": placed, "lines": lines.to_dict()}


## Replaces this model's state from `to_dict()` data (instance stays, so views keep their wiring).
## Returns false and leaves the model unchanged when the data is malformed or names an unknown
## item. Clears undo history and emits `changed` and `funds_changed`.
func load_dict(d: Dictionary) -> bool:
	var new_structs: Dictionary = {}
	var new_placements: Dictionary = {}
	var new_owner: Dictionary = {}
	for row: Variant in d.get("structures", []):
		if not (row is Array) or (row as Array).size() != 3 or catalog.get_def(String(row[2])) == null:
			return false
		new_structs[Vector2i(int(row[0]), int(row[1]))] = String(row[2])
	var max_uid: int = 0
	for row: Variant in d.get("placements", []):
		if not (row is Dictionary):
			return false
		var def: FacilityDef = catalog.get_def(String((row as Dictionary).get("def", "")))
		if def == null:
			return false
		var p := Placement.new()
		p.uid = int(row.get("uid", 0))
		p.def_id = def.id
		p.cell = Vector2i(int(row.get("x", 0)), int(row.get("y", 0)))
		p.width = def.width
		p.floors_tall = def.floors_tall
		if def.stackable:
			p.floors_tall = maxi(1, int(row.get("floors", def.floors_tall)))
		if p.uid <= 0 or new_placements.has(p.uid):
			return false
		new_placements[p.uid] = p
		max_uid = maxi(max_uid, p.uid)
		for x: int in range(p.cell.x, p.cell.x + p.width):
			for f: int in range(p.cell.y, p.cell.y + p.floors_tall):
				if new_owner.has(Vector2i(x, f)):
					return false
				new_owner[Vector2i(x, f)] = p.uid
	var line_data: Variant = d.get("lines", {})
	if not (line_data is Dictionary) or not LineNetwork.new(lines.config).from_dict(line_data as Dictionary):
		return false
	_structures = new_structs
	_placements = new_placements
	_owner = new_owner
	lines.from_dict(line_data as Dictionary)
	funds = int(d.get("funds", funds))
	tier = int(d.get("tier", tier))
	min_build_floor = int(d.get("min_build_floor", min_build_floor))
	_next_uid = maxi(int(d.get("next_uid", 1)), max_uid + 1)
	_undo_stack.clear()
	extend_mid_room_stubs()
	changed.emit()
	funds_changed.emit(funds)
	return true


## Why `utility`/`layer` cannot take a line cell at `cell` (add) or has none to remove: OK, UNKNOWN_ITEM (bad
## utility or layer), NO_FLOOR (branch needs a slab or room cell), WRONG_FLOOR (riser only in a Utility Shaft's
## channel column, its left column), ALREADY_BUILT, NOTHING_THERE (remove), NO_FUNDS. Changes nothing.
func check_line(utility: String, layer: String, cell: Vector2i, adding: bool = true) -> Result:
	if not lines.is_utility(utility) or not LineNetwork.is_layer(layer):
		return Result.UNKNOWN_ITEM
	var present: bool = lines.has_cell(utility, layer, cell)
	if not adding:
		return Result.OK if present else Result.NOTHING_THERE
	if present:
		return Result.ALREADY_BUILT
	if layer == LineNetwork.RISER:
		if not is_riser_column(cell):
			return Result.WRONG_FLOOR
	elif not _structures.has(cell) and not _owner.has(cell):
		return Result.NO_FLOOR
	if funds < lines.cost_of(utility, layer):
		return Result.NO_FUNDS
	return Result.OK


## True when `cell` is the channel (left) column of a Utility Shaft on that floor.
func is_riser_column(cell: Vector2i) -> bool:
	var p: Placement = placement_at(cell)
	if p == null or p.cell.x != cell.x:
		return false
	var def: FacilityDef = catalog.get_def(p.def_id)
	return def != null and def.is_utility_shaft()


## Draws line cells of one layer. Invalid or unaffordable cells are skipped; the rest are ONE undo entry that
## refunds 100 %. Bumps `lines.lines_version`, not `version`. Returns how many were added.
func add_line_cells(utility: String, layer: String, cells: Array[Vector2i]) -> int:
	var entry: Dictionary = _new_entry()
	entry["lines_only"] = true
	var added: Array = []
	for c: Vector2i in cells:
		if check_line(utility, layer, c) != Result.OK:
			continue
		lines.add_cell(utility, layer, c)
		var price: int = lines.cost_of(utility, layer)
		_spend(price)
		entry["spent"] = int(entry["spent"]) + price
		added.append({"u": utility, "layer": layer, "cell": c})
	if added.is_empty():
		return 0
	entry["lines"] = added
	_undo_stack.append(entry)
	funds_changed.emit(funds)
	changed.emit()
	return added.size()


## Removes line cells of one layer, refunding `bulldoze_refund` (50 %, floored) of each price. Like bulldoze it
## clears undo history. Bumps `lines_version`, not `version`. Returns how many were removed.
func remove_line_cells(utility: String, layer: String, cells: Array[Vector2i]) -> int:
	var removed: int = 0
	for c: Vector2i in cells:
		if check_line(utility, layer, c, false) != Result.OK:
			continue
		lines.remove_cell(utility, layer, c)
		_refund(floori(lines.cost_of(utility, layer) * lines.config.bulldoze_refund))
		removed += 1
	if removed > 0:
		_undo_stack.clear()
		funds_changed.emit(funds)
		changed.emit()
	return removed


## Tier I auto-branch (01-systems s12, ADR-0001 s5), called by place/place_many right after a room is placed at
## `cell`. While `tier` is 1 and utilities.enforce and utilities.auto_branch are on, a room with loads draws, per
## utility it loads, branch cells from its footprint edge to the nearest riser cell on one of its floors within
## `auto_branch_reach` cells. Existing cells are reused (free). Paid at the normal cell price, recorded in the
## placement's undo `entry` (so undo removes room and branches, full refund). All-or-nothing on funds: when the
## total is not affordable nothing is drawn. Rooms with no tap in reach, or a gap without floor, get nothing.
## Returns the number of cells drawn (deterministic: ties go to the lowest floor, then the lowest x).
func auto_branch_cells(def_id: String, cell: Vector2i, entry: Dictionary) -> int:
	var cfg: UtilityConfig = lines.config
	if tier > 1 or not cfg.enforce or not cfg.auto_branch or not cfg.loads.has(def_id):
		return 0
	var p: Placement = placement_at(cell)
	if p == null or p.def_id != def_id:
		return 0
	var x1: int = p.cell.x + p.width - 1
	var plan: Array = []  # {u, cell}
	var total: int = 0
	for u: String in cfg.utilities:
		if cfg.load_of(def_id, u) <= 0:
			continue
		var best: Vector2i = Vector2i.ZERO
		var best_d: int = cfg.auto_branch_reach + 1
		for r: Vector2i in lines.cells(u, LineNetwork.RISER):  # sorted by floor then x
			if r.y < p.cell.y or r.y >= p.cell.y + p.floors_tall:
				continue
			var d: int = p.cell.x - r.x if r.x < p.cell.x else (r.x - x1 if r.x > x1 else 0)
			if d < best_d:
				best_d = d
				best = r
		if best_d > cfg.auto_branch_reach:
			continue
		if best.x >= p.cell.x and best.x <= x1:
			continue  # a riser inside the footprint cannot happen (the shaft owns its cell)
		# Route to the nearest port (12 s2): the cell just outside the end, else the edge cell when the outside has no floor.
		var left: bool = best.x < p.cell.x
		var targets: Array[int] = []
		targets.assign([p.cell.x - 1, p.cell.x] if left else [x1 + 1, x1])
		var run: Array[Vector2i] = []
		var ok: bool = false
		for tx: int in targets:
			run = []
			for x: int in range(mini(best.x, tx), maxi(best.x, tx) + 1):
				run.append(Vector2i(x, best.y))
			ok = true
			for c: Vector2i in run:
				if c != best and not lines.has_cell(u, LineNetwork.BRANCH, c) and not _structures.has(c) and not _owner.has(c):
					ok = false
					break
			if ok:
				break
		# A riser sitting on the port connects by itself (zero-length stub): nothing to draw.
		if ok and run.size() == 1:
			continue
		if not ok:
			continue
		for c: Vector2i in run:
			if not lines.has_cell(u, LineNetwork.BRANCH, c):
				plan.append({"u": u, "cell": c})
				total += lines.cost_of(u, LineNetwork.BRANCH)
	if plan.is_empty() or total > funds:
		return 0
	var added: Array = entry.get("lines", []) as Array
	for item: Dictionary in plan:
		lines.add_cell(String(item["u"]), LineNetwork.BRANCH, item["cell"] as Vector2i)
		added.append({"u": item["u"], "layer": LineNetwork.BRANCH, "cell": item["cell"]})
	_spend(total)
	entry["spent"] = int(entry["spent"]) + total
	entry["lines"] = added
	return plan.size()


## One-time load pass (design/utilities/12 s2): a room whose only branch under it is a mid-room dead end (no branch or
## riser on a port) gets that branch free-extended along its floor to the nearest edge cell, so old towers keep their rooms.
## Returns the number of cells added. Idempotent. No cost, no undo entry, save format unchanged.
func extend_mid_room_stubs() -> int:
	var cfg: UtilityConfig = lines.config
	var added: int = 0
	var ids: Array = _placements.keys()
	ids.sort()
	for uid: int in ids:
		var p: Placement = _placements[uid]
		if not cfg.loads.has(p.def_id) or p.width < 3:
			continue
		var x1: int = p.cell.x + p.width - 1
		for u: String in cfg.utilities:
			if cfg.load_of(p.def_id, u) <= 0:
				continue
			var foot: Array = []
			for f: int in range(p.cell.y, p.cell.y + p.floors_tall):
				for x: int in range(p.cell.x, x1 + 1):
					foot.append(Vector2i(x, f))
			var on_port: bool = false
			for c: Vector2i in UtilitySolver.port_cells(foot, cfg.tap_reach):
				if lines.has_cell(u, LineNetwork.BRANCH, c) or lines.has_cell(u, LineNetwork.RISER, c):
					on_port = true
					break
			if on_port:
				continue
			var best: Vector2i = Vector2i.ZERO
			var best_d: int = 1 << 30
			for c: Vector2i in foot:  # floor-major, x ascending: ties go to the lowest floor, then the left end
				if lines.has_cell(u, LineNetwork.BRANCH, c):
					var d: int = mini(c.x - p.cell.x, x1 - c.x)
					if d < best_d:
						best_d = d
						best = c
			if best_d == 1 << 30:
				continue
			var to_x: int = p.cell.x if best.x - p.cell.x <= x1 - best.x else x1
			for x: int in range(mini(best.x, to_x), maxi(best.x, to_x) + 1):
				if lines.add_cell(u, LineNetwork.BRANCH, Vector2i(x, best.y)):
					added += 1
	return added


## Queues a basement floor for `basement_floor_built` when it has no structure yet.
func _note_basement(floor_index: int) -> void:
	if floor_index >= 0 or _pending_basements.has(floor_index):
		return
	for c: Vector2i in _structures:
		if c.y == floor_index:
			return
	_pending_basements.append(floor_index)


func _flush_basements() -> void:
	var pending: Array[int] = _pending_basements.duplicate()
	_pending_basements.clear()
	for f: int in pending:
		basement_floor_built.emit(f)


func _new_entry() -> Dictionary:
	var structs: Array[Vector2i] = []
	var uids: Array[int] = []
	var converted: Array[Vector2i] = []
	return {"structs": structs, "uids": uids, "spent": 0, "before": [], "converted": converted,
			"moved": []}


func _apply_place(def_id: String, cell: Vector2i, entry: Dictionary) -> void:
	var def: FacilityDef = catalog.get_def(def_id)
	if def.is_utility_shaft():
		_apply_utility_segment(def, cell, entry)
		return
	if def.is_shaft():
		_apply_shaft_segment(def, cell, entry)
		return
	if def.is_structure() and def.floors == "sky" and _structures.get(cell, "") == SLAB_ID:
		var slab: int = catalog.get_def(SLAB_ID).cost
		_spend(def.cost)
		_refund(slab)
		entry["spent"] = int(entry["spent"]) + def.cost - slab
		_structures[cell] = def_id
		(entry["converted"] as Array[Vector2i]).append(cell)
		return
	if def.stackable:  # stairs: merge with any same-column neighbour into one taller stack
		var bot: int = footprint_bottom(def, cell)
		_apply_stack(def, cell.x, bot, bot + def.floors_tall - 1, entry)
		return
	var price: int = cost_at(def, cell.y)
	_spend(price)
	entry["spent"] = int(entry["spent"]) + price
	if def.is_structure():
		_note_basement(cell.y)
		_structures[cell] = def_id
		(entry["structs"] as Array[Vector2i]).append(cell)
		return
	var p := Placement.new()
	p.uid = _next_uid
	_next_uid += 1
	p.def_id = def_id
	p.cell = Vector2i(cell.x, footprint_bottom(def, cell))
	p.width = def.width
	p.floors_tall = def.floors_tall
	p.variant = _choose_variant(p)
	_insert_placement(p)
	(entry["uids"] as Array[int]).append(p.uid)
	if def.id == "sky_garden":
		_enable_garden_stops(p)


## Switches the garden's extra express stop on (the default) in every express shaft that passes its base floor.
func _enable_garden_stops(garden: Placement) -> void:
	for s: Placement in placements():
		if s.config.is_empty() or garden.cell.y < s.cell.y or garden.cell.y > s.cell.y + s.floors_tall - 1:
			continue
		var fs: FacilitySim = FacilitySim.from_def(catalog.get_def(s.def_id))
		if not fs.stop_floor_kind.has(EndgameConfig.GARDEN_STOP_KIND):
			continue
		var stops: Array = s.config.get("stops", [])
		if not stops.has(garden.cell.y):
			stops.append(garden.cell.y)
			stops.sort()
			s.config["stops"] = stops


## Variant for a new placement: deterministic in (def id, cell), avoiding the variants of the same
## facility directly below and above its footprint when another is available.
func _choose_variant(p: Placement) -> int:
	var n: int = variants.count(p.def_id)
	if n <= 1:
		return 0
	var avoid: Array[int] = []
	for x: int in range(p.cell.x, p.cell.x + p.width):
		for f: int in [p.cell.y - 1, p.cell.y + p.floors_tall]:
			var q: Placement = placement_at(Vector2i(x, f))
			if q != null and q.def_id == p.def_id and not avoid.has(q.variant):
				avoid.append(q.variant)
	return RoomVariants.pick(p.def_id, p.cell, n, avoid)


func _insert_placement(p: Placement) -> void:
	_placements[p.uid] = p
	_placements_dirty = true
	for x: int in range(p.cell.x, p.cell.x + p.width):
		for f: int in range(p.cell.y, p.cell.y + p.floors_tall):
			_owner[Vector2i(x, f)] = p.uid


## Same-column lift placements directly below and above `cell` ({"below": Placement|null, "above": ...}).
func _shaft_neighbors(def_id: String, cell: Vector2i) -> Dictionary:
	var out: Dictionary = {"below": null, "above": null}
	var lo: Placement = placement_at(Vector2i(cell.x, cell.y - 1))
	if lo != null and lo.def_id == def_id and lo.cell.x == cell.x:
		out["below"] = lo
	var hi: Placement = placement_at(Vector2i(cell.x, cell.y + 1))
	if hi != null and hi.def_id == def_id and hi.cell.x == cell.x:
		out["above"] = hi
	return out


func _shaft_floors(p: Variant) -> int:
	return 0 if p == null else (p as Placement).floors_tall


func _snapshot(entry: Dictionary, p: Placement) -> void:
	if (entry["uids"] as Array[int]).has(p.uid):
		return  # created inside this entry: reverting removes it
	for s: Dictionary in entry["before"] as Array:
		if int(s["uid"]) == p.uid:
			return
	(entry["before"] as Array).append({"uid": p.uid, "def_id": p.def_id, "cell": p.cell, "width": p.width,
			"floors_tall": p.floors_tall, "variant": p.variant, "config": p.config.duplicate(true)})


## One Utility Shaft segment (ADR-0001): priced per floor, merged with same-column neighbours into one
## placement. No cars, stops or config: `config` stays empty so `shaft()` / `shaft_at()` and every lift
## consumer ignore it.
func _apply_utility_segment(def: FacilityDef, cell: Vector2i, entry: Dictionary) -> void:
	var nb: Dictionary = _shaft_neighbors(def.id, cell)
	var below: Placement = nb["below"] as Placement
	var above: Placement = nb["above"] as Placement
	var spent: int = cost_at(def, cell.y)
	_spend(spent)
	_note_basement(cell.y)
	entry["spent"] = int(entry["spent"]) + spent
	if below == null and above == null:
		var p := Placement.new()
		p.uid = _next_uid
		_next_uid += 1
		p.def_id = def.id
		p.cell = cell
		p.width = def.width
		p.floors_tall = 1
		_insert_placement(p)
		(entry["uids"] as Array[int]).append(p.uid)
		return
	var target: Placement = below if below != null else above
	_snapshot(entry, target)
	var floors: int = target.floors_tall + 1
	if above != null and below != null:
		_snapshot(entry, above)
		floors += above.floors_tall
		_remove_placement(above)
	if below == null:
		target.cell = cell
	target.floors_tall = floors
	_insert_placement(target)


func _apply_shaft_segment(def: FacilityDef, cell: Vector2i, entry: Dictionary) -> void:
	var fs: FacilitySim = FacilitySim.from_def(def)
	var below: Placement = _shaft_neighbors(def.id, cell)["below"] as Placement
	var above: Placement = _shaft_neighbors(def.id, cell)["above"] as Placement
	var spent: int = cost_at(def, cell.y)
	_spend(spent)
	_note_basement(cell.y)
	if below == null and above == null:
		_spend(fs.car_cost)
		spent += fs.car_cost
		var p := Placement.new()
		p.uid = _next_uid
		_next_uid += 1
		p.def_id = def.id
		p.cell = cell
		p.width = def.width
		p.floors_tall = 1
		var st: Array[int] = [cell.y]
		p.config = {"cars": 1, "stops": st}
		_insert_placement(p)
		(entry["uids"] as Array[int]).append(p.uid)
		entry["spent"] = int(entry["spent"]) + spent
		return
	var target: Placement = below if below != null else above
	_snapshot(entry, target)
	var stops: Array[int] = []
	if below != null:
		stops.assign(below.config["stops"] as Array)
	stops.append(cell.y)
	var cars: int = int(target.config["cars"])
	var floors: int = target.floors_tall + 1
	if above != null:
		if below != null:
			_snapshot(entry, above)
			cars += int(above.config["cars"])
			floors += above.floors_tall
			if cars > fs.cars_max:
				_refund((cars - fs.cars_max) * fs.car_cost)
				spent -= (cars - fs.cars_max) * fs.car_cost
				cars = fs.cars_max
			_remove_placement(above)
		for f: int in above.config["stops"] as Array:
			stops.append(f)
	if below == null:
		target.cell = cell
	target.floors_tall = floors
	stops.sort()
	target.config["stops"] = stops
	target.config["cars"] = cars
	_insert_placement(target)
	entry["spent"] = int(entry["spent"]) + spent


## Undoes one entry: drops what it created, restores what it changed, refunds what it spent.
func _revert_entry(entry: Dictionary) -> void:
	for ln: Dictionary in entry.get("lines", []) as Array:
		lines.remove_cell(String(ln["u"]), String(ln["layer"]), ln["cell"] as Vector2i)
	for mv: Dictionary in entry.get("moved", []) as Array:
		var moved_pl: Placement = _placements.get(int(mv["uid"]), null) as Placement
		if moved_pl != null:
			_remove_placement(moved_pl)
			moved_pl.cell = mv["cell"] as Vector2i
			_insert_placement(moved_pl)
	for uid: int in entry["uids"]:
		var p: Placement = _placements.get(uid, null) as Placement
		if p != null:
			_remove_placement(p)
	for s: Dictionary in entry["before"] as Array:
		var cur: Placement = _placements.get(int(s["uid"]), null) as Placement
		if cur != null:
			_remove_placement(cur)
	for s: Dictionary in entry["before"] as Array:
		var q := Placement.new()
		q.uid = int(s["uid"])
		q.def_id = s["def_id"] as String
		q.cell = s["cell"] as Vector2i
		q.width = int(s["width"])
		q.floors_tall = int(s["floors_tall"])
		q.variant = int(s.get("variant", 0))
		q.config = (s["config"] as Dictionary).duplicate(true)
		_insert_placement(q)
	for cell: Vector2i in entry["structs"]:
		_structures.erase(cell)
	for cell: Vector2i in entry["converted"]:
		_structures[cell] = SLAB_ID
	_refund(int(entry["spent"]))


func _remove_placement(p: Placement) -> void:
	for x: int in range(p.cell.x, p.cell.x + p.width):
		for f: int in range(p.cell.y, p.cell.y + p.floors_tall):
			_owner.erase(Vector2i(x, f))
	_placements.erase(p.uid)
	_placements_dirty = true


func _bulldoze_raw(cell: Vector2i) -> Result:
	var p: Placement = placement_at(cell)
	if p != null:
		var bd: FacilityDef = catalog.get_def(p.def_id)
		if bd != null and bd.is_utility_shaft():
			_bulldoze_utility_segment(p, cell.y)
		elif p.config.is_empty() and bd != null and bd.stackable:
			_bulldoze_stack_floor(p, cell.y)
		elif p.config.is_empty():
			_refund(refund_for_placement(p))
			_remove_placement(p)
		else:
			_bulldoze_segment(p, cell.y)
		return Result.OK
	var sid: String = structure_at(cell)
	if sid == "":
		return Result.NOTHING_THERE
	var above: Vector2i = Vector2i(cell.x, cell.y + 1) if cell.y >= 0 else Vector2i(cell.x, cell.y - 1)
	# The ground slab also carries the basement cell right under it (spec m7 3.1 support).
	if _structures.has(above) or _owner.has(cell) or (cell.y == 0 and _structures.has(Vector2i(cell.x, -1))):
		return Result.SUPPORTS_BUILDING
	_refund(catalog.refund_for(catalog.get_def(sid)))
	_structures.erase(cell)
	return Result.OK


# --- stackable facilities (stairs) -------------------------------------------------------

## Same-def placements in column `x` that overlap or touch floors [lo, hi] (they merge with a new piece there).
func _stack_members(def_id: String, x: int, lo: int, hi: int) -> Array[Placement]:
	var out: Array[Placement] = []
	for f: int in range(lo - 1, hi + 2):
		var uid: int = _owner.get(Vector2i(x, f), 0)
		if uid == 0:
			continue
		var p: Placement = _placements.get(uid, null) as Placement
		if p != null and p.def_id == def_id and p.cell.x == x and not out.has(p):
			out.append(p)
	return out


func _is_member(members: Array[Placement], uid: int) -> bool:
	for m: Placement in members:
		if m.uid == uid:
			return true
	return false


func _stack_covers(members: Array[Placement], f: int) -> bool:
	for m: Placement in members:
		if f >= m.cell.y and f < m.cell.y + m.floors_tall:
			return true
	return false


## Height rules of a merge: ALREADY_BUILT when [lo, hi] adds no floor, TOO_TALL past the def's stack max.
func _check_stack(def: FacilityDef, lo: int, hi: int, members: Array[Placement]) -> Result:
	var span_lo: int = lo
	var span_hi: int = hi
	var added: int = 0
	for f: int in range(lo, hi + 1):
		if not _stack_covers(members, f):
			added += 1
	for m: Placement in members:
		span_lo = mini(span_lo, m.cell.y)
		span_hi = maxi(span_hi, m.cell.y + m.floors_tall - 1)
	if span_hi - span_lo + 1 > def.stack_max():
		return Result.TOO_TALL
	if added == 0:
		return Result.ALREADY_BUILT
	return Result.OK


## Full validity of a stack span [lo, hi] in column `x` (tier, lot, floor rule, support, occupancy, height).
func _check_stack_span(def: FacilityDef, x: int, lo: int, hi: int, members: Array[Placement]) -> Result:
	if def.tier > tier:
		return Result.LOCKED
	if x < 0 or x + def.width > TowerGrid.LOT_CELLS or lo < lowest_build_floor() or hi > TowerGrid.MAX_FLOOR:
		return Result.OUT_OF_LOT
	if (def.floors == "above" and lo < 1) or (def.floors == "below" and hi > -1) or def.floors == "ground":
		return Result.WRONG_FLOOR
	if def.min_floor != FacilityDef.NO_MIN_FLOOR and lo < def.min_floor:
		return Result.WRONG_FLOOR
	for xx: int in range(x, x + def.width):
		for f: int in range(lo, hi + 1):
			if not _structures.has(Vector2i(xx, f)):
				return Result.NO_FLOOR
	for xx: int in range(x, x + def.width):
		for f: int in range(lo, hi + 1):
			var owner_uid: int = _owner.get(Vector2i(xx, f), 0)
			if owner_uid != 0 and not _is_member(members, owner_uid):
				return Result.OCCUPIED
	return _check_stack(def, lo, hi, members)


## Price of the floors of [lo, hi] not yet covered by `members`: each costs `cost_at(def, floor) / floors_tall`.
## A fresh default-height piece therefore costs exactly `def.cost`.
func _stack_cost(def: FacilityDef, lo: int, hi: int, members: Array[Placement]) -> int:
	var total: float = 0.0
	for f: int in range(lo, hi + 1):
		if not _stack_covers(members, f):
			total += float(cost_at(def, f)) / float(maxi(def.floors_tall, 1))
	return roundi(total)


## Builds floors [lo, hi] of a stackable column into `entry`: one new placement, or the merge of every touching
## same-column placement into the lowest-uid one (the others are removed; revert restores them from `before`).
func _apply_stack(def: FacilityDef, x: int, lo: int, hi: int, entry: Dictionary) -> void:
	var members: Array[Placement] = _stack_members(def.id, x, lo, hi)
	var price: int = _stack_cost(def, lo, hi, members)
	_spend(price)
	entry["spent"] = int(entry["spent"]) + price
	for f: int in range(lo, hi + 1):
		_note_basement(f)
	if members.is_empty():
		var p := Placement.new()
		p.uid = _next_uid
		_next_uid += 1
		p.def_id = def.id
		p.cell = Vector2i(x, lo)
		p.width = def.width
		p.floors_tall = hi - lo + 1
		p.variant = _choose_variant(p)
		_insert_placement(p)
		(entry["uids"] as Array[int]).append(p.uid)
		return
	var target: Placement = members[0]
	var span_lo: int = lo
	var span_hi: int = hi
	for m: Placement in members:
		if m.uid < target.uid:
			target = m
		span_lo = mini(span_lo, m.cell.y)
		span_hi = maxi(span_hi, m.cell.y + m.floors_tall - 1)
	for m: Placement in members:
		_snapshot(entry, m)
		_remove_placement(m)
	target.cell = Vector2i(x, span_lo)
	target.floors_tall = span_hi - span_lo + 1
	_insert_placement(target)


## Removes floor `f` of stackable placement `p`; the rest splits into a lower and an upper piece (the upper gets
## a new uid). A leftover single floor connects nothing, so it is removed too. Refunds the removed floors.
func _bulldoze_stack_floor(p: Placement, f: int) -> void:
	var def: FacilityDef = catalog.get_def(p.def_id)
	var lo: int = p.cell.y
	var hi: int = lo + p.floors_tall - 1
	var ranges: Array[Vector2i] = []
	if f > lo:
		ranges.append(Vector2i(lo, f - 1))
	if f < hi:
		ranges.append(Vector2i(f + 1, hi))
	var removed: int = 1
	var keep: Array[Vector2i] = []
	for r: Vector2i in ranges:
		if r.y - r.x + 1 >= 2:
			keep.append(r)
		else:
			removed += 1
	_refund(floori(float(def.cost) * float(removed) / float(maxi(def.floors_tall, 1)) * catalog.refund_ratio))
	_remove_placement(p)
	for i: int in range(keep.size()):
		var q: Placement = p
		if i == 1:
			q = Placement.new()
			q.uid = _next_uid
			_next_uid += 1
			q.def_id = p.def_id
			q.width = p.width
			q.variant = p.variant
		q.cell = Vector2i(p.cell.x, keep[i].x)
		q.floors_tall = keep[i].y - keep[i].x + 1
		_insert_placement(q)


# --- lift shafts -----------------------------------------------------------------------

## Price of a shaft: floors * cost per floor + cars * car cost.
func shaft_cost(def: FacilityDef, floors: int, cars: int) -> int:
	return floors * def.cost + cars * FacilitySim.from_def(def).car_cost


## Money returned when a placement is bulldozed (shafts include their cars).
func refund_for_placement(p: Placement) -> int:
	var def: FacilityDef = catalog.get_def(p.def_id)
	if def != null and def.is_utility_shaft():
		return floori(shaft_cost(def, p.floors_tall, 0) * catalog.refund_ratio)
	if def != null and def.is_shaft():
		return floori(shaft_cost(def, p.floors_tall, int(p.config.get("cars", 1))) * catalog.refund_ratio)
	return catalog.refund_for(def)


## Quarterly upkeep of a shaft placement (0 for other facilities).
func shaft_upkeep(p: Placement) -> int:
	var def: FacilityDef = catalog.get_def(p.def_id)
	if def == null or not def.is_shaft():
		return 0
	var fs: FacilitySim = FacilitySim.from_def(def)
	return p.floors_tall * fs.upkeep_per_floor_per_quarter \
			+ int(p.config.get("cars", 1)) * fs.upkeep_per_car_per_quarter


## Shaft placement by uid, or null when it is not a shaft.
func shaft(uid: int) -> Placement:
	var p: Placement = _placements.get(uid, null) as Placement
	if p == null or p.config.is_empty():
		return null
	return p


## Copy of a shaft's config ({} when not a shaft).
func shaft_config(uid: int) -> Dictionary:
	var p: Placement = shaft(uid)
	return {} if p == null else p.config.duplicate(true)


## Sets the car count (cars_min..cars_max). Adding charges `car_cost` per car (NO_FUNDS if short);
## removing refunds `refund_ratio` of it at once (the simulation retires the car after its riders alight).
func set_shaft_cars(uid: int, cars: int) -> Result:
	var p: Placement = shaft(uid)
	if p == null:
		return Result.NOTHING_THERE
	var fs: FacilitySim = FacilitySim.from_def(catalog.get_def(p.def_id))
	if cars < fs.cars_min or cars > fs.cars_max:
		return Result.INVALID_VALUE
	var old: int = int(p.config["cars"])
	if cars == old:
		return Result.OK
	if cars > old:
		if funds < (cars - old) * fs.car_cost:
			return Result.NO_FUNDS
		_spend((cars - old) * fs.car_cost)
	else:
		_refund(floori((old - cars) * fs.car_cost * catalog.refund_ratio))
	p.config["cars"] = cars
	_config_changed()
	funds_changed.emit(funds)
	return Result.OK


## True when floor `f` may be a stop of shaft placement `p`: every cell of the segment on that floor holds one
## of the shaft type's `stop_floor_kind` structures (always true for types without one; spec 3.2).
func stop_floor_valid(p: Placement, f: int) -> bool:
	var fs: FacilitySim = FacilitySim.from_def(catalog.get_def(p.def_id))
	if fs.stop_floor_kind.is_empty():
		return true
	if fs.stop_floor_kind.has(EndgameConfig.GARDEN_STOP_KIND) and garden_base_at(f) != null:
		return true  # extra optional stop at a Sky Garden base floor (spec m7 3.3)
	for x: int in range(p.cell.x, p.cell.x + p.width):
		if not fs.stop_floor_kind.has(structure_at(Vector2i(x, f))):
			return false
	return true


## Sets the stop floors (absolute floor numbers inside the shaft; lowest and highest are always added).
func set_shaft_stops(uid: int, stops: Array[int]) -> Result:
	var p: Placement = shaft(uid)
	if p == null:
		return Result.NOTHING_THERE
	if stops.is_empty():
		return Result.INVALID_VALUE
	var lo: int = p.cell.y
	var hi: int = p.cell.y + p.floors_tall - 1
	var seen: Dictionary = {lo: true, hi: true}
	for f: int in stops:
		if f < lo or f > hi or not stop_floor_valid(p, f):
			return Result.INVALID_VALUE
		seen[f] = true
	var out: Array[int] = []
	for f2: Variant in seen.keys():
		out.append(int(f2))
	out.sort()
	p.config["stops"] = out
	_config_changed()
	return Result.OK


## Sets how long doors stay open after the last boarder, in game seconds. Pace inactive: 0-60 s, multiples of 5.
## Pace active: depart_pace_min_s..depart_pace_max_s (an override below the boarding time closes the doors
## before the first rider boards); prefer set_shaft_depart_wait_screen.
func set_shaft_depart_wait(uid: int, seconds: int) -> Result:
	var p: Placement = shaft(uid)
	if p == null:
		return Result.NOTHING_THERE
	if depart_pace_g > 0.0:
		if seconds < depart_pace_min_s or seconds > depart_pace_max_s:
			return Result.INVALID_VALUE
	elif seconds < 0 or seconds > SHAFT_DEPART_MAX_S or seconds % SHAFT_DEPART_STEP_S != 0:
		return Result.INVALID_VALUE
	p.config["depart_wait_s"] = seconds
	_config_changed()
	return Result.OK


## Pace-active override in SCREEN seconds (multiples of 0.1, up to 2 s); stored as game s = round(screen * G).
## Without an active pace (depart_pace_g == 0) it is INVALID_VALUE: use set_shaft_depart_wait.
func set_shaft_depart_wait_screen(uid: int, screen_s: float) -> Result:
	if depart_pace_g <= 0.0:
		return Result.INVALID_VALUE
	var steps: float = screen_s / DEPART_PACE_STEP_S
	if absf(steps - roundf(steps)) > 0.001:
		return Result.INVALID_VALUE
	return set_shaft_depart_wait(uid, roundi(screen_s * depart_pace_g))


## Smallest legal pace-active override in screen seconds (0.1 s steps), 0 when the pace is inactive.
func depart_pace_min_screen_s() -> float:
	if depart_pace_g <= 0.0:
		return 0.0
	return roundf(float(depart_pace_min_s) / depart_pace_g / DEPART_PACE_STEP_S) * DEPART_PACE_STEP_S  # min_s is already on the grid


## Overrides the mode of one time block ("normal", "up_peak", "down_peak").
func set_shaft_mode(uid: int, block_id: String, mode: String) -> Result:
	var p: Placement = shaft(uid)
	if p == null:
		return Result.NOTHING_THERE
	if not LiftConfig.MODES.has(mode) or block_id == "" \
			or (not lift_block_ids.is_empty() and not lift_block_ids.has(block_id)):
		return Result.INVALID_VALUE
	var modes: Dictionary = p.config.get("modes", {}) as Dictionary
	modes[block_id] = mode
	p.config["modes"] = modes
	_config_changed()
	return Result.OK


## True when `def` is a sky structure that may replace the slab cell `cell`.
func _is_convertible(def: FacilityDef, cell: Vector2i) -> bool:
	return def.floors == "sky" and _structures.get(cell, "") == SLAB_ID


## Money a structure cell really costs: converting a slab cell refunds the slab in full.
func _net_cost(def: FacilityDef, cell: Vector2i) -> int:
	return def.cost - (catalog.get_def(SLAB_ID).cost if _is_convertible(def, cell) else 0)


func _config_changed() -> void:
	_undo_stack.clear()
	version += 1
	changed.emit()


## Removes the lift segment on floor `f` of shaft `p`; a middle segment splits the shaft in two (the upper
## part gets a new uid; cars are shared out, an odd or lone car stays low, and a split of a one-car shaft
## gives the upper part a free car). Removing the last segment refunds the cars as well.
func _bulldoze_segment(p: Placement, f: int) -> void:
	var def: FacilityDef = catalog.get_def(p.def_id)
	var lo: int = p.cell.y
	var hi: int = lo + p.floors_tall - 1
	if lo == hi:
		_refund(refund_for_placement(p))
		_remove_placement(p)
		return
	_refund(floori(def.cost * catalog.refund_ratio))
	var cars: int = int(p.config["cars"])
	var base: Dictionary = p.config.duplicate(true)
	var ranges: Array[Vector2i] = []
	if f > lo:
		ranges.append(Vector2i(lo, f - 1))
	if f < hi:
		ranges.append(Vector2i(f + 1, hi))
	_remove_placement(p)
	for i: int in range(ranges.size()):
		var q: Placement = p
		if i == 1:
			q = Placement.new()
			q.uid = _next_uid
			_next_uid += 1
			q.def_id = p.def_id
			q.width = p.width
		q.cell = Vector2i(p.cell.x, ranges[i].x)
		q.floors_tall = ranges[i].y - ranges[i].x + 1
		var cfg: Dictionary = base.duplicate(true)
		var n: int = cars
		if ranges.size() == 2:
			n = (cars + 1) / 2 if i == 0 else maxi(1, cars / 2)
		cfg["cars"] = n
		var stops: Array[int] = []
		for s: int in base["stops"] as Array:
			if s >= ranges[i].x and s <= ranges[i].y:
				stops.append(s)
		if not stops.has(ranges[i].x):
			stops.append(ranges[i].x)
		if not stops.has(ranges[i].y):
			stops.append(ranges[i].y)
		stops.sort()
		cfg["stops"] = stops
		q.config = cfg
		_insert_placement(q)


## Removes the Utility Shaft segment on floor `f`; a middle segment splits the run in two. Refunds one floor.
func _bulldoze_utility_segment(p: Placement, f: int) -> void:
	var def: FacilityDef = catalog.get_def(p.def_id)
	var lo: int = p.cell.y
	var hi: int = lo + p.floors_tall - 1
	_refund(floori(def.cost * catalog.refund_ratio))
	_remove_placement(p)
	if lo == hi:
		return
	var ranges: Array[Vector2i] = []
	if f > lo:
		ranges.append(Vector2i(lo, f - 1))
	if f < hi:
		ranges.append(Vector2i(f + 1, hi))
	for i: int in range(ranges.size()):
		var q: Placement = p
		if i == 1:
			q = Placement.new()
			q.uid = _next_uid
			_next_uid += 1
			q.def_id = p.def_id
			q.width = p.width
		q.cell = Vector2i(p.cell.x, ranges[i].x)
		q.floors_tall = ranges[i].y - ranges[i].x + 1
		_insert_placement(q)


## Shaft placement covering a cell, or null.
func shaft_at(cell: Vector2i) -> Placement:
	var p: Placement = placement_at(cell)
	return null if p == null or p.config.is_empty() else p
