class_name RoomVariants
extends RefCounted
## Room sprite variants per facility id, loaded from assets/data/room_variants.json, plus the
## deterministic pick used when a facility is placed.
##
## Implements design/art-bible.md section 7 (variant picked once at placement, seeded from the
## placement and cell, never the same variant on adjacent floors) and AR-005 (sprite names).
## Pure data and maths: no randomness, no drawing, no scene access.

const SPRITE_DIR := "res://assets/sprites/glossy/rooms/"

var _names: Dictionary = {}  ## def id -> Array[String] sprite basenames (variant order)
var _dirty: Dictionary = {}  ## def id -> String infix of the dirty twin ("dirty"); absent = no dirty art
var _tiles: Dictionary = {}  ## structure id -> {"sprite": String, "width_px": int}
var _size_suffix: Dictionary = {}  ## def id -> "WxH": one image over the whole footprint (cinema, escalator)
var _anim: Dictionary = {}  ## def id -> {"fps": float, "frames": Array[String]}
var _sky: Dictionary = {}  ## sky lobby art: tiles, tile_px, endcaps, endcap_px


## Loads from a JSON file; returns an empty set (no variants, every pick 0) and logs on failure.
static func load_from_file(path: String) -> RoomVariants:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("RoomVariants: cannot read %s" % path)
		return RoomVariants.new()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("RoomVariants: invalid JSON in %s" % path)
		return RoomVariants.new()
	return from_dict(parsed as Dictionary)


## Builds from a parsed dictionary ({"variants": {id: [names]}, "tiles": {id: {sprite, width_px}}}).
static func from_dict(d: Dictionary) -> RoomVariants:
	var rv := RoomVariants.new()
	var vs: Dictionary = d.get("variants", {}) as Dictionary
	for id: Variant in vs:
		var list: Array[String] = []
		for n: Variant in vs[id] as Array:
			list.append(str(n))
		rv._names[str(id)] = list
	var ds: Dictionary = d.get("dirty_infix", {}) as Dictionary
	for id: Variant in ds:
		rv._dirty[str(id)] = str(ds[id])
	var sz: Dictionary = d.get("size_suffix", {}) as Dictionary
	for id: Variant in sz:
		rv._size_suffix[str(id)] = str(sz[id])
	var an: Dictionary = d.get("animation", {}) as Dictionary
	for id: Variant in an:
		var a: Dictionary = an[id] as Dictionary
		var frames: Array[String] = []
		for n: Variant in a.get("frames", []) as Array:
			frames.append(str(n))
		rv._anim[str(id)] = {"fps": float(a.get("fps", 6.0)), "frames": frames}
	var sk: Dictionary = d.get("sky_lobby", {}) as Dictionary
	if not sk.is_empty():
		var tl: Array[String] = []
		for n: Variant in sk.get("tiles", []) as Array:
			tl.append(str(n))
		var ec: Array[String] = []
		for n: Variant in sk.get("endcaps", []) as Array:
			ec.append(str(n))
		rv._sky = {"tiles": tl, "tile_px": int(sk.get("tile_px", 0)), "endcaps": ec, "endcap_px": int(sk.get("endcap_px", 0))}
	var ts: Dictionary = d.get("tiles", {}) as Dictionary
	for id: Variant in ts:
		var t: Dictionary = ts[id] as Dictionary
		rv._tiles[str(id)] = {"sprite": str(t.get("sprite", "")), "width_px": int(t.get("width_px", 0))}
	return rv


## Number of variants for a facility id (0 = none listed).
func count(def_id: String) -> int:
	return (_names.get(def_id, []) as Array).size()


## Sprite basename of a variant ("" when out of range or unlisted).
func sprite_name(def_id: String, variant: int) -> String:
	var list: Array = _names.get(def_id, []) as Array
	if variant < 0 or variant >= list.size():
		return ""
	return list[variant] as String


## res:// path of a variant sprite for a footprint `width_px` wide ("" when unlisted). Facilities with a
## size suffix (cinema "1920x512") use it instead of the width: env_cinema_l3p1_1920x512.png.
func sprite_path(def_id: String, variant: int, width_px: int) -> String:
	var n: String = sprite_name(def_id, variant)
	if n == "":
		return ""
	if _size_suffix.has(def_id):
		return "%s%s_%s.png" % [SPRITE_DIR, n, _size_suffix[def_id]]
	return "%s%s_%d.png" % [SPRITE_DIR, n, width_px]


## True when the facility's art is one image over its whole footprint (multi-floor cinema, escalator)
## instead of one image repeated per floor.
func is_whole_footprint(def_id: String) -> bool:
	return _size_suffix.has(def_id)


## Number of animation frames for a facility (0 = not animated).
func anim_frame_count(def_id: String) -> int:
	return ((_anim.get(def_id, {}) as Dictionary).get("frames", []) as Array).size()


## Animation speed in frames per second (0 when not animated).
func anim_fps(def_id: String) -> float:
	return float((_anim.get(def_id, {}) as Dictionary).get("fps", 0.0))


## res:// path of animation frame `frame` ("" when out of range or not animated).
func anim_frame_path(def_id: String, frame: int) -> String:
	var frames: Array = (_anim.get(def_id, {}) as Dictionary).get("frames", []) as Array
	if frame < 0 or frame >= frames.size():
		return ""
	return "%s%s_%s.png" % [SPRITE_DIR, frames[frame], _size_suffix.get(def_id, "")]


