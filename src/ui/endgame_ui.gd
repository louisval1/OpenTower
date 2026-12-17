class_name EndgameUi
extends RefCounted
## Pure rule and formatting helpers for the M7 Build UI (spec m7-endgame sections 3.1-3.3 and 11 B1):
## which cards a basement selection offers, the anchored ghost and its "needs floor above" reason, the
## Transit Hub and Sky Garden card rows, lift-editor stop labels and the Tier IV/V lock text.
## No nodes and no state: every function takes plain values so it unit-tests without a scene.

## Alpha of the dim layer drawn over everything below street level (no sky shows there).
const BASEMENT_DIM_ALPHA: float = 0.38
## Reason shown on a basement ghost whose support floor above is missing.
const NEEDS_FLOOR_ABOVE: String = "Needs floor above"


## True when the build bar offers `def` for the floor in focus: `below` items need a basement floor
## (`focus_floor < 0`); every other item is always offered.
static func offers_item(def: FacilityDef, focus_floor: int) -> bool:
	if def == null:
		return false
	if def.floors == "below":
		return focus_floor < 0
	return true


## Lock text for an item above the tower tier: "Tier IV" or "Tier V"; "" when unlocked.
static func tier_lock_text(item_tier: int, tower_tier: int) -> String:
	if item_tier > tower_tier:
		return HudFormat.tier_badge(item_tier)
	return ""


## Ghost rect anchor: (bottom cell, height). A `below` facility is anchored at its TOP floor `hover.y` and
## extends down, so its drawn rect starts at `hover.y - floors_tall + 1`; others start at the hover floor.
static func ghost_bottom(def: FacilityDef, anchor_floor: int) -> int:
	if def.floors == "below" and not def.is_structure() and not def.is_shaft():
		return anchor_floor - def.floors_tall + 1
	return anchor_floor


## Player-facing reason for a refused ghost. A basement facility refused for missing support (NO_FLOOR or
## NO_SUPPORT) reads "Needs floor above"; everything else keeps TowerModel's own text.
static func ghost_reason(def: FacilityDef, result: int) -> String:
	if def != null and def.floors == "below" \
			and (result == TowerModel.Result.NO_FLOOR or result == TowerModel.Result.NO_SUPPORT):
		return TranslationServer.translate(NEEDS_FLOOR_ABOVE)
	return TowerModel.result_text(result as TowerModel.Result)


## Rect (world) of the dim layer for a visible world rect: everything from street level (y = 0) down.
## Rect2() when the view shows no underground.
static func basement_dim_rect(vis: Rect2) -> Rect2:
	if vis.end.y <= 0.0:
		return Rect2()
	return Rect2(vis.position.x, 0.0, vis.size.x, vis.end.y)


## "Floors -1 to -3" for a basement facility of `tall` floors anchored at top floor `top`.
static func basement_extent_text(top: int, tall: int) -> String:
	if tall <= 1:
		return "Floor %d" % top
	return "Floors %d to %d" % [top, top - tall + 1]


## Percent text of a 0..1 share: "35%".
static func percent_text(share: float) -> String:
	return "%d%%" % roundi(clampf(share, 0.0, 1.0) * 100.0)


## Rows {label, value, ok} for the Transit Hub card. `hubs` placed, `reached_hubs` served from the street,
## `share` = EndgameConfig.hub_share(reached_hubs), `throughput` hub arrivals per minute.
static func hub_rows(hubs: int, reached_hubs: int, max_hubs: int, share: float, throughput: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var reach_ok: bool = hubs > 0 and reached_hubs >= hubs
	var reach: String
	if hubs <= 0:
		reach = "Not built yet"
	elif reached_hubs >= hubs:
		reach = "Reached (%d of %d)" % [reached_hubs, hubs]
	else:
		reach = "Cannot be reached (%d of %d)" % [reached_hubs, hubs]
	rows.append({"label": "Reach", "value": reach, "ok": reach_ok})
	rows.append({"label": "Hubs", "value": "%d of %d" % [hubs, max_hubs], "ok": hubs < max_hubs or hubs == 0})
	rows.append({"label": "Arrival share", "value": percent_text(share), "ok": share > 0.0})
	rows.append({"label": "Throughput", "value": "%d per minute per hub" % throughput, "ok": true})
	rows.append({"label": "Position", "value": "Top floor must be -1", "ok": true})
	return rows


## Rows for the Sky Garden card. `min_floor` is the floor rule (50), `hover_floor` the base floor in focus
## (or INT_MIN when none), `has_stop` whether an express shaft stops at the placed garden (null = no garden).
static func garden_rows(min_floor: int, hover_floor: int, has_stop: Variant) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var floor_ok: bool = hover_floor != -2147483648 and hover_floor >= min_floor
	rows.append({"label": "Floor rule", "value": "Base floor %d or higher" % min_floor,
		"ok": floor_ok if hover_floor != -2147483648 else true})
	var stop_text: String = "Place an Express Lift stop on its base floor"
	var stop_ok: bool = false
	if has_stop is bool:
		stop_ok = has_stop as bool
		stop_text = "Express stop on" if stop_ok else "Express stop off (switch it on in the lift editor)"
	rows.append({"label": "Express stop", "value": stop_text, "ok": stop_ok})
	return rows


## Neighbour hint line from a matrix row {group id -> strength}: "Likes: bistro, cinema" / "Dislikes: ...".
## `names` maps group id -> display name (ids are title-cased when missing). Positive strengths are likes.
static func neighbour_hints(row: Dictionary, names: Dictionary = {}) -> Dictionary:
	var likes: Array[String] = []
	var dislikes: Array[String] = []
	var ids: Array = row.keys()
	ids.sort()
	for id: Variant in ids:
		var label: String = str(names.get(id, str(id).replace("_", " ").capitalize()))
		if int(row[id]) > 0:
			likes.append(label)
		elif int(row[id]) < 0:
			dislikes.append(label)
	return {"likes": likes, "dislikes": dislikes}


## Label of a lift-editor stop checkbox: the floor with its kind, e.g. "-1 (basement)", "50 (garden)".
## `garden_base` marks a Sky Garden base floor, `transit` a basement transit stop.
static func stop_label(f: int, garden_base: bool, transit: bool) -> String:
	if garden_base:
		return "%d (garden)" % f
	if transit:
		return "%d (transit)" % f
	if f < 0:
		return "%d (basement)" % f
	return str(f)


## Extent line for a shaft: "Serves floors -2 to 40 (2 below ground)"; plain range when none is below.
static func shaft_extent_text(lo: int, hi: int) -> String:
	if lo < 0:
		return "Serves floors %d to %d (%d below ground)" % [lo, hi, -lo]
	return "Serves floors %d to %d" % [lo, hi]
