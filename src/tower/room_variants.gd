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
var _anim: Dictionary = {}  ## def id -> {"fps": float, "frames": Array[String], "variant_frames": {variant int: Array[String]}}
var _sky: Dictionary = {}  ## sky lobby art: tiles, tile_px, endcaps, endcap_px
var _seats: Dictionary = {}  ## def id -> Array (per variant) of PackedFloat32Array chair centre x in px from the room left
var _seat_dirs: Dictionary = {}  ## def id -> Array (per variant) of PackedInt32Array, 1 = seat faces right, -1 = left
var _seat_kinds: Dictionary = {}  ## def id -> Array (per variant) of PackedStringArray furniture kind per chair, parallel to _seats
var _staff: Dictionary = {}  ## def id -> Array (per variant) of PackedFloat32Array clerk spot x in px from the room left
var _staff_dirs: Dictionary = {}  ## def id -> Array (per variant) of PackedInt32Array, 1 = clerk faces right, -1 = left
var _stand: Dictionary = {}  ## def id -> Array (per variant) of PackedFloat32Array standing-work spot x in px (rooms without chairs)
var stand_segment_min := 40.0  ## game minutes an occupant stays on one stand spot
var stand_travel_frac := 0.2  ## fraction of a segment spent walking to the next spot
var _browse: Dictionary = {}  ## def id -> Array (per variant) of PackedFloat32Array customer browse spot x in px from the room left
var _couch_floor: Dictionary = {}  ## room type -> y of the floor under the couch (AR-029)
var _room_floor_y := 224.0  ## room baseline y the people are placed on
var _seat_lift: Dictionary = {}  ## furniture kind -> px a seated figure is drawn above floor depth
var _beds: Dictionary = {}  ## def id -> PackedFloat32Array (per variant) bed centre x in px from the room left; < 0 = no floor bed
var _bed_lifts: Dictionary = {}  ## def id -> PackedFloat32Array (per variant) mattress top above the floor in px (loft beds are higher)
var _bed_dirs: Dictionary = {}  ## def id -> PackedInt32Array (per variant), head side: -1 left, 1 right
var _zones: Dictionary = {}  ## def id -> Array (per variant) of {bed, bed_facing, couch, couch_facing, kitchen, shower, sink} (home_zones)
var _zone_packs: Dictionary = {}  ## def id -> Array (per variant) of PackedFloat32Array [kitchen, shower, sink] (px, -1 absent)
var _sleep: Dictionary = {}  ## night window and bed placement: bed_minute, wake_minute, offset_minutes, bed_lift_px, bed_side_px
var _lobby_run: Dictionary = {}  ## ground lobby run art: tiles, tile_px, endcaps [left, right], endcap_px, entrance_tile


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
		var vframes: Dictionary = {}
		var vf: Dictionary = a.get("variant_frames", {}) as Dictionary
		for vk: Variant in vf:
			var vl: Array[String] = []
			for n: Variant in vf[vk] as Array:
				vl.append(str(n))
			vframes[int(str(vk))] = vl
		rv._anim[str(id)] = {"fps": float(a.get("fps", 6.0)), "frames": frames, "variant_frames": vframes}
	var st: Dictionary = d.get("seat_anchors", {}) as Dictionary
	for id: Variant in st:
		var per_variant: Array = []
		for lst: Variant in st[id] as Array:
			var xs := PackedFloat32Array()
			for v: Variant in lst as Array:
				xs.append(float(v))
			xs.sort()
			per_variant.append(xs)
		rv._seats[str(id)] = per_variant
	var sf: Dictionary = d.get("seat_facing", {}) as Dictionary
	for id: Variant in sf:
		var dirs_per_variant: Array = []
		for lst: Variant in sf[id] as Array:
			var dirs := PackedInt32Array()
			for v: Variant in lst as Array:
				dirs.append(-1 if int(v) < 0 else 1)
			dirs_per_variant.append(dirs)
		rv._seat_dirs[str(id)] = dirs_per_variant
	var kinds: Dictionary = d.get("seat_kind", {}) as Dictionary
	for id: Variant in kinds:
		var kinds_per_variant: Array = []
		for lst: Variant in kinds[id] as Array:
			var ks := PackedStringArray()
			for v: Variant in lst as Array:
				ks.append(str(v))
			kinds_per_variant.append(ks)
		rv._seat_kinds[str(id)] = kinds_per_variant
	rv._staff = _float_lists(d.get("staff_anchors", {}) as Dictionary)
	rv._browse = _float_lists(d.get("browse_spots", {}) as Dictionary)
	rv._stand = _float_lists(d.get("stand_spots", {}) as Dictionary)
	var sl: Dictionary = d.get("stand_life", {}) as Dictionary
	rv.stand_segment_min = maxf(float(sl.get("segment_min", rv.stand_segment_min)), 1.0)
	rv.stand_travel_frac = clampf(float(sl.get("travel_frac", rv.stand_travel_frac)), 0.01, 0.9)
	var stf: Dictionary = d.get("staff_facing", {}) as Dictionary
	for id: Variant in stf:
		var sd_per_variant: Array = []
		for lst: Variant in stf[id] as Array:
			var sd := PackedInt32Array()
			for v: Variant in lst as Array:
				sd.append(-1 if int(v) < 0 else 1)
			sd_per_variant.append(sd)
		rv._staff_dirs[str(id)] = sd_per_variant
	var cf: Dictionary = d.get("couch_floor", {}) as Dictionary
	rv._room_floor_y = float(cf.get("room_floor_y_px", 224.0))
	var cfy: Dictionary = cf.get("couch_floor_y_px", {}) as Dictionary
	for rt: Variant in cfy:
		rv._couch_floor[str(rt)] = float(cfy[rt])
	var lifts: Dictionary = d.get("seat_lift_px", {}) as Dictionary
	for kind: Variant in lifts:
		rv._seat_lift[str(kind)] = float(lifts[kind])
	var ba: Dictionary = d.get("bed_anchors", {}) as Dictionary
	for id: Variant in ba:
		var xs := PackedFloat32Array()
		for v: Variant in ba[id] as Array:
			xs.append(float(v))
		rv._beds[str(id)] = xs
	var bl: Dictionary = d.get("bed_lift", {}) as Dictionary
	for id: Variant in bl:
		var ls := PackedFloat32Array()
		for v: Variant in bl[id] as Array:
			ls.append(float(v))
		rv._bed_lifts[str(id)] = ls
	var bf: Dictionary = d.get("bed_facing", {}) as Dictionary
	for id: Variant in bf:
		var dirs := PackedInt32Array()
		for v: Variant in bf[id] as Array:
			dirs.append(-1 if int(v) < 0 else 1)
		rv._bed_dirs[str(id)] = dirs
	var hz: Dictionary = d.get("home_zones", {}) as Dictionary
	for id: Variant in hz:
		var zl: Array = []
		var pl: Array = []
		for z: Variant in hz[id] as Array:
			var zd := z as Dictionary
			var couch := PackedFloat32Array()
			for v: Variant in zd.get("couch", []) as Array:
				couch.append(float(v))
			var cdirs := PackedInt32Array()
			for v: Variant in zd.get("couch_facing", []) as Array:
				cdirs.append(-1 if int(v) < 0 else 1)
			zl.append({"bed": float(zd.get("bed", -1)), "bed_facing": -1 if int(zd.get("bed_facing", -1)) < 0 else 1,
					"couch": couch, "couch_facing": cdirs})
			pl.append(PackedFloat32Array([float(zd.get("kitchen", -1)), float(zd.get("shower", -1)), float(zd.get("sink", -1))]))
		rv._zones[str(id)] = zl
		rv._zone_packs[str(id)] = pl
	rv._sleep = (d.get("sleep", {}) as Dictionary).duplicate()
	var sk: Dictionary = d.get("sky_lobby", {}) as Dictionary
	if not sk.is_empty():
		var tl: Array[String] = []
		for n: Variant in sk.get("tiles", []) as Array:
			tl.append(str(n))
		var ec: Array[String] = []
		for n: Variant in sk.get("endcaps", []) as Array:
			ec.append(str(n))
		rv._sky = {"tiles": tl, "tile_px": int(sk.get("tile_px", 0)), "endcaps": ec, "endcap_px": int(sk.get("endcap_px", 0))}
	var lr: Dictionary = d.get("lobby_run", {}) as Dictionary
	if not lr.is_empty():
		var lt: Array[String] = []
		for n: Variant in lr.get("tiles", []) as Array:
			lt.append(str(n))
		var le: Array[String] = []
		for n: Variant in lr.get("endcaps", []) as Array:
			le.append(str(n))
		rv._lobby_run = {"tiles": lt, "tile_px": int(lr.get("tile_px", 0)), "endcaps": le,
				"endcap_px": int(lr.get("endcap_px", 0)), "entrance_tile": int(lr.get("entrance_tile", 0))}
	var ts: Dictionary = d.get("tiles", {}) as Dictionary
	for id: Variant in ts:
		var t: Dictionary = ts[id] as Dictionary
		rv._tiles[str(id)] = {"sprite": str(t.get("sprite", "")), "width_px": int(t.get("width_px", 0))}
	return rv


