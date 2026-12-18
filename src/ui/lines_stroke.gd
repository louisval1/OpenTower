class_name LinesStroke
extends RefCounted
## Pure logic of one Lines-tool stroke (mouse): press cell, drag, axis lock, snapped cells, validity and the cost tag.
## Implements: design/utilities/04-ux.md s2.2 (gesture), s2.4 (ghost and validity); docs/architecture/adr-0001 P5.
## No node access: BuildController feeds it cells and screen positions, tests feed it numbers.

enum Axis { NONE, VERTICAL, HORIZONTAL }

## Screen px the pointer must travel from the press before the stroke picks an axis (04-ux 2.2).
const LOCK_PX: float = 16.0
const UTILITIES: Array[String] = ["power", "water"]
const POWER_COLOR := Color(0.96, 0.68, 0.14)
const WATER_COLOR := Color(0.25, 0.58, 0.92)

var utility: String = "power"
var start: Vector2i = Vector2i.ZERO
var end: Vector2i = Vector2i.ZERO
var screen_start: Vector2 = Vector2.ZERO
var axis: int = Axis.NONE


## Player-facing utility name.
static func label_of(u: String) -> String:
	return u.capitalize()


## Utility colour (power amber, water blue).
static func color_of(u: String) -> Color:
	return WATER_COLOR if u == "water" else POWER_COLOR


## Pattern cue for colour-blind players: power is drawn solid, water dashed.
static func is_dashed(u: String) -> bool:
	return u == "water"


## Fractions (0..1) along one cell of the dash pattern segments: one full segment (solid) or two dashes.
static func segments(dashed: bool) -> Array[Vector2]:
	if dashed:
		return [Vector2(0.06, 0.46), Vector2(0.54, 0.94)]
	return [Vector2(0.0, 1.0)]


## Axis picked by a screen drag `delta` from the press: NONE under `lock_px`, else the dominant axis (a tie is
## horizontal). Re-evaluated on every move, so crossing back re-decides.
static func axis_of(delta: Vector2, lock_px: float = LOCK_PX) -> int:
	if delta.length() < lock_px:
		return Axis.NONE
	return Axis.VERTICAL if absf(delta.y) > absf(delta.x) else Axis.HORIZONTAL


## Layer a stroke on `ax` builds: vertical = riser, anything else = branch.
static func layer_of(ax: int) -> String:
	return LineNetwork.RISER if ax == Axis.VERTICAL else LineNetwork.BRANCH


