class_name SupplyDemand
extends RefCounted
## Utilities Stage B backbone: per (facility, need) daily demanded/served counters, fill, smoothed
## fill, shortage streak, grace-and-ramp scale, shortage score U and the derived Shortage Report.
## Spec: design/quick-specs/utilities-b-supply-demand.md (s2 formulas, s4 severity and row).
## Pure logic: config injected, no RNG, no singletons. Counting only; effects are wired elsewhere.

const MEALS: String = "meals"
const LIFT: String = "lift"
const CLEAN: String = "clean"
const _UNITS: Dictionary = {"meals": "meals", "lift": "lift trips", "clean": "rooms"}
const _FIX: Dictionary = {"meals": "snack_bar", "lift": "lift", "clean": "cleaning_crew"}

## One need of one facility.
class Rec extends RefCounted:
	var demanded: int = 0
	var served: int = 0
	var unreach: int = 0
	var fill_s: float = 1.0
	var c: int = 0
	var last_demanded: int = 0  ## Previous day's counters (report amounts).
	var last_served: int = 0
	var last_unreach: int = 0
	var last_fill: float = 1.0
	var day: int = 0  ## Day of the last update.

	func to_dict() -> Dictionary:
		return {"d": demanded, "s": served, "u": unreach, "fs": fill_s, "c": c, "ld": last_demanded,
				"ls": last_served, "lu": last_unreach, "lf": last_fill, "day": day}

	static func from_dict(d: Dictionary) -> Rec:
		var r := Rec.new()
		r.demanded = int(d.get("d", 0))
		r.served = int(d.get("s", 0))
		r.unreach = int(d.get("u", 0))
		r.fill_s = float(d.get("fs", 1.0))
		r.c = int(d.get("c", 0))
		r.last_demanded = int(d.get("ld", 0))
		r.last_served = int(d.get("ls", 0))
		r.last_unreach = int(d.get("lu", 0))
		r.last_fill = float(d.get("lf", 1.0))
		r.day = int(d.get("day", 0))
		return r

var cfg: SupplyDemandConfig
var _recs: Dictionary = {}  ## uid -> {kind: String, needs: {need -> Rec}}


func _init(p_cfg: SupplyDemandConfig) -> void:
	cfg = p_cfg


func is_empty() -> bool:
	return _recs.is_empty()


func _rec(uid: int, kind: String, need: String) -> Rec:
	var entry: Dictionary = _recs.get(uid, {}) as Dictionary
	if entry.is_empty():
		entry = {"kind": kind, "needs": {}}
		_recs[uid] = entry
	entry["kind"] = kind
	var needs: Dictionary = entry["needs"]
	if not needs.has(need):
		needs[need] = Rec.new()
	return needs[need] as Rec


## The record or null (read access, creates nothing).
func record(uid: int, need: String) -> Rec:
	var entry: Dictionary = _recs.get(uid, {}) as Dictionary
	if entry.is_empty():
		return null
	return (entry["needs"] as Dictionary).get(need, null) as Rec


## Evidence and test helper: sets one need's stored state directly (fill_s, streak c, previous-day
## counters, last_fill and day) so a report can be staged without simulating weeks. Not used by the sim.
func seed_state(uid: int, kind: String, need: String, fill_s: float, c: int, demanded: int, served: int,
		unreach: int = 0, last_fill: float = -1.0, day: int = 6) -> void:
	var r: Rec = _rec(uid, kind, need)
	r.fill_s = fill_s
	r.c = c
	r.last_demanded = demanded
	r.last_served = served
	r.last_unreach = unreach
	r.last_fill = fill_s if last_fill < 0.0 else last_fill
	r.day = day


func kind_of(uid: int) -> String:
	return String((_recs.get(uid, {}) as Dictionary).get("kind", ""))


func count_demand(uid: int, kind: String, need: String, n: int = 1) -> void:
	_rec(uid, kind, need).demanded += n


func count_served(uid: int, kind: String, need: String, n: int = 1) -> void:
	_rec(uid, kind, need).served += n


## A lunch skipped because no snack bar is within reach: moved from demanded to unreach.
func reclassify_unreach(uid: int, kind: String, need: String = MEALS) -> void:
	var r: Rec = _rec(uid, kind, need)
	r.demanded = maxi(r.demanded - 1, 0)
	r.unreach += 1


## Daily fill: served/demanded, 1 below min_demand_per_day. Out-of-reach demand joins only when configured.
func daily_fill(r: Rec) -> float:
	var dem: int = r.demanded + (r.unreach if cfg.count_out_of_reach_in_effects else 0)
	if dem < cfg.min_demand_per_day or dem <= 0:
		return 1.0
	return clampf(float(r.served) / float(dem), 0.0, 1.0)


