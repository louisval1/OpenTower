class_name HudFormat
extends RefCounted
## Text formatting helpers shared by the HUD and the build controller.


## Formats an amount as "$1,234,567" ("-$500" when negative).
static func money(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if value < 0 else "") + "$" + digits + out


## Describes a footprint in metres and floors, e.g. "9 m x 1 floor" (1 cell = 1 m).
static func size_text(width_cells: int, floors_tall: int) -> String:
	return "%d m x %d floor%s" % [width_cells, floors_tall, "" if floors_tall == 1 else "s"]


## Clock line for the top bar, e.g. "Day 4  06:05  Weekday". `day` is the sim's 0-based day
## index; the player sees it 1-based.
static func clock_line(day: int, minute_of_day: int, weekend: bool) -> String:
	return "Day %d  %02d:%02d  %s" % [day + 1, minute_of_day / 60, minute_of_day % 60,
			"Weekend" if weekend else "Weekday"]


## Quarter label for the top bar; `quarter` is the sim's 0-based index, shown 1-based ("Q1").
static func quarter_label(quarter: int) -> String:
	return "Q%d" % (quarter + 1)


## Speed button caption: "||" for pause, "1x", "3x", "10x".
static func speed_label(speed: int) -> String:
	return "||" if speed == 0 else "%dx" % speed


## Signed money for ledger lines: "+$1,200" / "-$300" / "$0".
static func signed_money(value: int) -> String:
	if value > 0:
		return "+" + money(value)
	return money(value)


## Quarter-settlement lines (one per entry), ending with the net line.
static func ledger_lines(ledger: Ledger) -> PackedStringArray:
	return PackedStringArray([
		"Rent  %s" % signed_money(ledger.rent),
		"Snack sales  %s" % signed_money(ledger.snack_sales),
		"Apartment sales  %s" % signed_money(ledger.apartment_sales),
		"Upkeep  %s" % signed_money(-ledger.upkeep),
		"Net  %s" % signed_money(ledger.net()),
	])


## Lower-case grade word for the inspector line.
static func grade_name(grade: FacilityState.Grade) -> String:
	match grade:
		FacilityState.Grade.GREEN: return "green"
		FacilityState.Grade.AMBER: return "amber"
		FacilityState.Grade.RED: return "red"
	return "grey"


## Comparable stress-point scores per cause for a state's counters (current quarter, or the
## last settled quarter when nothing has accrued yet). Keys are the display words.
static func cause_scores(state: FacilityState, wait_rate: float, failed_penalty: float) -> Dictionary:
	var c: Dictionary = state.causes()
	if float(c["wait_minutes"]) + float(c["long_stress"]) + float(c["crowd_stress"]) \
			+ float(c["failed_trips"]) <= 0.0:
		c = state.last_causes if not state.last_causes.is_empty() else c
	return {
		"waiting": wait_rate * float(c.get("wait_minutes", 0.0)),
		"long trips": float(c.get("long_stress", 0.0)),
		"crowding": float(c.get("crowd_stress", 0.0)),
		"failed trips": failed_penalty * float(c.get("failed_trips", 0)),
	}


## Highest-scoring cause word, or "" when every score is zero. Ties go to the earlier key.
static func top_cause(scores: Dictionary) -> String:
	var best := ""
	var best_v := 0.0
	for k: String in scores:
		if float(scores[k]) > best_v:
			best_v = float(scores[k])
			best = k
	return best


## Inspector line, e.g. "Office Suite: green, 6 tenants, avg stress 22, top cause: waiting".
## `avg_stress` is the mean current stress of the tenants (the caller reads it from the sim);
## `scores` is cause_scores(). A tenant facility without tenants shows its vacancy reason instead.
## When the top cause is failed trips on a red/amber facility the cause leads and a zero average
## stress is omitted: "Office Suite: red, 6 tenants, can't reach their floor (failed trips)".
## `has_tenants` is false for facilities that never house tenants (Snack Bar): they show
## "Snack Bar: grey, served 12 of 14 visits this quarter" (or "no evaluation yet" before any).
static func facility_line(display_name: String, state: FacilityState, avg_stress: float,
		scores: Dictionary, has_tenants: bool = true) -> String:
	if not has_tenants:
		var visits: int = state.served + state.turned_away
		if visits > 0:
			return "%s: %s, served %d of %d visits this quarter" % [display_name,
					grade_name(state.grade), state.served, visits]
		if state.grade == FacilityState.Grade.GREY:
			return "%s: grey, no evaluation yet" % display_name
		return "%s: %s, no visits yet this quarter" % [display_name, grade_name(state.grade)]
	if not state.occupied and state.tenants.is_empty() and state.status_text() != "":
		return "%s: %s, %s" % [display_name, grade_name(state.grade), state.status_text()]
	var n: int = state.tenants.size()
	var head := "%s: %s, %d tenant%s" % [display_name, grade_name(state.grade), n,
			"" if n == 1 else "s"]
	var cause: String = top_cause(scores)
	var stress: int = roundi(avg_stress)
	if cause == "failed trips" and state.grade in [FacilityState.Grade.RED, FacilityState.Grade.AMBER]:
		head += ", can't reach their floor (failed trips)"
		return head + (", avg stress %d" % stress if stress != 0 else "")
	return head + ", avg stress %d" % stress + (", top cause: " + cause if cause != "" else "")


