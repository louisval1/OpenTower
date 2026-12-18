class_name SimConfig
extends RefCounted
## Global simulation numbers, loaded from assets/data/simulation.json.
## Every key is required; missing or out-of-range values are reported by validate().

## One scheduled event of a role's day: `base` minute-of-day plus jitter in [0, span).
class ScheduleEntry extends RefCounted:
	var event: String = ""
	var base: int = 0
	var span: int = 0

# time
var real_seconds_per_day: float = 0.0
var minutes_per_day: int = 0
var days_per_quarter: int = 0
var weekend_day_index: int = 0
var start_minute_of_day: int = 0
var speeds: Array[int] = []
var max_steps_per_frame: int = 0
## Wall-clock budget (ms) for the minute steps of one frame; 0 = unlimited. Optional key; the view applies it.
var frame_budget_ms: float = 0.0
# movement
var walk_speed: float = 0.0  ## Cells per game minute (75 = 1.25 m/s, real time).
var street_approach_cells: float = 0.0  ## Street segment length outside the lot edge before the lobby entry.
var departure_jitter_seconds: int = 0  ## Deterministic sub-minute offset span for schedule departures (0 = off).
var climb_minutes_per_floor: float = 0.0
var stairs_max_floors: int = 0
var stairs_capacity: int = 0
var queue_giveup_minutes: float = 0.0
var band_height_frac: float = 0.0
var lane_count: int = 0
## Optional: schedule events that need a new route search are pushed to the next minute once this many
## searches ran in one step (spreads the move-in rush over steps). 0 = unlimited.
var max_cold_plans_per_minute: int = 0
# stress
var wait_rate: float = 0.0
var long_rate: float = 0.0
var trip_comfort: float = 0.0
var crowd_rate: float = 0.0
var crowd_comfort: int = 0
var crowd_bucket_cells: int = 0
var unreachable_stress: float = 0.0
var home_recovery_per_hour: float = 0.0
var idle_decay_per_hour: float = 0.0
var lunch_relief: float = 0.0
var no_lunch_stress: float = 0.0
var tint_uneasy: float = 0.0
var tint_angry: float = 0.0
# evaluation
var w_stress: float = 0.0
var w_service: float = 0.0
var green_min: float = 0.0
var amber_min: float = 0.0
var min_samples: int = 0
var red_quarters_to_leave: int = 0
var relet_days: int = 0
# schedules
var rng_seed: int = 0
var tenant_check_minute: int = 0  ## Minute of day of the daily re-let check (RELET_WAIT facilities).
var clerk_lead_min: int = 120  ## Shop clerks leave the street this many minutes before opening (covers the walk + lift trip at the slower pace) ("staff" section)
var clerk_tail_min: int = 15  ## ...and leave this many minutes after closing
var clerk_leave_gap_min: int = 60  ## A gap between open windows longer than this sends the clerks out and back
var move_in_min_minutes: int = 0  ## First tenants arrive this many game minutes after a facility is built or reachable...
var move_in_max_minutes: int = 0  ## ...up to this many (inclusive); per-facility deterministic jitter.
var move_in_check_minutes: int = 1  ## Pending (never occupied) facilities are checked every this many game minutes.
var lunch_minutes: float = 0.0
var seat_wait_max: float = 0.0
## Two-clock pace R4 (design/quick-specs/two-clock-pace.md section 5). Optional: absent keys switch the rules off.
var commute_earliest: int = 0  ## Earliest minute of day an arrive-by departure may leave (300 = 05:00).
var arrive_by_margin: float = 1.2  ## Departure = event minute - ceil(estimated route minutes * margin).
var arrive_by_events: Array[String] = []  ## Schedule events treated as arrive-by targets (empty = legacy: depart at the event).
var lunch_trip_max_minutes: float = 0.0  ## One-way warm route minutes a lunch venue may cost; 0 = unlimited.