## Midnight update in ascending uid order, then counters reset. `meals_active` false (no snack bar built
## anywhere): the meals need is held at fill_s 1, c 0. `live` (uid -> true) drops removed facilities when given.
func daily_update(day: int, meals_active: bool, live: Dictionary = {}) -> void:
	var uids: Array = _recs.keys()
	uids.sort()
	for uid: int in uids:
		if not live.is_empty() and not live.has(uid):
			_recs.erase(uid)
			continue
		var needs: Dictionary = (_recs[uid] as Dictionary)["needs"]
		for need: String in SupplyDemandConfig.NEEDS:
			var r: Rec = needs.get(need, null) as Rec
			if r == null:
				continue
			r.last_demanded = r.demanded
			r.last_served = r.served
			r.last_unreach = r.unreach
			if need == MEALS and not meals_active:
				r.fill_s = 1.0
				r.c = 0
				r.last_fill = 1.0
			else:
				var f: float = daily_fill(r)
				r.last_fill = f
				r.fill_s = cfg.fill_alpha * f + (1.0 - cfg.fill_alpha) * r.fill_s
				r.c = r.c + 1 if r.fill_s < cfg.watch_fill else 0
			r.demanded = 0
			r.served = 0
			r.unreach = 0
			r.day = day


## Grace then ramp: 0 through need_grace_days, +1/ramp_days per day after, capped at 1.
func scale(r: Rec) -> float:
	return clampf(float(r.c - cfg.need_grace_days) / float(cfg.ramp_days), 0.0, 1.0)


## Shortage score U of one facility (0 when unknown). Lift counts only when lift_in_effects.
func shortage_u(uid: int, meals_active: bool = true) -> float:
	var entry: Dictionary = _recs.get(uid, {}) as Dictionary
	if entry.is_empty():
		return 0.0
	var kind: String = entry["kind"]
	var u: float = 0.0
	for need: String in (entry["needs"] as Dictionary):
		if need == LIFT and not cfg.lift_in_effects:
			continue
		if need == MEALS and not meals_active:
			continue
		var r: Rec = (entry["needs"] as Dictionary)[need] as Rec
		u += cfg.weight(kind, need) * (1.0 - r.fill_s) * scale(r)
	return u


## Shortage stress added to the facility evaluation average (spec s2): min(cap, stress_per_U * U).
func stress_add(u: float) -> float:
	return minf(cfg.shortage_stress_cap, cfg.stress_per_u * u)


## Service points removed before the blend (spec s2): svc_pen_per_U * U.
func svc_pen(u: float) -> float:
	return cfg.svc_pen_per_u * u


## Office rent factor of one day (spec s2); 1.0 when productivity_enabled is false.
func rent_mult(u: float) -> float:
	if not cfg.productivity_enabled:
		return 1.0
	return maxf(cfg.rent_mult_floor, 1.0 - cfg.prod_loss_max * u)


## Complaint states of a facility: need -> "short" | "critical" | "exposed". Exposed: lunches out of reach
## (no bar within the trip limit) while the fill itself is fine. Lift is included (report-only need).
func need_states(uid: int, meals_active: bool = true) -> Dictionary:
	var out: Dictionary = {}
	var entry: Dictionary = _recs.get(uid, {}) as Dictionary
	if entry.is_empty():
		return out
	for need: String in (entry["needs"] as Dictionary):
		if need == MEALS and not meals_active:
			continue
		var r: Rec = (entry["needs"] as Dictionary)[need] as Rec
		var sev: int = severity(r)
		if sev >= 3:
			out[need] = "critical"
		elif sev >= 2:
			out[need] = "short"
		elif need == MEALS and r.last_unreach > 0:
			out[need] = "exposed"
	return out


## 0 OK, 1 Watch, 2 Short, 3 Critical (spec s4).
func severity(r: Rec) -> int:
	if r.fill_s >= cfg.sev_ok_min:
		return 0
	if r.fill_s < cfg.sev_critical_below:
		return 3
	if r.fill_s < cfg.sev_short_below or r.c >= cfg.need_grace_days:
		return 2
	return 1