## Chair centre x offsets (px from the room's left edge, sorted) of a variant; empty when none are listed.
func seat_anchors(def_id: String, variant: int) -> PackedFloat32Array:
	var per_variant: Array = _seats.get(def_id, []) as Array
	if variant < 0 or variant >= per_variant.size():
		return PackedFloat32Array()
	return per_variant[variant] as PackedFloat32Array


## Bed centre x (px from the room's left edge) of a variant, or -1.0 when it has no floor bed (lofts count as none).
func bed_anchor(def_id: String, variant: int) -> float:
	var zl: Array = _zones.get(def_id, []) as Array
	if variant >= 0 and variant < zl.size():
		return float((zl[variant] as Dictionary)["bed"])
	var xs: PackedFloat32Array = _beds.get(def_id, PackedFloat32Array()) as PackedFloat32Array
	return xs[variant] if variant >= 0 and variant < xs.size() else -1.0


## Head side of a variant's bed: -1 head on the left, 1 on the right (default -1).
## Mattress top above the floor (px) for a variant's bed; falls back to the global sleep `bed_lift_px`.
func bed_lift(def_id: String, variant: int, fallback: float = 58.0) -> float:
	var ls: PackedFloat32Array = _bed_lifts.get(def_id, PackedFloat32Array()) as PackedFloat32Array
	if variant >= 0 and variant < ls.size():
		return ls[variant]
	return sleep_value("bed_lift_px", fallback)