## Lift numbers ("lifts" section). Optional: a config without the section keeps `lifts.loaded == false`.
var lifts: LiftConfig = LiftConfig.new()
# Sky lobbies ("sky" section, optional; defaults are the spec's)
var sky_lobby_every: int = 15
var sky_lobby_min_width: int = 20
var concourse_walk_mult: float = 3.0  ## Walk speed factor between sky lobby cells on a sky floor.
var escalator_capacity: int = 20  ## Persons per escalator piece ("escalator" section).
var escalator_climb_min_floor: float = 1.0  ## Minutes per floor on an escalator.
var escalator_max_floors: int = 6  ## Escalator floors per trip, counted apart from the stairs budget.
var queue_counts_in_crowd_on: Array[String] = ["sky_lobby"]  ## Structure ids whose floors count queued persons in crowd buckets.
# Hotel and cleaning (spec m4 section 8; defaults mirror assets/data/simulation.json)
var hotel_base_occupancy: float = 0.60
var hotel_p_max: float = 0.95
var booking_minute: int = 960
var hotel_min_samples: int = 2
var guest_start_stress: float = 0.0
var grade_mult: Array[float] = [0.9, 1.0, 0.75, 0.4]  ## indexed by FacilityState.Grade (grey, green, amber, red)
var day_mult_weekday: float = 1.0
var day_mult_weekend: float = 1.25
var checkin_base: int = 1020
var checkin_span: int = 300
var checkout_base: int = 540
var checkout_span: int = 120
var booking_slot: int = 7
var visit_pop_ref: float = 1200.0  ## Visits (spec m5 3.5 / FV1)
var visit_pull_min: float = 0.3
var visit_pull_max: float = 2.0
var min_samples_visits: int = 20
var visitor_pop_weight: float = 0.25
var visitors_max_concurrent: int = 400
var guest_room_from_min: int = 1080  ## hotel guests are drawn in their room from this minute of day ...
var guest_room_to_min: int = 510  ## ... until this one (wraps midnight)
var visit_giveup_threshold: float = 100.0
var visit_grade_mult: Array[float] = [0.95, 1.0, 0.85, 0.5]  ## indexed by FacilityState.Grade
var park_bonus: float = 0.25
var park_ref: float = 120.0
var visit_jitter_slot: int = 9
var growth_rate: float = 0.05  ## Upkeep growth (FU1)
var growth_free_pop: float = 1200.0
var plant_pop: float = 4000.0
var recycling_cut_max: float = 0.5
var shift_from: int = 480
var shift_to: int = 1020
var guard_day_from: int = 360  ## Security guards: day guard on from here (06:00), night guard on from guard_day_to (utilities 07 s6)
var guard_day_to: int = 1080
## Activity code per facility def id for the people view rows (0 none, 1 work, 2 eat, 3 rest); optional "activity" section.
var activity_codes: Dictionary = {}
## Default speed multiplier (optional "time.default_speed", 1 when absent).
var default_speed: int = 1
## True when the "pace" block is present and not switched off ("active": false): motion fields are
## derived from screen seconds at the default speed instead of read from the legacy keys.
var pace_active: bool = false
## G: game seconds per real second at the default speed (1 on today's data, 288 after the R3 flip).
var pace_g: float = 1.0
## Optional "cadence" block (People audit fix 2): animation rates in screen seconds at the default speed; empty = legacy constants.
var cadence: Dictionary = {}
## Optional "home_day" block (AR-024): at-home day chains and the sleep window, in game minutes; empty = built-in defaults.
var home_day: Dictionary = {}
var _schedules: Dictionary = {}  ## role -> {"weekday": Array[ScheduleEntry], "weekend": Array[ScheduleEntry]}
var _problems: Array[String] = []

const _REQUIRED: Dictionary = {
	"time": ["real_seconds_per_day", "minutes_per_day", "days_per_quarter", "weekend_day_index",
			"start_minute_of_day", "speeds", "max_steps_per_frame"],
	"movement": ["walk_speed", "climb_minutes_per_floor", "stairs_max_floors", "stairs_capacity",
			"queue_giveup_minutes", "band_height_frac", "lane_count"],
	"stress": ["wait_rate", "long_rate", "trip_comfort", "crowd_rate", "crowd_comfort",
			"crowd_bucket_cells", "unreachable_stress", "home_recovery_per_hour",
			"idle_decay_per_hour", "lunch_relief", "no_lunch_stress", "tint_uneasy", "tint_angry"],
	"evaluation": ["w_stress", "w_service", "green_min", "amber_min", "min_samples",
			"red_quarters_to_leave", "relet_days"],
	"schedules": ["rng_seed", "tenant_check_minute", "move_in_min_minutes", "move_in_max_minutes",
			"move_in_check_minutes", "lunch_minutes", "seat_wait_max"],
}


