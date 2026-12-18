class_name FacilityState
extends RefCounted
## Per-placement simulation state: tenancy, quarter counters, last grade and cause counters.

enum Grade { GREY, GREEN, AMBER, RED }
enum Room { CLEAN, BOOKED, OCCUPIED, DIRTY, CLEANING }  ## Hotel room stay state.
enum Vacancy { NONE, NOT_CHECKED, UNREACHABLE, RELET_WAIT, NO_UTILITY }  ## NO_UTILITY: power or water missing (ADR-0001 s4; only with utilities.enforce).

var uid: int = 0
var def_id: String = ""
var tenants: Array[int] = []  ## Person uids.
var occupied: bool = false
var sold: bool = false  ## Apartments are sold once per placement.
var vacancy: Vacancy = Vacancy.NOT_CHECKED
var relet_day: int = 0  ## Earliest day a move-in may happen.
var tenant_since_day: int = -1  ## Game day the current tenancy (or hotel stay, or the facility itself when it has no tenants) began; -1 unknown (old saves).
var move_in_minute: int = -1  ## Absolute minute the first tenants arrive (-1 not scheduled: unbuilt-reach or unreachable).
var red_streak: int = 0
var grade: Grade = Grade.GREY
var last_score: float = 0.0
var last_stress_avg: float = 0.0
var last_service: float = 0.0
var last_causes: Dictionary = {}  ## Cause counters of the last settled quarter.
# Quarter counters (reset at each settlement)
var samples: int = 0  ## Person-days with a scheduled trip.
var peak_sum: float = 0.0
var scheduled: int = 0
var completed: int = 0
var served: int = 0  ## Snack bar.
var turned_away: int = 0
var visit_stress_sum: float = 0.0
var occupied_days: int = 0
var rent_mult_sum: float = 0.0  ## Sum of the daily office rent factor over occupied days (utilities stage B; 0 = none recorded).
var no_power_minutes: float = 0.0  ## Quarter minutes this room was DOWN for power while it counted as occupied (utilities enforce; saved only when > 0).
var no_water_minutes: float = 0.0
var util_down_today: int = 0  ## Minutes of today DOWN for power or water (income pause at midnight; saved only when > 0).
var utility_stress: float = 0.0  ## Outage stress added to the last evaluation average (not saved, copied into last_causes).
var vacant_missing: String = ""  ## "power" or "water" while vacancy is NO_UTILITY (derived each pass, not saved).
var need_stress: float = 0.0  ## Shortage stress added to the last evaluation average (tag "need"; not saved, copied into last_causes).
# Cause counters (quarter)
var wait_minutes: float = 0.0
var long_stress: float = 0.0
var crowd_stress: float = 0.0
var failed_trips: int = 0
# Hotel room (spec m4 3.3); counters reset each quarter, the state does not
var room: Room = Room.CLEAN
var cleaner_uid: int = 0  ## Cleaner assigned to this dirty room (0 none).
var unservable: bool = false  ## Dirty and no staff route reaches it.
var unreachable: bool = false  ## No public route from the lobby: skipped by the booking roll.
var reachable: bool = false  ## Public route from the lobby, any facility type (Simulation.refresh_reachability; not saved).
var rolls_ok: int = 0  ## Successful booking rolls this quarter (incl. lost nights).
var booked_nights: int = 0
var lost_nights: int = 0
var completed_stays: int = 0
var failed_checkins: int = 0
# Visit facility (spec m5 3.5)
var wanted: int = 0  ## Visits rolled this quarter (lost ones included).
var visits_served: int = 0
var visits_lost: int = 0  ## No route or trip failed.
var visits_gave_up: int = 0  ## Stress at the threshold on the way.
var visits_deferred: int = 0  ## Pushed to the next minute by the concurrent cap.


## Clears the quarter counters (keeps tenancy, streak and grade).
func reset_quarter() -> void:
	last_causes = causes()
	need_stress = 0.0
	utility_stress = 0.0
	no_power_minutes = 0.0
	no_water_minutes = 0.0
	samples = 0
	peak_sum = 0.0
	scheduled = 0
	completed = 0
	served = 0
	turned_away = 0
	visit_stress_sum = 0.0
	occupied_days = 0
	rent_mult_sum = 0.0
	wait_minutes = 0.0
	long_stress = 0.0
	crowd_stress = 0.0
	failed_trips = 0
	rolls_ok = 0
	booked_nights = 0
	lost_nights = 0
	completed_stays = 0
	failed_checkins = 0
	wanted = 0
	visits_served = 0
	visits_lost = 0
	visits_gave_up = 0
	visits_deferred = 0


## Current cause counters for the inspector.
func causes() -> Dictionary:
	var c: Dictionary = _causes_base()
	if need_stress > 0.0:
		c["need_stress"] = need_stress
	if utility_stress > 0.0:
		c["utility_stress"] = utility_stress
	if no_power_minutes > 0.0:
		c["no_power_minutes"] = no_power_minutes
	if no_water_minutes > 0.0:
		c["no_water_minutes"] = no_water_minutes
	return c


