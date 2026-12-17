class_name NeighbourModel
extends RefCounted
## Neighbour matrix, FN1 weights and FN2 formulas (spec m5 3.8), loaded from assets/data/neighbours.json.
## Pure: the Simulation owns the per-placement cache.

const DEFAULT_PATH: String = "res://assets/data/neighbours.json"

var active_from_tier: int = 3
var dislike_cap: float = 3.0
var like_cap: float = 2.0
var nuisance_rate: float = 0.015
var like_rate: float = 0.008
var rent_dislike_step: float = 0.04
var rent_like_step: float = 0.03
var rent_mult_min: float = 0.88
var rent_mult_max: float = 1.06
var visit_like_step: float = 0.08
var visit_dislike_step: float = 0.10
var visit_mult_min: float = 0.70
var visit_mult_max: float = 1.16
var exposure_cap_min: int = 480
var same_near_gap: int = 12
var same_near_w: float = 1.0
var same_far_gap: int = 30
var same_far_w: float = 0.5
var adjacent_overlap_w: float = 0.75
var adjacent_near_gap: int = 12
var adjacent_near_w: float = 0.35
var two_floors_overlap_w: float = 0.25
var groups: Dictionary = {}  ## def id -> group id (overrides the facility's own group)
var matrix: Dictionary = {}  ## owner group -> {neighbour group -> int strength}


static func load_default() -> NeighbourModel:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULT_PATH))
	if not (parsed is Dictionary):
		push_error("NeighbourModel: cannot read %s" % DEFAULT_PATH)
		return NeighbourModel.new()
	return from_dict(parsed as Dictionary)


static func from_dict(d: Dictionary) -> NeighbourModel:
	var n := NeighbourModel.new()
	n.active_from_tier = int(d.get("active_from_tier", n.active_from_tier))
	n.dislike_cap = float(d.get("dislike_cap", n.dislike_cap))
	n.like_cap = float(d.get("like_cap", n.like_cap))
	n.nuisance_rate = float(d.get("nuisance_rate", n.nuisance_rate))
	n.like_rate = float(d.get("like_rate", n.like_rate))
	n.rent_dislike_step = float(d.get("rent_dislike_step", n.rent_dislike_step))
	n.rent_like_step = float(d.get("rent_like_step", n.rent_like_step))
	n.rent_mult_min = float(d.get("rent_mult_min", n.rent_mult_min))
	n.rent_mult_max = float(d.get("rent_mult_max", n.rent_mult_max))
	n.visit_like_step = float(d.get("visit_like_step", n.visit_like_step))
	n.visit_dislike_step = float(d.get("visit_dislike_step", n.visit_dislike_step))
	n.visit_mult_min = float(d.get("visit_mult_min", n.visit_mult_min))
	n.visit_mult_max = float(d.get("visit_mult_max", n.visit_mult_max))
	n.exposure_cap_min = int(d.get("exposure_cap_min", n.exposure_cap_min))
	var w: Dictionary = d.get("weights", {}) as Dictionary
	if w.has("same_floor_near"):
		n.same_near_gap = int((w["same_floor_near"] as Array)[0])
		n.same_near_w = float((w["same_floor_near"] as Array)[1])
	if w.has("same_floor_far"):
		n.same_far_gap = int((w["same_floor_far"] as Array)[0])
		n.same_far_w = float((w["same_floor_far"] as Array)[1])
	n.adjacent_overlap_w = float(w.get("adjacent_overlap", n.adjacent_overlap_w))
	if w.has("adjacent_near"):
		n.adjacent_near_gap = int((w["adjacent_near"] as Array)[0])
		n.adjacent_near_w = float((w["adjacent_near"] as Array)[1])
	n.two_floors_overlap_w = float(w.get("two_floors_overlap", n.two_floors_overlap_w))
	n.groups = (d.get("groups", {}) as Dictionary).duplicate()
	n.matrix = (d.get("matrix", {}) as Dictionary).duplicate(true)
	return n


## Neighbour group of a facility: the "groups" override, else its sim group, else its def id.
func group_of(def_id: String, sim_group: String) -> String:
	if groups.has(def_id):
		return str(groups[def_id])
	return sim_group if sim_group != "" else def_id


## Strength s_ij in -2..+2 (0 when the owner has no opinion).
func strength(owner_group: String, neighbour_group: String) -> int:
	return int((matrix.get(owner_group, {}) as Dictionary).get(neighbour_group, 0))


## FN1 weight of two footprints (x0, width, floor row range [f0, f1]). A tall facility uses the nearest floor row.
func weight(ax: int, aw: int, af0: int, af1: int, bx: int, bw: int, bf0: int, bf1: int) -> float:
	var row_dist: int = maxi(0, maxi(af0 - bf1, bf0 - af1))
	var gap: int = maxi(0, maxi(ax - (bx + bw), bx - (ax + aw)))
	var overlap: bool = ax < bx + bw and bx < ax + aw
	match row_dist:
		0:
			if gap <= same_near_gap:
				return same_near_w
			return same_far_w if gap <= same_far_gap else 0.0
		1:
			if overlap:
				return adjacent_overlap_w
			return adjacent_near_w if gap <= adjacent_near_gap else 0.0
		2:
			return two_floors_overlap_w if overlap else 0.0
	return 0.0


## FN2 stress per day for exposure minutes (capped).
func stress_day(d: float, l: float, exposure_min: int) -> float:
	return (nuisance_rate * d - like_rate * l) * float(mini(exposure_min, exposure_cap_min))


func rent_mult(d: float, l: float) -> float:
	return clampf(1.0 + rent_like_step * l - rent_dislike_step * d, rent_mult_min, rent_mult_max)


func visit_mult(d: float, l: float) -> float:
	return clampf(1.0 + visit_like_step * l - visit_dislike_step * d, visit_mult_min, visit_mult_max)