## G = minutes_per_day * 60 / (real_seconds_per_day / default_speed): game seconds per real second
## at the default speed. 0 when the inputs are not positive.
static func game_seconds_per_real_second(real_seconds_per_day: float, minutes_per_day: float,
		speed: int) -> float:
	if real_seconds_per_day <= 0.0 or minutes_per_day <= 0.0 or speed <= 0:
		return 0.0
	return minutes_per_day * 60.0 / (real_seconds_per_day / float(speed))


## Activity code (0 none, 1 work, 2 eat, 3 rest) for a facility def id; 0 for unknown ids.
func activity_for(def_id: String) -> int:
	return int(activity_codes.get(def_id, 0))


## Loads from a JSON file; returns an empty (invalid) config and logs on failure.
static func load_from_file(path: String) -> SimConfig:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("SimConfig: cannot read %s" % path)
		return SimConfig.new()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("SimConfig: invalid JSON in %s" % path)
		return SimConfig.new()
	var cfg: SimConfig = from_dict(parsed as Dictionary)
	for problem: String in cfg.validate():
		push_error("SimConfig: %s" % problem)
	return cfg


## Builds from a parsed dictionary in the simulation.json shape.
static func from_dict(d: Dictionary) -> SimConfig:
	var c := SimConfig.new()
	for section: String in _REQUIRED:
		var sec_value: Variant = d.get(section, null)
		if not (sec_value is Dictionary):
			c._problems.append("missing section '%s'" % section)
			continue
		for key: String in _REQUIRED[section]:
			if not (sec_value as Dictionary).has(key):
				c._problems.append("missing key '%s.%s'" % [section, key])
	var t: Dictionary = _sec(d, "time")
	var pace: Dictionary = _sec(d, "pace")
	c.cadence = _sec(d, "cadence").duplicate()
	c.home_day = _sec(d, "home_day").duplicate(true)
	c.default_speed = maxi(1, int(t.get("default_speed", 1)))
	c.pace_active = not pace.is_empty() and bool(pace.get("active", true))
	c.pace_g = game_seconds_per_real_second(float(t.get("real_seconds_per_day", 0.0)),
			float(t.get("minutes_per_day", 0.0)), c.default_speed)
	if d.has("lifts"):
		var lift_d: Dictionary = _sec(d, "lifts")
		if c.pace_active:
			lift_d = LiftConfig.apply_pace(lift_d, pace, c.pace_g)
		c.lifts = LiftConfig.from_dict(lift_d)
	c.real_seconds_per_day = float(t.get("real_seconds_per_day", 0.0))
	c.minutes_per_day = int(t.get("minutes_per_day", 0))
	c.days_per_quarter = int(t.get("days_per_quarter", 0))
	c.weekend_day_index = int(t.get("weekend_day_index", 0))
	c.start_minute_of_day = int(t.get("start_minute_of_day", 0))
	c.max_steps_per_frame = int(t.get("max_steps_per_frame", 0))
	c.frame_budget_ms = maxf(0.0, float(t.get("frame_budget_ms", 0.0)))
	for s: Variant in t.get("speeds", []):
		c.speeds.append(int(s))
	var m: Dictionary = _sec(d, "movement")
	c.walk_speed = float(m.get("walk_speed", 0.0))
	c.street_approach_cells = float(m.get("street_approach_cells", c.street_approach_cells))
	c.departure_jitter_seconds = int(m.get("departure_jitter_seconds", c.departure_jitter_seconds))
	c.climb_minutes_per_floor = float(m.get("climb_minutes_per_floor", 0.0))
	c.stairs_max_floors = int(m.get("stairs_max_floors", 0))
	c.stairs_capacity = int(m.get("stairs_capacity", 0))
	c.queue_giveup_minutes = float(m.get("queue_giveup_minutes", 0.0))
	c.band_height_frac = float(m.get("band_height_frac", 0.0))
	c.lane_count = int(m.get("lane_count", 0))
	c.max_cold_plans_per_minute = int(m.get("max_cold_plans_per_minute", 0))
	if c.pace_active and c.pace_g > 0.0:
		# Pace block (two-clock-pace R1): screen seconds at the default speed -> game-time fields.
		if pace.has("walk_cells_per_s"):
			c.walk_speed = float(pace["walk_cells_per_s"]) * 60.0 / c.pace_g
		if pace.has("climb_s"):
			c.climb_minutes_per_floor = float(pace["climb_s"]) * c.pace_g / 60.0
	var s: Dictionary = _sec(d, "stress")
	c.wait_rate = float(s.get("wait_rate", 0.0))
	c.long_rate = float(s.get("long_rate", 0.0))
	c.trip_comfort = float(s.get("trip_comfort", 0.0))
	c.crowd_rate = float(s.get("crowd_rate", 0.0))
	c.crowd_comfort = int(s.get("crowd_comfort", 0))
	c.crowd_bucket_cells = int(s.get("crowd_bucket_cells", 0))
	c.unreachable_stress = float(s.get("unreachable_stress", 0.0))
	c.home_recovery_per_hour = float(s.get("home_recovery_per_hour", 0.0))
	c.idle_decay_per_hour = float(s.get("idle_decay_per_hour", 0.0))
	c.lunch_relief = float(s.get("lunch_relief", 0.0))
	c.no_lunch_stress = float(s.get("no_lunch_stress", 0.0))
	c.tint_uneasy = float(s.get("tint_uneasy", 0.0))
	c.tint_angry = float(s.get("tint_angry", 0.0))
	for aid: Variant in _sec(d, "activity"):
		c.activity_codes[str(aid)] = int(_sec(d, "activity")[aid])
	var e: Dictionary = _sec(d, "evaluation")
	c.w_stress = float(e.get("w_stress", 0.0))
	c.w_service = float(e.get("w_service", 0.0))
	c.green_min = float(e.get("green_min", 0.0))
	c.amber_min = float(e.get("amber_min", 0.0))
	c.min_samples = int(e.get("min_samples", 0))
	c.red_quarters_to_leave = int(e.get("red_quarters_to_leave", 0))
	c.relet_days = int(e.get("relet_days", 0))
	var esc: Dictionary = _sec(d, "escalator")
	c.escalator_capacity = int(esc.get("capacity", c.escalator_capacity))
	c.escalator_climb_min_floor = float(esc.get("climb_min_floor", c.escalator_climb_min_floor))
	c.escalator_max_floors = int(esc.get("escalator_max_floors", c.escalator_max_floors))
	if c.pace_active and c.pace_g > 0.0 and pace.has("escalator_climb_s"):
		c.escalator_climb_min_floor = float(pace["escalator_climb_s"]) * c.pace_g / 60.0
	var sk: Dictionary = _sec(d, "sky")
	c.sky_lobby_every = int(sk.get("sky_lobby_every", c.sky_lobby_every))
	c.sky_lobby_min_width = int(sk.get("sky_lobby_min_width", c.sky_lobby_min_width))
	c.concourse_walk_mult = float(sk.get("concourse_walk_mult", c.concourse_walk_mult))
	if sk.has("queue_counts_in_crowd_on"):
		c.queue_counts_in_crowd_on.clear()
		for q: Variant in sk["queue_counts_in_crowd_on"]:
			c.queue_counts_in_crowd_on.append(str(q))
	var h: Dictionary = _sec(d, "hotel")
	c.hotel_base_occupancy = float(h.get("base_occupancy", c.hotel_base_occupancy))
	c.hotel_p_max = float(h.get("p_max", c.hotel_p_max))
	c.booking_minute = int(h.get("booking_minute", c.booking_minute))
	c.hotel_min_samples = int(h.get("min_samples_hotel", c.hotel_min_samples))
	c.guest_start_stress = float(h.get("guest_start_stress", c.guest_start_stress))
	var gm: Dictionary = _sec(h, "grade_mult")
	var gnames: Array[String] = ["grey", "green", "amber", "red"]
	for gi: int in range(gnames.size()):
		c.grade_mult[gi] = float(gm.get(gnames[gi], c.grade_mult[gi]))
	var dm: Dictionary = _sec(h, "day_mult")
	c.day_mult_weekday = float(dm.get("weekday", c.day_mult_weekday))
	c.day_mult_weekend = float(dm.get("weekend", c.day_mult_weekend))
	var ci: Dictionary = _sec(h, "checkin")
	c.checkin_base = int(ci.get("base", c.checkin_base))
	c.checkin_span = int(ci.get("span", c.checkin_span))
	var co: Dictionary = _sec(h, "checkout")
	c.checkout_base = int(co.get("base", c.checkout_base))
	c.checkout_span = int(co.get("span", c.checkout_span))
	c.booking_slot = int(h.get("booking_slot", c.booking_slot))
	var grh: Dictionary = _sec(d, "guest_room_hours")
	c.guest_room_from_min = int(grh.get("from_min", c.guest_room_from_min))
	c.guest_room_to_min = int(grh.get("to_min", c.guest_room_to_min))
	var vs: Dictionary = _sec(d, "visits")
	c.visit_pop_ref = float(vs.get("pop_ref", c.visit_pop_ref))
	c.visit_pull_min = float(vs.get("pull_min", c.visit_pull_min))
	c.visit_pull_max = float(vs.get("pull_max", c.visit_pull_max))
	c.min_samples_visits = int(vs.get("min_samples_visits", c.min_samples_visits))
	c.visitor_pop_weight = float(vs.get("visitor_pop_weight", c.visitor_pop_weight))
	c.visitors_max_concurrent = int(vs.get("visitors_max_concurrent", c.visitors_max_concurrent))
	c.visit_giveup_threshold = float(vs.get("giveup_threshold", c.visit_giveup_threshold))
	c.park_bonus = float(vs.get("park_bonus", c.park_bonus))
	c.park_ref = float(vs.get("park_ref", c.park_ref))
	c.visit_jitter_slot = int(_sec(vs, "hash_slots").get("jitter", c.visit_jitter_slot))
	var vgm: Dictionary = _sec(vs, "grade_mult")
	for vi: int in range(gnames.size()):
		c.visit_grade_mult[vi] = float(vgm.get(gnames[vi], c.visit_grade_mult[vi]))
	var ug: Dictionary = _sec(d, "upkeep_growth")
	c.growth_rate = float(ug.get("growth_rate", c.growth_rate))
	c.growth_free_pop = float(ug.get("growth_free_pop", c.growth_free_pop))
	c.plant_pop = float(ug.get("plant_pop", c.plant_pop))
	c.recycling_cut_max = float(ug.get("recycling_cut_max", c.recycling_cut_max))
	var stf: Dictionary = _sec(d, "staff")
	c.clerk_lead_min = int(stf.get("clerk_lead_min", c.clerk_lead_min))
	c.clerk_tail_min = int(stf.get("clerk_tail_min", c.clerk_tail_min))
	c.clerk_leave_gap_min = int(stf.get("clerk_leave_gap_min", c.clerk_leave_gap_min))
	var cl: Dictionary = _sec(d, "cleaning")
	c.shift_from = int(cl.get("shift_from", c.shift_from))
	c.shift_to = int(cl.get("shift_to", c.shift_to))
	var gd: Dictionary = _sec(d, "guards")
	c.guard_day_from = int(gd.get("day_from", c.guard_day_from))
	c.guard_day_to = int(gd.get("day_to", c.guard_day_to))
	var sch: Dictionary = _sec(d, "schedules")
	c.rng_seed = int(sch.get("rng_seed", 0))
	c.tenant_check_minute = int(sch.get("tenant_check_minute", 0))
	c.move_in_min_minutes = int(sch.get("move_in_min_minutes", 0))
	c.move_in_max_minutes = maxi(int(sch.get("move_in_max_minutes", 0)), c.move_in_min_minutes)
	c.move_in_check_minutes = maxi(int(sch.get("move_in_check_minutes", 1)), 1)
	c.lunch_minutes = float(sch.get("lunch_minutes", 0.0))
	c.seat_wait_max = float(sch.get("seat_wait_max", 0.0))
	c.commute_earliest = maxi(int(sch.get("commute_earliest", 0)), 0)
	c.arrive_by_margin = maxf(float(sch.get("arrive_by_margin", 1.2)), 1.0)
	c.lunch_trip_max_minutes = maxf(float(sch.get("lunch_trip_max_minutes", 0.0)), 0.0)
	for ev_name: Variant in (sch.get("arrive_by_events", []) as Array):
		c.arrive_by_events.append(str(ev_name))
	for role: String in sch:
		var role_value: Variant = sch[role]
		if role_value is Dictionary:
			var by_day: Dictionary = {}
			for day_type: String in ["weekday", "weekend"]:
				var entries: Array[ScheduleEntry] = []
				for item: Variant in (role_value as Dictionary).get(day_type, []):
					if item is Dictionary:
						var entry := ScheduleEntry.new()
						entry.event = str((item as Dictionary).get("event", ""))
						entry.base = int((item as Dictionary).get("base", 0))
						entry.span = int((item as Dictionary).get("span", 0))
						entries.append(entry)
				by_day[day_type] = entries
			c._schedules[role] = by_day
	return c


