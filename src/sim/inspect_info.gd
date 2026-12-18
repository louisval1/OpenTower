class_name InspectInfo
extends RefCounted
## Data for the inspect panel: who is in a facility, how long, how happy, what they complain about.
## Pure: reads a FacilityState and numbers, consumes no RNG. Names are a SimHash of (seed, uid, tenancy
## start day) over the word lists in assets/data/inspect_names.json, so a tenancy keeps its name across
## saves and a re-let gets a new one. All player-facing text lives in that file (and complaints.json).
## Feature: facility inspect panel (owner request: tenant, time there, happiness, complaints).
##
## build() keys: uid, def_id, facility_name, style, occupant_label, occupant_name ("" when nobody or
## no style), members (Array[String], per-guest names for per_member styles), occupied, status,
## count, count_noun, tenant_since_day (-1 unknown), tenancy_days (-1 unknown), tenancy_quarters,
## tenancy_text ("" unknown), grade (green|amber|red|grey), happiness_label, happiness (0..100,
## -1 not rated), score, stress_avg, complaints (Array of {kind, headline, want}).

const DEFAULT_PATH: String = "res://assets/data/inspect_names.json"
const GRADE_KEYS: Array[String] = ["grey", "green", "amber", "red"]  ## indexed by FacilityState.Grade

var slot_base: int = 9100
var count_nouns: Dictionary = {}
var grade_words: Dictionary = {}
var text: Dictionary = {}
var def_styles: Dictionary = {}
var styles: Dictionary = {}


static func load_default() -> InspectInfo:
	return load_from_file(DEFAULT_PATH)


static func load_from_file(path: String) -> InspectInfo:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("InspectInfo: cannot read %s" % path)
		return InspectInfo.new()
	return from_dict(parsed as Dictionary)


static func from_dict(d: Dictionary) -> InspectInfo:
	var c := InspectInfo.new()
	c.slot_base = int(d.get("slot_base", c.slot_base))
	for key: String in ["count_nouns", "grade_words", "text", "def_styles", "styles"]:
		var v: Variant = d.get(key, {})
		if v is Dictionary:
			c.set(key, (v as Dictionary).duplicate(true))
	return c


## Style id of a facility def ("" = nobody to name).
func style_of(def_id: String) -> String:
	return String(def_styles.get(def_id, ""))


## Deterministic name for `style`; `member` varies the pick within one tenancy (guests). "" for an unknown style.
func name_for(style: String, seed_value: int, uid: int, since_day: int, member: int = 0) -> String:
	var st: Dictionary = styles.get(style, {}) as Dictionary
	var firsts: Array = st.get("firsts", []) as Array
	if firsts.is_empty():
		return ""
	var seconds: Array = st.get("seconds", []) as Array
	var day: int = maxi(since_day, 0)
	var base: int = slot_base + member * 2
	var out: String = String(st.get("format", "{first}"))
	out = out.replace("{first}", String(firsts[SimHash.hash_range(seed_value, uid, day, base, firsts.size())]))
	if not seconds.is_empty():
		out = out.replace("{second}", String(seconds[SimHash.hash_range(seed_value, uid, day, base + 1, seconds.size())]))
	return out


## "3 days (1 quarter)" from the data templates; "" when since_day is unknown, the "new" text on day 0.
func tenancy_text(days: int, quarters: int) -> String:
	if days < 0:
		return ""
	if days == 0:
		return String(text.get("tenancy_new", ""))
	var dt: String = String(text.get("day_one" if days == 1 else "day_many", "{n}")).replace("{n}", str(days))
	var qt: String = String(text.get("quarter_one" if quarters == 1 else "quarter_many", "{n}")).replace("{n}", str(quarters))
	return String(text.get("tenancy", "{days} ({quarters})")).replace("{days}", dt).replace("{quarters}", qt)


## Builds the info Dictionary. `fs` may be null (no state yet); `complaint_kinds` is Simulation.complaints_for(uid);
## `present` is the number of people inside right now (used for facilities without tenants).
func build(uid: int, def_id: String, facility_name: String, fsim: FacilitySim, fs: FacilityState,
		complaint_kinds: Array[String], complaints: Complaints, cfg: SimConfig, now_minute: int, present: int) -> Dictionary:
	var style: String = style_of(def_id)
	var st: Dictionary = styles.get(style, {}) as Dictionary
	var tenants: int = fs.tenants.size() if fs != null else 0
	var has_roster: bool = fsim.role != "" and (fsim.has_tenants() or fsim.is_hotel() or fsim.role in ["staff", "guard"])
	var occupied: bool = tenants > 0 if has_roster else true
	var since: int = fs.tenant_since_day if fs != null else -1
	var today: int = now_minute / cfg.minutes_per_day
	var days: int = maxi(today - since, 0) if since >= 0 and occupied else -1
	var quarters: int = days / cfg.days_per_quarter if days >= 0 else 0
	var out: Dictionary = {
		"uid": uid, "def_id": def_id, "facility_name": facility_name, "style": style,
		"occupant_label": String(st.get("occupant_label", "")), "occupant_name": "", "members": [] as Array[String],
		"occupied": occupied, "status": fs.status_text(now_minute) if fs != null else "",
		"count": tenants if has_roster else present,
		"count_noun": String(count_nouns.get(fsim.role if has_roster else "visitors", "")),
		"tenant_since_day": since, "tenancy_days": days, "tenancy_quarters": quarters,
		"tenancy_text": tenancy_text(days, quarters),
	}
	if occupied and style != "":
		out["occupant_name"] = name_for(style, cfg.rng_seed, uid, since)
		if bool(st.get("per_member", false)):
			var members: Array[String] = []
			for i: int in range(tenants):
				members.append(name_for(style, cfg.rng_seed, uid, since, i))
			out["members"] = members
	var grade: int = int(fs.grade) if fs != null else 0
	var gkey: String = GRADE_KEYS[grade]
	out["grade"] = gkey
	out["happiness_label"] = String(grade_words.get(gkey, ""))
	out["happiness"] = clampi(roundi(fs.last_score), 0, 100) if fs != null and grade != 0 else -1
	out["score"] = fs.last_score if fs != null else 0.0
	out["stress_avg"] = fs.last_stress_avg if fs != null else 0.0
	var rows: Array[Dictionary] = []
	for kind: String in complaint_kinds:
		rows.append({"kind": kind, "headline": complaints.headline(kind), "want": complaints.want(kind)})
	out["complaints"] = rows
	return out