## Frame index at `time_sec` for `frame_count` frames looping at `fps`. 0 for no frames or no speed.
static func anim_frame(time_sec: float, fps: float, frame_count: int) -> int:
	if frame_count <= 0 or fps <= 0.0:
		return 0
	return posmod(floori(time_sec * fps), frame_count)


## Number of sky lobby art variants (0 = none listed).
func sky_variant_count() -> int:
	return (_sky.get("tiles", []) as Array).size()


## Sky lobby tile path for a variant ("" when out of range / not listed).
func sky_tile_path(variant: int) -> String:
	var l: Array = _sky.get("tiles", []) as Array
	if variant < 0 or variant >= l.size():
		return ""
	return "%s%s_%d.png" % [SPRITE_DIR, l[variant], int(_sky["tile_px"])]


## Sky lobby endcap path for a variant ("" when out of range / not listed).
func sky_endcap_path(variant: int) -> String:
	var l: Array = _sky.get("endcaps", []) as Array
	if variant < 0 or variant >= l.size():
		return ""
	return "%s%s_%d.png" % [SPRITE_DIR, l[variant], int(_sky["endcap_px"])]


## Width of one sky lobby tile / endcap in cells (0 when not listed).
func sky_tile_cells() -> int:
	return int(_sky.get("tile_px", 0)) / TowerGrid.CELL_W


func sky_endcap_cells() -> int:
	return int(_sky.get("endcap_px", 0)) / TowerGrid.CELL_W


## Sky lobby variant for the run starting at cell `run_start_x` on floor `f`: deterministic, 0..count-1.
static func sky_variant(f: int, run_start_x: int, variant_count: int) -> int:
	if variant_count <= 1:
		return 0
	return placement_hash("sky_lobby", Vector2i(run_start_x, f)) % variant_count


## Splits the sky lobby run of cells xa..xb-1 into draw segments: a left endcap, tiles (the last one
## clipped) anchored at the run start after the cap, and a right endcap. Each segment is
## {"kind": "endcap_l" | "tile" | "endcap_r", "x": first cell, "n": cells}.
## Runs shorter than two endcaps get tiles only.
static func sky_segments(xa: int, xb: int, tile_cells: int, cap_cells: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var run_len: int = xb - xa
	if run_len <= 0 or tile_cells <= 0:
		return out
	var cap: int = cap_cells if (cap_cells > 0 and run_len >= cap_cells * 2) else 0
	if cap > 0:
		out.append({"kind": "endcap_l", "x": xa, "n": cap})
	var x: int = xa + cap
	var end: int = xb - cap
	while x < end:
		var n: int = mini(tile_cells, end - x)
		out.append({"kind": "tile", "x": x, "n": n})
		x += n
	if cap > 0:
		out.append({"kind": "endcap_r", "x": xb - cap, "n": cap})
	return out


## True when the facility has a dirty twin sprite set (hotel rooms).
func has_dirty(def_id: String) -> bool:
	return _dirty.get(def_id, "") != ""


## res:// path of the dirty twin of a variant ("" when the facility has none or the variant is unlisted).
## Convention: <basename>_<infix>_<widthpx>.png, e.g. env_hotel_single_l1p1_dirty_256.png.
func dirty_sprite_path(def_id: String, variant: int, width_px: int) -> String:
	var n: String = sprite_name(def_id, variant)
	if n == "" or not has_dirty(def_id):
		return ""
	return "%s%s_%s_%d.png" % [SPRITE_DIR, n, _dirty[def_id], width_px]


## Tiled strip sprite for a structure id ("lobby", "floor"): {"path": String, "width_px": int}, or {}.
func tile_info(structure_id: String) -> Dictionary:
	if not _tiles.has(structure_id):
		return {}
	var t: Dictionary = _tiles[structure_id] as Dictionary
	if (t["sprite"] as String) == "" or int(t["width_px"]) <= 0:
		return {}
	return {"path": "%s%s_%d.png" % [SPRITE_DIR, t["sprite"], int(t["width_px"])], "width_px": int(t["width_px"])}


## Stable hash of (def id, cell). Independent of the engine RNG and of String.hash().
static func placement_hash(def_id: String, cell: Vector2i) -> int:
	var h: int = SimHash.mix32(0x0F7A11)
	for i: int in def_id.length():
		h = SimHash.combine(h, def_id.unicode_at(i))
	h = SimHash.combine(h, cell.x)
	h = SimHash.combine(h, cell.y)
	return h


## Variant index for a new placement: deterministic in (def id, cell), skipping the variants in
## `avoid` (those of the same facility on the floors directly below and above) when another is left.
## Returns 0 when `variant_count` <= 1.
static func pick(def_id: String, cell: Vector2i, variant_count: int, avoid: Array[int]) -> int:
	if variant_count <= 1:
		return 0
	var allowed: Array[int] = []
	for v: int in variant_count:
		if not avoid.has(v):
			allowed.append(v)
	if allowed.is_empty():
		for v: int in variant_count:
			allowed.append(v)
	return allowed[placement_hash(def_id, cell) % allowed.size()]