static func _sec(d: Dictionary, name: String) -> Dictionary:
	var v: Variant = d.get(name, {})
	return v as Dictionary if v is Dictionary else {}


## Validation problems (empty array when the config is usable).
func validate() -> Array[String]:
	var out: Array[String] = _problems.duplicate()
	if not out.is_empty():
		return out
	if absf(w_stress + w_service - 1.0) > 0.000001:
		out.append("w_stress + w_service must equal 1 (got %s)" % (w_stress + w_service))
	if minutes_per_day <= 0 or days_per_quarter <= 0 or real_seconds_per_day <= 0.0:
		out.append("time values must be positive")
	if not speeds.has(0):
		out.append("speeds must include 0 (pause)")
	if green_min <= amber_min:
		out.append("green_min must exceed amber_min")
	if lane_count <= 0 or crowd_bucket_cells <= 0 or stairs_capacity <= 0 or walk_speed <= 0.0:
		out.append("lane_count, crowd_bucket_cells, stairs_capacity and walk_speed must be positive")
	if sky_lobby_every < 1 or sky_lobby_min_width < 1 or concourse_walk_mult < 1.0:
		out.append("sky: every and min width must be >= 1 and concourse_walk_mult >= 1")
	if escalator_capacity < 1 or escalator_climb_min_floor <= 0.0 or escalator_max_floors < 0:
		out.append("escalator: capacity >= 1, climb_min_floor > 0 and escalator_max_floors >= 0")
	if lifts.loaded:
		out.append_array(lifts.validate(minutes_per_day))
	for role: String in _schedules:
		for day_type: String in ["weekday", "weekend"]:
			for entry: ScheduleEntry in (_schedules[role] as Dictionary)[day_type]:
				if entry.base < 0 or entry.span < 1 or entry.base + entry.span > minutes_per_day:
					out.append("schedule %s/%s/%s must finish before %d" % [role, day_type, entry.event, minutes_per_day])
	return out