# --- Milestone 3: lifts ------------------------------------------------------------------

## Overlay band letters, indexed like LiftSystem.Level (grey, green, yellow, orange, red).
const WAIT_LETTERS: Array[String] = ["-", "G", "Y", "O", "R"]


## Player-facing lift mode name ("normal", "up_peak", "down_peak").
static func mode_label(mode: String) -> String:
	match mode:
		"normal": return "Normal"
		"up_peak": return "Up-peak"
		"down_peak": return "Down-peak"
	return mode.capitalize()


## Player-facing time-block name, e.g. "weekday_morning" -> "Weekday morning".
static func block_label(block_id: String) -> String:
	return block_id.replace("_", " ").capitalize() if block_id != "" else ""


## Wait in seconds as text: "45 s", "2 min 05 s"; "no data" when negative (nobody boarded).
static func wait_text(seconds: float) -> String:
	if seconds < 0.0:
		return "no data"
	var s: int = roundi(seconds)
	if s < 60:
		return "%d s" % s
	return "%d min %02d s" % [s / 60, s % 60]


## Overlay band for a mean wait: 0 = no data, 1..4 = below each threshold, then the worst band.
## `thresholds` are the three ascending seconds values (spec: 30, 60, 120).
static func wait_level(seconds: float, thresholds: Array[float]) -> int:
	if seconds < 0.0:
		return 0
	for i: int in range(thresholds.size()):
		if seconds < thresholds[i]:
			return i + 1
	return thresholds.size() + 1


## Legend caption for a band, e.g. "G  < 30 s", "R  >= 120 s", "-  no boardings".
static func wait_band_text(level: int, thresholds: Array[float]) -> String:
	var letter: String = WAIT_LETTERS[clampi(level, 0, WAIT_LETTERS.size() - 1)]
	if level <= 0 or thresholds.size() < 3:
		return "%s  no boardings" % letter
	if level == 1:
		return "%s  < %d s" % [letter, roundi(thresholds[0])]
	if level > thresholds.size():
		return "%s  >= %d s" % [letter, roundi(thresholds[thresholds.size() - 1])]
	return "%s  %d-%d s" % [letter, roundi(thresholds[level - 2]), roundi(thresholds[level - 1])]


## Compact stop list: "All 25 floors" or "13 of 25 floors: 0, 2, 4, 6-8" (runs of 3+ collapse).
## `stops` are absolute floors inside lo..hi; the list is shortened with "..." past 8 entries.
static func stop_summary(stops: Array[int], lo: int, hi: int) -> String:
	var total: int = hi - lo + 1
	var sorted: Array[int] = stops.duplicate()
	sorted.sort()
	if sorted.size() >= total:
		return "All %d floors" % total
	var parts: PackedStringArray = PackedStringArray()
	var i: int = 0
	while i < sorted.size():
		var j: int = i
		while j + 1 < sorted.size() and sorted[j + 1] == sorted[j] + 1:
			j += 1
		if j - i >= 2:
			parts.append("%d-%d" % [sorted[i], sorted[j]])
		else:
			for k: int in range(i, j + 1):
				parts.append(str(sorted[k]))
		i = j + 1
	var text: String = ", ".join(parts.slice(0, 8))
	if parts.size() > 8:
		text += ", ..."
	return "%d of %d floors: %s" % [sorted.size(), total, text]


## Departure wait caption: "10 s" or "0 s (leaves at once)".
static func depart_text(seconds: int) -> String:
	return "0 s (leaves at once)" if seconds == 0 else "%d s" % seconds


## Spec FL1: estimated round trip of one car in seconds. `height` = floors between lowest and highest
## stop, `stop_count` = number of stops.
static func round_trip_s(height: int, stop_count: int, floor_s: float, door_s: float, depart_s: float) -> float:
	var t_stop: float = 2.0 * door_s + depart_s
	return 2.0 * height * floor_s + 2.0 * maxi(stop_count - 1, 0) * t_stop


## Spec FL1: mean wait at a stop = half the headway, RT / (2 N). 0 when there are no cars.
static func est_wait_s(round_trip: float, cars: int) -> float:
	return round_trip / (2.0 * cars) if cars > 0 else 0.0


## Spec FL3 (design aid only): persons per minute = N * capacity * fill / (RT / 60).
static func throughput_per_min(cars: int, capacity: int, fill: float, round_trip: float) -> float:
	if round_trip <= 0.0:
		return 0.0
	return cars * capacity * fill / (round_trip / 60.0)


## Message after a car-count change: "Added 2 cars for $16,000", "Removed 1 car, refund $4,000".
static func car_change_text(delta: int, car_cost: int, refund_ratio: float) -> String:
	var n: int = absi(delta)
	var noun: String = "car" if n == 1 else "cars"
	if delta > 0:
		return "Added %d %s for %s" % [n, noun, money(n * car_cost)]
	if delta < 0:
		return "Removed %d %s, refund %s" % [n, noun, money(floori(n * car_cost * refund_ratio))]
	return ""