func bed_head_dir(def_id: String, variant: int) -> int:
	var zl: Array = _zones.get(def_id, []) as Array
	if variant >= 0 and variant < zl.size():
		return int((zl[variant] as Dictionary)["bed_facing"])
	var ds: PackedInt32Array = _bed_dirs.get(def_id, PackedInt32Array()) as PackedInt32Array
	return ds[variant] if variant >= 0 and variant < ds.size() else -1


## Home zones of a variant as [kitchen, shower, sink] px from the room's left edge (-1 = absent); empty when the id has no
## home_zones table (legacy: the activity rules then ignore zones).
func zone_pack(def_id: String, variant: int) -> PackedFloat32Array:
	var pl: Array = _zone_packs.get(def_id, []) as Array
	return pl[variant] as PackedFloat32Array if variant >= 0 and variant < pl.size() else PackedFloat32Array()


## Couch seat x list of a variant (home_zones "couch"), falling back to `seat_anchors` when the id has no home_zones entry.
func zone_couch(def_id: String, variant: int) -> PackedFloat32Array:
	var zl: Array = _zones.get(def_id, []) as Array
	if variant >= 0 and variant < zl.size():
		return (zl[variant] as Dictionary)["couch"] as PackedFloat32Array
	return seat_anchors(def_id, variant)


## Facings (1 right, -1 left) parallel to `zone_couch`; empty when unlisted.
func zone_couch_facing(def_id: String, variant: int) -> PackedInt32Array:
	var zl: Array = _zones.get(def_id, []) as Array
	if variant >= 0 and variant < zl.size():
		return (zl[variant] as Dictionary)["couch_facing"] as PackedInt32Array
	return seat_facings(def_id, variant)


## Night-window setting `key` ("bed_minute", "wake_minute", "offset_minutes", "bed_lift_px", "bed_side_px"), or `fallback`.
func sleep_value(key: String, fallback: float) -> float:
	return float(_sleep.get(key, fallback))


## Facing (1 right, -1 left) of each chair of a variant, parallel to `seat_anchors`; empty when none are listed.
func seat_facings(def_id: String, variant: int) -> PackedInt32Array:
	var per_variant: Array = _seat_dirs.get(def_id, []) as Array
	if variant < 0 or variant >= per_variant.size():
		return PackedInt32Array()
	return per_variant[variant] as PackedInt32Array