## Schedule entries for a role on a weekday or weekend day (empty for unknown roles).
func events_for(role: String, weekend: bool) -> Array[ScheduleEntry]:
	var by_day: Dictionary = _schedules.get(role, {})
	var entries: Array[ScheduleEntry] = by_day.get("weekend" if weekend else "weekday", [] as Array[ScheduleEntry])
	return entries


## FH1: booking percentage (0-100) of a clean room whose previous-quarter grade is `grade`.
func booking_percent(grade: int, weekend: bool) -> int:
	var day_mult: float = day_mult_weekend if weekend else day_mult_weekday
	var p: float = clampf(hotel_base_occupancy * grade_mult[grade] * day_mult, 0.0, hotel_p_max)
	return roundi(100.0 * p)


## True when `day` is the weekend day of its quarter.
func is_weekend(day: int) -> bool:
	return day % days_per_quarter == weekend_day_index


## Jitter in [0, span) for one scheduled event; identical for the same (seed, uid, day, slot).
func jitter(person_uid: int, day: int, slot: int, span: int) -> int:
	return SimHash.hash_range(rng_seed, person_uid, day, slot, span)


## Absolute minute (since day 0, 00:00) at which a person's scheduled event fires.
## Sub-minute departure offset in game minutes. Pace data (two-clock pace R3a): a whole-tick offset,
## SimHash(seed, uid, minute) % ticks_per_minute, / ticks_per_minute. Legacy data: % jitter seconds, / 60.
## Zero when departure_jitter_seconds is 0. Deterministic.
func departure_offset(person_uid: int, minute: int) -> float:
	if departure_jitter_seconds <= 0:
		return 0.0
	if pace_active and lifts != null and lifts.loaded:
		var tpm: int = lifts.steps_per_minute()
		return float(SimHash.hash_range(rng_seed, person_uid, minute, 7919, tpm)) / float(tpm)
	return float(SimHash.hash_range(rng_seed, person_uid, minute, 7919, departure_jitter_seconds)) / 60.0


## Absolute minute (since day 0, 00:00) at which a person's scheduled event fires.
func event_minute(person_uid: int, day: int, slot: int, entry: ScheduleEntry) -> int:
	return day * minutes_per_day + entry.base + jitter(person_uid, day, slot, entry.span)


## Persons per minute one stairs piece (2 floors) moves: capacity / (floors_per_piece * climb_min_floor) (FE1).
func stairs_flow_per_min() -> float:
	return float(stairs_capacity) / (2.0 * climb_minutes_per_floor)


## Persons per minute one escalator piece moves (FE1).
func escalator_flow_per_min() -> float:
	return float(escalator_capacity) / (2.0 * escalator_climb_min_floor)