## Builds the Shortage Report from the stored fill_s values (never stored itself). `info` maps
## facility uid -> {floor: int, people: int}. Rows: one per (facility kind, need) with severity > 0,
## sorted by severity * people * weight (ties: need then kind), capped at report_rows_max.
func build_report(info: Dictionary, meals_active: bool = true) -> Array[Dictionary]:
	var groups: Dictionary = {}  # "kind|need" -> accumulator
	var uids: Array = _recs.keys()
	uids.sort()
	for uid: int in uids:
		var entry: Dictionary = _recs[uid]
		var kind: String = entry["kind"]
		var fi: Dictionary = info.get(uid, {}) as Dictionary
		for need: String in SupplyDemandConfig.NEEDS:
			var r: Rec = (entry["needs"] as Dictionary).get(need, null) as Rec
			if r == null or (need == MEALS and not meals_active):
				continue
			var sev: int = severity(r)
			if sev <= 0:
				continue
			var key: String = "%s|%s" % [kind, need]
			if not groups.has(key):
				groups[key] = {"need_id": need, "class": kind, "severity": 0, "facilities": [], "people": 0,
						"floors": [], "demand": 0, "capacity": 0, "unreach": 0, "since_day": 1 << 30,
						"fill": 0.0, "fill_s": 0.0, "n": 0, "reach_floors": []}
			var g: Dictionary = groups[key]
			g["severity"] = maxi(int(g["severity"]), sev)
			(g["facilities"] as Array).append(uid)
			g["people"] = int(g["people"]) + int(fi.get("people", 0))
			var fl: int = int(fi.get("floor", 0))
			if not (g["floors"] as Array).has(fl):
				(g["floors"] as Array).append(fl)
			g["demand"] = int(g["demand"]) + r.last_demanded
			g["capacity"] = int(g["capacity"]) + r.last_served
			g["unreach"] = int(g["unreach"]) + r.last_unreach
			if r.last_unreach > 0 and not (g["reach_floors"] as Array).has(fl):
				(g["reach_floors"] as Array).append(fl)
			g["since_day"] = mini(int(g["since_day"]), r.day - r.c + 1)
			g["fill"] = float(g["fill"]) + r.last_fill
			g["fill_s"] = float(g["fill_s"]) + r.fill_s
			g["n"] = int(g["n"]) + 1
	var rows: Array[Dictionary] = []
	for key: String in groups:
		var g: Dictionary = groups[key]
		(g["floors"] as Array).sort()
		(g["reach_floors"] as Array).sort()
		var n: int = int(g["n"])
		var delta: float = float(g["fill"]) / n - float(g["fill_s"]) / n
		var trend: String = "worse" if delta < -0.02 else ("better" if delta > 0.02 else "flat")
		var need_id: String = g["need_id"]
		var cls: String = g["class"]
		rows.append({"need_id": need_id, "class": cls, "severity": int(g["severity"]),
				"affected": {"kind": cls, "facilities": (g["facilities"] as Array).size(),
						"people": int(g["people"]), "floors": g["floors"]},
				"amount": {"demand": int(g["demand"]), "capacity": int(g["capacity"]),
						"unmet": maxi(int(g["demand"]) - int(g["capacity"]), 0),
						"unreach": int(g["unreach"]), "unit": _UNITS[need_id]},
				"reach_floors": g["reach_floors"], "root_cause": need_id, "caused_by": "",
				"since_day": int(g["since_day"]), "trend": trend,
				"fix": {"build_id": _FIX[need_id], "hint_floors": g["floors"]},
				"_sort": float(int(g["severity"]) * int(g["people"])) * cfg.weight(cls, need_id)})
	# Lift above meals/clean on the same floors: downstream rows are tagged, no extra penalty.
	for row: Dictionary in rows:
		if row["need_id"] == LIFT:
			continue
		for other: Dictionary in rows:
			if other["need_id"] == LIFT and _floors_overlap(row["affected"]["floors"], other["affected"]["floors"]):
				row["caused_by"] = LIFT
				row["root_cause"] = LIFT
				break
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["_sort"]), float(b["_sort"])):
			return float(a["_sort"]) > float(b["_sort"])
		if a["need_id"] != b["need_id"]:
			return String(a["need_id"]) < String(b["need_id"])
		return String(a["class"]) < String(b["class"]))
	var out: Array[Dictionary] = []
	for row: Dictionary in rows:
		if out.size() >= cfg.report_rows_max:
			break
		row.erase("_sort")
		out.append(row)
	return out


func _floors_overlap(a: Array, b: Array) -> bool:
	for f: Variant in a:
		if b.has(f):
			return true
	return false


## Save data (JSON safe, string uid keys).
func to_dict() -> Dictionary:
	var out: Dictionary = {}
	var uids: Array = _recs.keys()
	uids.sort()
	for uid: int in uids:
		var needs: Dictionary = {}
		for need: String in (_recs[uid]["needs"] as Dictionary):
			needs[need] = ((_recs[uid]["needs"] as Dictionary)[need] as Rec).to_dict()
		out[str(uid)] = {"kind": _recs[uid]["kind"], "needs": needs}
	return out


## Replaces the state. False (and cleared) when malformed.
func load_dict(d: Dictionary) -> bool:
	_recs.clear()
	var tmp: Dictionary = {}
	for k: Variant in d:
		var e: Variant = d[k]
		if not String(k).is_valid_int() or not (e is Dictionary) or not (e.get("needs") is Dictionary):
			return false
		var needs: Dictionary = {}
		for need: Variant in (e["needs"] as Dictionary):
			if not (String(need) in SupplyDemandConfig.NEEDS) or not ((e["needs"] as Dictionary)[need] is Dictionary):
				return false
			needs[String(need)] = Rec.from_dict((e["needs"] as Dictionary)[need])
		tmp[int(String(k))] = {"kind": String(e.get("kind", "")), "needs": needs}
	_recs = tmp
	return true