## Clerk standing spots (px from the room left, behind the counter) of a variant; empty when none are listed.
func staff_anchors(def_id: String, variant: int) -> PackedFloat32Array:
	return _variant_floats(_staff, def_id, variant)


## Facing (1 right, -1 left) of each clerk spot, parallel to `staff_anchors`; empty when none are listed.
func staff_facings(def_id: String, variant: int) -> PackedInt32Array:
	var per_variant: Array = _staff_dirs.get(def_id, []) as Array
	if variant < 0 or variant >= per_variant.size():
		return PackedInt32Array()
	return per_variant[variant] as PackedInt32Array


## Customer browse spots (px from the room left) of a variant; empty when none are listed.
func browse_spots(def_id: String, variant: int) -> PackedFloat32Array:
	return _variant_floats(_browse, def_id, variant)


## Standing-work spots (px from the room left) of a chairless room variant (clinic, security, plant, recycling,
## cinema lobby); occupants stand at one and stroll to another. Empty when none are listed.
func stand_spots(def_id: String, variant: int) -> PackedFloat32Array:
	return _variant_floats(_stand, def_id, variant)


## Pure stand-and-stroll plan of occupant `uid` at game minute `minutes` over `spots` (px from the room left).
## Each segment (segment_min) the occupant is at one spot chosen by hash; the first travel_frac of the segment is a walk
## from the previous spot. Returns {x: px from room left, moving: bool, faces_left: bool}.
static func stand_plan(uid: int, minutes: float, spots: PackedFloat32Array, segment_min: float, travel_frac: float) -> Dictionary:
	var n := spots.size()
	if n == 0:
		return {"x": 0.0, "moving": false, "faces_left": false}
	var t := minutes / segment_min + _stand_hash(uid, 0, 7) * 8.0
	var k := floori(t)
	var f := t - float(k)
	var cur := floori(_stand_hash(uid, k, 1) * float(n)) % n
	var prev := floori(_stand_hash(uid, k - 1, 1) * float(n)) % n
	if n > 1 and prev != cur and f < travel_frac:
		var a := spots[prev]
		var b := spots[cur]
		return {"x": lerpf(a, b, f / travel_frac), "moving": true, "faces_left": b < a}
	return {"x": spots[cur], "moving": false, "faces_left": _stand_hash(uid, k, 2) < 0.5}


static func _stand_hash(uid: int, k: int, salt: int) -> float:
	var h := (absi(uid) * 2654435761 + (k & 0xFFFFFFFF) * 2246822519 + salt * 3266489917) & 0xFFFFFFFF
	h = ((h ^ (h >> 15)) * 2246822519) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 3266489917) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777216.0


static func _variant_floats(table: Dictionary, def_id: String, variant: int) -> PackedFloat32Array:
	var per_variant: Array = table.get(def_id, []) as Array
	if variant < 0 or variant >= per_variant.size():
		return PackedFloat32Array()
	return per_variant[variant] as PackedFloat32Array