## Cells of a stroke from `from` toward `to` locked to `ax`, snapped, inclusive, start first. NONE gives the start cell.
static func cells_of(from: Vector2i, to: Vector2i, ax: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if ax == Axis.VERTICAL:
		var step: int = 1 if to.y >= from.y else -1
		for y: int in range(from.y, to.y + step, step):
			out.append(Vector2i(from.x, y))
	elif ax == Axis.HORIZONTAL:
		var stepx: int = 1 if to.x >= from.x else -1
		for x: int in range(from.x, to.x + stepx, stepx):
			out.append(Vector2i(x, from.y))
	else:
		out.append(from)
	return out


## Starts a stroke on `cell` pressed at screen position `screen`.
func begin(u: String, cell: Vector2i, screen: Vector2) -> void:
	utility = u
	start = cell
	end = cell
	screen_start = screen
	axis = Axis.NONE


## Moves the stroke end to `cell` (pointer at `screen`) and re-decides the axis.
func update(cell: Vector2i, screen: Vector2) -> void:
	end = cell
	axis = axis_of(screen - screen_start)


## Layer this stroke builds.
func layer() -> String:
	return layer_of(axis)


## Snapped cells of the stroke.
func cells() -> Array[Vector2i]:
	return cells_of(start, end, axis)


## Judges `cells` of `layer` for `utility` against the model without changing it. Cells already drawn are neutral
## (skipped, free). Cost is checked cumulatively against funds, matching how add_line_cells spends.
## Returns {ok: Array[Vector2i] (buildable, in order), bad: Dictionary (cell -> true), cost: int, valid: bool,
## reason: String (first refusal, "" when none), text: String (cost tag, no reason)}.
static func evaluate(model: TowerModel, u: String, lyr: String, cells: Array[Vector2i]) -> Dictionary:
	var price: int = model.lines.cost_of(u, lyr)
	var left: int = model.funds
	var ok: Array[Vector2i] = []
	var bad: Dictionary = {}
	var first: int = TowerModel.Result.OK
	var wanted: int = 0  # price of cells that are structurally fine, to size the shortfall
	for c: Vector2i in cells:
		var r: int = model.check_line(u, lyr, c)
		if r == TowerModel.Result.ALREADY_BUILT:
			continue
		if r == TowerModel.Result.OK or r == TowerModel.Result.NO_FUNDS:
			wanted += price
			if price > left:
				r = TowerModel.Result.NO_FUNDS
			elif r == TowerModel.Result.OK:
				left -= price
				ok.append(c)
				continue
		bad[c] = true
		if first == TowerModel.Result.OK:
			first = r
	var cost: int = ok.size() * price
	var reason: String = ""
	if first != TowerModel.Result.OK:
		reason = reason_text(first, lyr, wanted - model.funds)
	elif ok.is_empty():
		reason = "Already built here"
	return {"ok": ok, "bad": bad, "cost": cost, "valid": not ok.is_empty(), "reason": reason,
		"text": cost_text(u, lyr, ok.size(), cost)}


## Plain reason for a refused cell (TowerModel.Result). `shortfall` is the money missing for NO_FUNDS.
static func reason_text(r: int, lyr: String, shortfall: int = 0) -> String:
	match r:
		TowerModel.Result.NO_FLOOR: return "No floor here"
		TowerModel.Result.WRONG_FLOOR:
			return "Risers only go in a utility shaft column" if lyr == LineNetwork.RISER else "Can't build on this floor"
		TowerModel.Result.NO_FUNDS: return "Not enough funds: need %s more" % money(maxi(shortfall, 1))
		TowerModel.Result.ALREADY_BUILT: return "Already built here"
		TowerModel.Result.UNKNOWN_ITEM: return "Unknown utility"
	return TowerModel.result_text(r)


## Cost tag: "Power riser, 4 floors, $800" or "Water branch, 6 cells, $180".
static func cost_text(u: String, lyr: String, count: int, cost: int) -> String:
	var unit: String = "floor" if lyr == LineNetwork.RISER else "cell"
	return "%s %s, %d %s%s, %s" % [label_of(u), lyr, count, unit, "" if count == 1 else "s", money(cost)]


## "$1,250" style money.
static func money(v: int) -> String:
	var s: String = str(absi(v))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return "%s$%s%s" % ["-" if v < 0 else "", s, out]


## Touch finger-offset rule (04-ux 2.3): the point whose cell the stroke uses is `offset_px` above the contact, so the
## fat finger never hides the end cell.
static func offset_pos(screen: Vector2, offset_px: float) -> Vector2:
	return screen - Vector2(0.0, offset_px)


## Confirm-bar info for an `evaluate` result, same shape as BuildController.pending_info:
## {valid, reason (only when nothing can be built), cost, count (cells that would be built)}.
static func pending_info_of(ev: Dictionary) -> Dictionary:
	var valid: bool = bool(ev.get("valid", false))
	var ok: Array = ev.get("ok", [])
	return {"valid": valid, "reason": "" if valid else String(ev.get("reason", "")),
		"cost": int(ev.get("cost", 0)), "count": ok.size()}


## Touch hit radius (screen px) for a port socket or open line end (design/utilities/12 s1, touch).
const SNAP_RADIUS_PX: float = 48.0


## Nearest of `candidates` (port or open-end cells) whose centre lies within `radius_px` screen px of `world_pos`
## (world units; the radius is divided by `zoom` to get world units). Returns the cell, or NO_SNAP
## when none is in reach. Ties go to the earlier candidate.
static func snap_to_port(candidates: Array[Vector2i], world_pos: Vector2, radius_px: float = SNAP_RADIUS_PX, zoom: float = 1.0) -> Vector2i:
	var reach: float = radius_px / maxf(zoom, 0.001)
	var best: Vector2i = NO_SNAP
	var best_d: float = reach
	for c: Vector2i in candidates:
		var d: float = (TowerGrid.cell_to_world(c) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5).distance_to(world_pos)
		if d <= best_d:
			if best == NO_SNAP or d < best_d:
				best = c
				best_d = d
	return best


## Sentinel returned by snap_to_port when nothing is in reach.
const NO_SNAP := Vector2i(-2147483648, -2147483648)