func _causes_base() -> Dictionary:
	return {"wait_minutes": wait_minutes, "long_stress": long_stress,
			"crowd_stress": crowd_stress, "failed_trips": failed_trips,
			"turned_away": turned_away, "served": served, "visits_served": visits_served,
			"visits_lost": visits_lost, "visits_gave_up": visits_gave_up,
			"failed_checkins": failed_checkins, "lost_nights": lost_nights}


## Inspector line explaining why a tenant facility has nobody in it ("" when occupied).
## `now_minute` (absolute sim minute, -1 unknown) lets a scheduled first move-in show its real remaining wait.
func status_text(now_minute: int = -1) -> String:
	if occupied:
		return ""
	match vacancy:
		Vacancy.UNREACHABLE: return "No tenants: unreachable"
		Vacancy.RELET_WAIT: return "No tenants: being re-let"
		Vacancy.NO_UTILITY: return "No tenants: no %s" % (vacant_missing if vacant_missing != "" else "power or water")
		Vacancy.NOT_CHECKED:
			if move_in_minute >= 0 and now_minute >= 0:
				var left: int = maxi(move_in_minute - now_minute, 1)
				return "No tenants yet: arriving in about %d min" % left
			return "No tenants yet: moving in soon"
	return ""


const _INT_KEYS: Array = ["uid", "vacancy", "relet_day", "red_streak", "grade", "samples", "scheduled", "completed",
		"served", "turned_away", "occupied_days", "failed_trips", "room", "cleaner_uid", "rolls_ok",
		"booked_nights", "lost_nights", "completed_stays", "failed_checkins"]
const _FLOAT_KEYS: Array = ["last_score", "last_stress_avg", "last_service", "peak_sum", "visit_stress_sum",
		"wait_minutes", "long_stress", "crowd_stress"]
const _BOOL_KEYS: Array = ["occupied", "sold", "unservable", "unreachable"]


## Save data (JSON safe).
func to_dict() -> Dictionary:
	var out: Dictionary = {"def_id": def_id, "tenants": tenants.duplicate(), "last_causes": last_causes.duplicate()}
	for k: String in _INT_KEYS + _FLOAT_KEYS + _BOOL_KEYS:
		var v: Variant = get(k)
		out[k] = int(v) if k in ["vacancy", "grade", "room"] else v
	out["move_in_minute"] = move_in_minute
	out["tenant_since_day"] = tenant_since_day
	if no_power_minutes > 0.0:
		out["no_power_minutes"] = no_power_minutes
	if no_water_minutes > 0.0:
		out["no_water_minutes"] = no_water_minutes
	if util_down_today > 0:
		out["util_down_today"] = util_down_today
	if rent_mult_sum != 0.0:  # optional key: nothing new is written when supply is off
		out["rent_mult_sum"] = rent_mult_sum
	return out


## Replaces this state. False and unchanged when malformed.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, _INT_KEYS + _FLOAT_KEYS) or not StateIO.has_str(d, "def_id") \
			or not StateIO.has_arr(d, "tenants") or not StateIO.has_dict(d, "last_causes"):
		return false
	for k: String in _BOOL_KEYS:
		if not StateIO.has_bool(d, k):
			return false
	if int(d["vacancy"]) < 0 or int(d["vacancy"]) > int(Vacancy.NO_UTILITY) \
			or int(d["grade"]) < 0 or int(d["grade"]) > int(Grade.RED) \
			or int(d["room"]) < 0 or int(d["room"]) > int(Room.CLEANING):
		return false
	var new_tenants: Array[int] = []
	for t: Variant in d["tenants"]:
		if not StateIO.is_num(t):
			return false
		new_tenants.append(int(t))
	var causes_in: Dictionary = d["last_causes"] as Dictionary
	var new_causes: Dictionary = {}
	for k: Variant in causes_in:
		if not StateIO.is_num(causes_in[k]):
			return false
		new_causes[String(k)] = float(causes_in[k]) if String(k) in ["wait_minutes", "long_stress", "crowd_stress", "need_stress", "utility_stress", "no_power_minutes", "no_water_minutes"] \
				else int(causes_in[k])
	for k: String in _INT_KEYS:
		set(k, int(d[k]))
	for k: String in _FLOAT_KEYS:
		set(k, float(d[k]))
	for k: String in _BOOL_KEYS:
		set(k, bool(d[k]))
	move_in_minute = int(d["move_in_minute"]) if StateIO.is_num(d.get("move_in_minute", null)) else -1
	tenant_since_day = int(d["tenant_since_day"]) if StateIO.is_num(d.get("tenant_since_day", null)) else -1
	no_power_minutes = float(d["no_power_minutes"]) if StateIO.is_num(d.get("no_power_minutes", null)) else 0.0
	no_water_minutes = float(d["no_water_minutes"]) if StateIO.is_num(d.get("no_water_minutes", null)) else 0.0
	util_down_today = int(d["util_down_today"]) if StateIO.is_num(d.get("util_down_today", null)) else 0
	rent_mult_sum = float(d["rent_mult_sum"]) if StateIO.is_num(d.get("rent_mult_sum", null)) else 0.0
	vacancy = int(d["vacancy"]) as Vacancy
	grade = int(d["grade"]) as Grade
	room = int(d["room"]) as Room
	def_id = String(d["def_id"])
	tenants = new_tenants
	last_causes = new_causes
	return true