static func _float_lists(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: Variant in src:
		var per_variant: Array = []
		for lst: Variant in src[id] as Array:
			var xs := PackedFloat32Array()
			for v: Variant in lst as Array:
				xs.append(float(v))
			per_variant.append(xs)
		out[str(id)] = per_variant
	return out


## Furniture kind of each chair of a variant, parallel to `seat_anchors`; empty when none are listed.
func seat_kinds(def_id: String, variant: int) -> PackedStringArray:
	var per_variant: Array = _seat_kinds.get(def_id, []) as Array
	if variant < 0 or variant >= per_variant.size():
		return PackedStringArray()
	return per_variant[variant] as PackedStringArray


## Px a figure seated on chair `index` is drawn above floor depth so its hips meet the furniture's seat.
## 0 when the variant lists no kind for that chair or the kind has no lift entry (`seat_lift_for_kind`).
func seat_lift(def_id: String, variant: int, index: int) -> float:
	var ks := seat_kinds(def_id, variant)
	if index < 0 or index >= ks.size():
		return 0.0
	return seat_lift_for_kind(ks[index])


## True when room type `def_id` has a couch floor entry, i.e. its residents may use the couch sheets (AR-029).
func has_couch_pose(def_id: String) -> bool:
	return _couch_floor.has(def_id)


## Px a couch-sheet figure is drawn above the room baseline so its feet meet the floor under the couch
## (room baseline y minus couch floor y); 0 when the room type has no entry.
func couch_lift(def_id: String) -> float:
	return maxf(0.0, _room_floor_y - float(_couch_floor[def_id])) if _couch_floor.has(def_id) else 0.0


## Lift (px) of a furniture kind; -1 when the kind is unknown (tests use this to catch typos).
func seat_lift_for_kind(kind: String) -> float:
	return float(_seat_lift.get(kind, -1.0))


## True when the person on chair `index` faces left. False (face right, or keep movement facing) when the
## room lists no facing or `index` is out of range; use `has_seat_facing` to tell those apart.
static func seat_faces_left(facings: PackedInt32Array, index: int) -> bool:
	return index >= 0 and index < facings.size() and facings[index] < 0


## True when `facings` gives a facing for chair `index` (the room has facing data and the chair exists).
static func has_seat_facing(facings: PackedInt32Array, index: int) -> bool:
	return index >= 0 and index < facings.size()


## Drawn x (cells) of a seated person: the chair `anchors[hash(uid) % size]` of a room whose left edge is
## cell `origin_cell_x` and which is `width_cells` wide. No anchors: `x` unchanged. Presentation only.
static func seat_x(x: float, origin_cell_x: int, width_cells: int, anchors: PackedFloat32Array, uid: int) -> float:
	if anchors.is_empty():
		return x
	var px: float = clampf(anchors[SimHash.mix32(uid) % anchors.size()], 0.0, float(width_cells * TowerGrid.CELL_W))
	return float(origin_cell_x) + px / float(TowerGrid.CELL_W)


## Anchor index for the `rank`-th seated person (ordered by uid) of a placement: a per-room base offset plus
## the rank, so up to `anchor_count` people take distinct chairs and only the overflow shares. 0 when no anchors.
static func seat_index(rank: int, placement_uid: int, anchor_count: int) -> int:
	if anchor_count <= 0:
		return 0
	return (SimHash.mix32(placement_uid) % anchor_count + maxi(rank, 0)) % anchor_count


## Drawn x (cells) of anchor `index` in a room at `origin_cell_x` that is `width_cells` wide.
static func seat_x_at(origin_cell_x: int, width_cells: int, anchors: PackedFloat32Array, index: int) -> float:
	var px: float = clampf(anchors[index % anchors.size()], 0.0, float(width_cells * TowerGrid.CELL_W))
	return float(origin_cell_x) + px / float(TowerGrid.CELL_W)


## Spacing (px) between neighbouring overflow people standing in a room (view-only; chairs are never shared).
const STAND_STEP_PX := 40.0


## Where the `rank`-th person (ordered by uid) of a placement is drawn. The first `anchors.size()` ranks sit on
## distinct chairs; further ranks stand at distinct x offsets fanned out around the room centre (0, +1, -1, +2, ...
## steps of STAND_STEP_PX), facing the room centre. No chair ever holds two people. Presentation only.
## Returns {standing: bool, x: float (cells), index: int (chair, -1 standing), faces_left: bool}.
static func seat_plan(rank: int, placement_uid: int, origin_cell_x: int, width_cells: int, anchors: PackedFloat32Array) -> Dictionary:
	var n: int = anchors.size()
	if n > 0 and rank < n:
		var idx: int = seat_index(rank, placement_uid, n)
		return {"standing": false, "x": seat_x_at(origin_cell_x, width_cells, anchors, idx), "index": idx, "faces_left": false}
	var slot: int = maxi(rank - n, 0)
	var off: int = (slot + 1) / 2 if slot % 2 == 1 else -(slot / 2)
	var half: float = float(width_cells) * 0.5
	var dx: float = clampf(float(off) * STAND_STEP_PX / float(TowerGrid.CELL_W), -half + 0.5, half - 0.5)
	return {"standing": true, "x": float(origin_cell_x) + half + dx, "index": -1, "faces_left": off > 0}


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


## res:// path of animation frame `frame` ("" when out of range or not animated). `variant` picks that
## variant's own frame set when the data lists one (animation.<id>.variant_frames), else the default set.
func anim_frame_path(def_id: String, frame: int, variant: int = 0) -> String:
	var a: Dictionary = _anim.get(def_id, {}) as Dictionary
	var frames: Array = a.get("frames", []) as Array
	var vf: Dictionary = a.get("variant_frames", {}) as Dictionary
	if vf.has(variant):
		frames = vf[variant] as Array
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


## True when the ground lobby run art is listed (tiles, tile width and both endcaps).
func lobby_run_listed() -> bool:
	return (_lobby_run.get("tiles", []) as Array).size() > 0 and int(_lobby_run.get("tile_px", 0)) > 0 \
			and (_lobby_run.get("endcaps", []) as Array).size() >= 2 and int(_lobby_run.get("endcap_px", 0)) > 0


## Number of distinct lobby run tiles (0 = none listed).
func lobby_run_tile_count() -> int:
	return (_lobby_run.get("tiles", []) as Array).size()


## Index of the grand entrance tile in the lobby run tile list.
func lobby_run_entrance_tile() -> int:
	return int(_lobby_run.get("entrance_tile", 0))


## Lobby run tile path ("" when out of range / not listed).
func lobby_run_tile_path(index: int) -> String:
	var l: Array = _lobby_run.get("tiles", []) as Array
	if index < 0 or index >= l.size():
		return ""
	return "%s%s_%d.png" % [SPRITE_DIR, l[index], int(_lobby_run["tile_px"])]


## Lobby run endcap path: `right` false = left cap, true = right cap (a different image, not a mirror).
func lobby_run_endcap_path(right: bool) -> String:
	var l: Array = _lobby_run.get("endcaps", []) as Array
	var i: int = 1 if right else 0
	if i >= l.size():
		return ""
	return "%s%s_%d.png" % [SPRITE_DIR, l[i], int(_lobby_run["endcap_px"])]


## Width of one lobby run tile in cells (0 when not listed).
func lobby_run_tile_cells() -> int:
	return int(_lobby_run.get("tile_px", 0)) / TowerGrid.CELL_W


## Width of one lobby run endcap in cells (0 when not listed).
func lobby_run_endcap_cells() -> int:
	return int(_lobby_run.get("endcap_px", 0)) / TowerGrid.CELL_W


## Tile index per slot for a lobby run of `slots` tiles: deterministic in `seed_value`, never the same tile
## twice in a row, and (when `slots` >= 5 and `entrance` is a valid index) the entrance tile exactly once, at
## slot slots/2 so it sits near the middle. With fewer slots the entrance is left out.
static func lobby_tile_order(slots: int, seed_value: int, tile_count: int = 8, entrance: int = 0) -> Array[int]:
	var out: Array[int] = []
	if slots <= 0 or tile_count <= 0:
		return out
	var has_entrance: bool = entrance >= 0 and entrance < tile_count and tile_count > 1
	var centre: int = slots / 2 if (slots >= 5 and has_entrance) else -1
	var h: int = SimHash.mix32(seed_value)
	for i: int in slots:
		h = SimHash.combine(h, i)
		var prev: int = out[i - 1] if i > 0 else -1
		if i == centre:
			out.append(entrance)
			continue
		var pool: Array[int] = []
		for t: int in tile_count:
			if t != prev and not (has_entrance and t == entrance):
				pool.append(t)
		if pool.is_empty():  # tiny tile sets: only avoid the repeat
			for t: int in tile_count:
				if t != prev:
					pool.append(t)
		out.append(pool[h % pool.size()] if not pool.is_empty() else 0)
	return out


## Seed for the lobby run starting at cell `run_start_x` on floor `f`.
static func lobby_run_seed(f: int, run_start_x: int) -> int:
	return placement_hash("lobby_run", Vector2i(run_start_x, f))


## Draw segments for a lobby run of cells xa..xb-1: sky_segments layout, each tile segment also carrying
## "tile" (index into the lobby run tile list; -1 for endcaps). Anchored to the run start and floor.
static func lobby_run_segments(xa: int, xb: int, f: int, tile_cells: int, cap_cells: int, tile_count: int, entrance: int) -> Array[Dictionary]:
	var segs: Array[Dictionary] = sky_segments(xa, xb, tile_cells, cap_cells)
	var slots: int = 0
	for seg: Dictionary in segs:
		if seg["kind"] == "tile":
			slots += 1
	var order: Array[int] = lobby_tile_order(slots, lobby_run_seed(f, xa), tile_count, entrance)
	var k: int = 0
	for seg: Dictionary in segs:
		if seg["kind"] == "tile":
			seg["tile"] = order[k]
			k += 1
		else:
			seg["tile"] = -1
	return segs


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
