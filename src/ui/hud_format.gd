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
## `scores` is cause_scores(). A facility without tenants shows its vacancy reason instead.
static func facility_line(display_name: String, state: FacilityState, avg_stress: float,
		scores: Dictionary) -> String:
	if not state.occupied and state.tenants.is_empty() and state.status_text() != "":
		return "%s: %s, %s" % [display_name, grade_name(state.grade), state.status_text()]
	var n: int = state.tenants.size()
	var line := "%s: %s, %d tenant%s, avg stress %d" % [display_name, grade_name(state.grade), n,
			"" if n == 1 else "s", roundi(avg_stress)]
	var cause: String = top_cause(scores)
	return line + (", top cause: " + cause if cause != "" else "")
