class_name Complaints
extends RefCounted
## Why a facility's tenants are not content: maps a facility's cause counters to complaint kinds
## (assets/data/complaints.json). Pure: no sim access, so it is unit-testable with a bare FacilityState.
## Stress weighting matches HudFormat.cause_scores. Feature: Tower report "why not content".

const DEFAULT_PATH: String = "res://assets/data/complaints.json"
const GENERAL: String = "general"

var min_share: float = 0.25  ## A stress cause must hold this share of all stress points.
var min_points: float = 3.0  ## ... and at least this many points.
var min_turned_ratio: float = 0.15  ## Snack/visit shortfall share that counts as a complaint.
var kinds: Dictionary = {}  ## kind -> {severity:int, headline:String, want:String}


static func load_default() -> Complaints:
	return load_from_file(DEFAULT_PATH)


static func load_from_file(path: String) -> Complaints:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("Complaints: cannot read %s" % path)
		return Complaints.new()
	return from_dict(parsed as Dictionary)


static func from_dict(d: Dictionary) -> Complaints:
	var c := Complaints.new()
	c.min_share = float(d.get("min_share", c.min_share))
	c.min_points = float(d.get("min_points", c.min_points))
	c.min_turned_ratio = float(d.get("min_turned_ratio", c.min_turned_ratio))
	var ks: Variant = d.get("kinds", {})
	if ks is Dictionary:
		for k: Variant in (ks as Dictionary):
			var row: Variant = (ks as Dictionary)[k]
			if row is Dictionary:
				c.kinds[String(k)] = {"severity": int((row as Dictionary).get("severity", 1)),
						"headline": String((row as Dictionary).get("headline", String(k))),
						"want": String((row as Dictionary).get("want", ""))}
	return c


## Severity of a kind (1 when unknown).
func severity(kind: String) -> int:
	return int((kinds.get(kind, {}) as Dictionary).get("severity", 1))


## Player-facing headline ("" for an unknown kind).
func headline(kind: String) -> String:
	return String((kinds.get(kind, {}) as Dictionary).get("headline", ""))


## What the tenants are looking for ("" for an unknown kind).
func want(kind: String) -> String:
	return String((kinds.get(kind, {}) as Dictionary).get("want", ""))


const _ALIASES: Dictionary = {"turned_away": "meals", "long_waits": "lift", "dirty_unservable": "clean",
		"failed_checkin": "clean"}


## Utilities stage B: an old kind whose need is in shortage becomes need.<id>.<short|critical|exposed>; a need
## state with no old kind adds its key. Old kinds stay for non-need causes. `need_states`: need -> state.
func _alias_needs(found: Dictionary, need_states: Dictionary) -> void:
	for old: String in _ALIASES:
		var need: String = _ALIASES[old]
		if found.has(old) and need_states.has(need):
			var strength: float = float(found[old])
			found.erase(old)
			found["need.%s.%s" % [need, need_states[need]]] = strength
	for need: String in need_states:
		var key: String = "need.%s.%s" % [need, need_states[need]]
		if kinds.has(key) and not found.has(key) and need_states[need] != "exposed":
			found[key] = 1.0


## Complaint kinds for one facility state, strongest first (severity, then strength, then name).
## `reachable`: public route from the lobby. Flags say what the facility is (snack bar, visit facility,
## hotel room, tenant facility). Counters come from last_causes when it is non-empty, else causes().
## Old saves lack the newer counter keys: those read as 0. Does not check the grade; the caller does.
func kinds_for(fs: FacilityState, reachable: bool, snack: bool, visit: bool, hotel: bool, tenants: bool,
		cfg: SimConfig, need_states: Dictionary = {}) -> Array[String]:
	var c: Dictionary = fs.last_causes if not fs.last_causes.is_empty() else fs.causes()
	var found: Dictionary = {}  # kind -> strength
	var pts_wait: float = cfg.wait_rate * float(c.get("wait_minutes", 0.0))
	var pts_long: float = float(c.get("long_stress", 0.0))
	var pts_crowd: float = float(c.get("crowd_stress", 0.0))
	var pts_fail: float = cfg.unreachable_stress * float(c.get("failed_trips", 0))
	var total: float = pts_wait + pts_long + pts_crowd + pts_fail
	var stress: Dictionary = {"long_waits": pts_wait, "long_trips": pts_long, "crowding": pts_crowd,
			"failed_trips": pts_fail}
	for k: String in stress:
		var pts: float = float(stress[k])
		if pts >= min_points and total > 0.0 and pts / total >= min_share:
			found[k] = pts
	var no_route: bool = not reachable and (tenants or hotel or visit or snack)
	if no_route:
		found["no_route"] = INF
		found.erase("failed_trips")
	if snack:
		var served: int = int(c.get("served", 0))
		var turned: int = int(c.get("turned_away", 0))
		if turned > 0 and float(turned) / float(served + turned) >= min_turned_ratio:
			found["turned_away"] = float(turned)
	if visit:
		var vs: int = int(c.get("visits_served", 0))
		var lost: int = int(c.get("visits_lost", 0))
		var gave: int = int(c.get("visits_gave_up", 0))
		var all: int = vs + lost + gave
		if lost > 0 and float(lost) / float(all) >= min_turned_ratio:
			found["visits_lost"] = float(lost)
		if gave > 0 and float(gave) / float(all) >= min_turned_ratio:
			found["visits_gave_up"] = float(gave)
	if hotel:
		var fc: int = int(c.get("failed_checkins", 0)) + int(c.get("lost_nights", 0))
		if fc > 0:
			found["failed_checkin"] = float(fc)
		if fs.room == FacilityState.Room.DIRTY and fs.unservable:
			found["dirty_unservable"] = 1.0
	# A route exists but the vacant facility has not filled yet (a vacancy flag from before the route).
	if tenants and not fs.occupied and fs.vacancy == FacilityState.Vacancy.UNREACHABLE and reachable:
		found["vacant_unreached"] = 1.0
	if float(c.get("no_power_minutes", 0.0)) > 0.0 or (fs.vacancy == FacilityState.Vacancy.NO_UTILITY and fs.vacant_missing != "water"):
		found["no_power"] = maxf(float(c.get("no_power_minutes", 0.0)), 1.0)
	if float(c.get("no_water_minutes", 0.0)) > 0.0 or (fs.vacancy == FacilityState.Vacancy.NO_UTILITY and fs.vacant_missing == "water"):
		found["no_water"] = maxf(float(c.get("no_water_minutes", 0.0)), 1.0)
	_alias_needs(found, need_states)
	if found.is_empty():
		found[GENERAL] = 0.0
	var out: Array[String] = []
	for k: String in found:
		out.append(k)
	out.sort_custom(func(a: String, b: String) -> bool:
		var sa: int = severity(a)
		var sb: int = severity(b)
		if sa != sb:
			return sa > sb
		var xa: float = float(found[a])
		var xb: float = float(found[b])
		if xa != xb:
			return xa > xb
		return a < b)
	return out
