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


## Short clock for narrow top bars: "Day 4  06:05" (no weekday word; the weekend flag adds a trailing "*").
static func clock_short(day: int, minute_of_day: int, weekend: bool) -> String:
	return "Day %d  %02d:%02d%s" % [day + 1, minute_of_day / 60, minute_of_day % 60, " *" if weekend else ""]


## Quarter label for the top bar; `quarter` is the sim's 0-based index, shown 1-based ("Q1").
static func quarter_label(quarter: int) -> String:
	return "Q%d" % (quarter + 1)


## Speed multiplier relative to the default speed as text: "0.25", "1", "2", "4" (two-clock-pace section 3).
static func speed_multiplier_text(speed: int, default_speed: int) -> String:
	var m: float = float(speed) / float(maxi(default_speed, 1))
	return str(roundi(m)) if is_equal_approx(m, roundf(m)) else String.num(m, 2)


## Speed word: "Pause", "Slow" (below the default), "Normal" (the default), "Fast" (x2), "Very fast" (faster).
static func speed_name(speed: int, default_speed: int) -> String:
	if speed <= 0:
		return "Pause"
	var m: float = float(speed) / float(maxi(default_speed, 1))
	if m < 0.99:
		return "Slow"
	if m < 1.01:
		return "Normal"
	return "Fast" if m < 2.01 else "Very fast"


## Speed name with its multiplier: "Slow (x0.25)", "Normal (x1)", "Fast (x2)", "Very fast (x4)"; "Pause" at 0.
static func speed_full_name(speed: int, default_speed: int) -> String:
	if speed <= 0:
		return "Pause"
	return "%s (x%s)" % [speed_name(speed, default_speed), speed_multiplier_text(speed, default_speed)]


## Speed button caption: "||" for pause, else the multiplier against the default speed: "x0.25", "x1", "x2", "x4".
static func speed_label(speed: int, default_speed: int = 1) -> String:
	return "||" if speed <= 0 else "x" + speed_multiplier_text(speed, default_speed)


## Speed button tooltip: the speed name and how long one game day lasts in real time at it
## ("Normal (x1): 1 game day = 5 min"). `real_seconds_per_day` is the day length at speed 1.
static func speed_tooltip(speed: int, real_seconds_per_day: float, default_speed: int = 1) -> String:
	if speed <= 0:
		return "Pause (Space)"
	var secs: int = roundi(real_seconds_per_day / float(speed))
	var span: String
	if secs >= 3600:
		span = "%d h %02d min" % [secs / 3600, (secs % 3600) / 60] if secs % 3600 != 0 else "%d h" % (secs / 3600)
	elif secs >= 60:
		span = "%d min %02d s" % [secs / 60, secs % 60] if secs % 60 != 0 else "%d min" % (secs / 60)
	else:
		span = "%d s" % secs
	return "%s: 1 game day = %s" % [speed_full_name(speed, default_speed), span]


## Icon-only speed glyph for the compact top bar: "||" for pause, then one more ">" per speed rank (max 5).
static func speed_glyph(speed: int, rank: int) -> String:
	return "||" if speed == 0 else ">".repeat(clampi(rank, 1, 5))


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
		scores: Dictionary, has_tenants: bool = true, now_minute: int = -1) -> String:
	if not has_tenants:
		var visits: int = state.served + state.turned_away
		if visits > 0:
			return "%s: %s, served %d of %d visits this quarter" % [display_name,
					grade_name(state.grade), state.served, visits]
		if state.grade == FacilityState.Grade.GREY:
			return "%s: grey, no evaluation yet" % display_name
		return "%s: %s, no visits yet this quarter" % [display_name, grade_name(state.grade)]
	if not state.occupied and state.tenants.is_empty() and state.status_text(now_minute) != "":
		return "%s: %s, %s" % [display_name, grade_name(state.grade), state.status_text(now_minute)]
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
static func depart_text(seconds: float) -> String:
	if seconds <= 0.0:
		return "0 s (leaves at once)"
	return "%d s" % roundi(seconds) if is_equal_approx(seconds, roundf(seconds)) else "%.1f s" % seconds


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


# --- Milestone 4: prestige tiers and Tower report ------------------------------------------

const ROMAN: Array[String] = ["-", "I", "II", "III", "IV", "V"]


## Top-bar badge text: "Tier II" (tiers 1 to 5; anything else is clamped).
static func tier_badge(tier: int) -> String:
	return "Tier %s" % ROMAN[clampi(tier, 1, 5)]


## Badge tooltip: "Holding 1 of 2 quarters toward Tier III" or "Top tier reached".
static func tier_tooltip(progress: Dictionary) -> String:
	if int(progress.get("next_tier", 0)) <= 0:
		return "Top tier reached"
	return "Holding %d of %d quarters toward %s" % [int(progress["hold_count"]), int(progress["hold_needed"]),
			tier_badge(int(progress["next_tier"]))]


## Fraction of met requirement rows, 0..1 (the badge progress bar); 1 when maxed or no rows.
static func tier_meter_fraction(progress: Dictionary) -> float:
	var rows: Array = progress.get("rows", [])
	if int(progress.get("next_tier", 0)) <= 0 or rows.is_empty():
		return 1.0
	var met: int = 0
	for r: Dictionary in rows:
		if bool(r["met"]):
			met += 1
	return float(met) / float(rows.size())


## Colour-independent status marker: green "OK", amber "NEAR", red "NO" (shown with the colour).
## Shaped jewel marks (circle, diamond, triangle): the shape carries the status, colour only reinforces it.
const JEWEL_OK := "\u25CF"
const JEWEL_NEAR := "\u25C6"
const JEWEL_NO := "\u25B2"
const JEWEL_LOST := "\u25A0"
const JEWEL_PENDING := "\u25CB"


static func status_mark(status: String) -> String:
	match status:
		"green": return JEWEL_OK
		"amber": return JEWEL_NEAR
	return JEWEL_NO


## Value text for a requirement row: size as a count, content and mix as percent, wait in seconds,
## build items as "built" / "missing". `value` is a row's current or target; `na` shows "n/a".
## `pace_g` is game seconds per screen second (SimConfig.pace_g when pace is active, else 1): the wait gate is
## stored in game seconds and shown in screen seconds (one decimal) when pace_g > 1 (quick-spec D1d).
static func requirement_value(row_id: String, value: float, na: bool = false, pace_g: float = 1.0) -> String:
	if na:
		return "n/a"
	if row_id.begins_with("build:"):
		return "built" if value >= 1.0 else "missing"
	match row_id:
		"content", "mix": return "%d%%" % roundi(value * 100.0)
		"wait":
			if pace_g > 1.0:
				return "%.1f s" % (value / pace_g)
			return "%d s" % roundi(value)
	return "%d" % roundi(value)


## One requirement line: "\u25CF Population 120 / 100" ("<=" for lower-is-better rows).
static func requirement_line(row: Dictionary, pace_g: float = 1.0) -> String:
	var id: String = String(row["id"])
	var label: String = String(row["label"])
	if id.begins_with("build:"):
		return "%s Build: %s - %s" % [status_mark(String(row["status"])), label,
				requirement_value(id, float(row["current"]))]
	var cmp: String = "/" if bool(row["higher_is_better"]) else "max"
	return "%s %s %s %s %s" % [status_mark(String(row["status"])), label,
			requirement_value(id, float(row["current"]), bool(row["na"]), pace_g), cmp,
			requirement_value(id, float(row["target"]), false, pace_g)]


## Hint naming the nearest unmet row, or "" when none: "Nearest: Peak wait (s)".
static func nearest_unmet_text(progress: Dictionary) -> String:
	var id: String = String(progress.get("nearest_unmet", ""))
	if id == "":
		return ""
	for r: Dictionary in progress.get("rows", []):
		if String(r["id"]) == id:
			return "Nearest: %s" % String(r["label"])
	return "Nearest: %s" % id


## Population by role lines from a census dict (worker, resident, guest, visitor), staff excluded.
static func population_lines(census: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for k: String in ["worker", "resident", "guest", "visitor"]:
		out.append("%s: %d" % [k.capitalize(), int(census.get(k, 0))])
	return out


## Banner text for an award: "Tier III reached, grant $50,000".
static func tier_banner(tier: int, grant: int) -> String:
	return "%s reached, grant %s" % [tier_badge(tier), money(grant)]


# --- Milestone 4: finance report and hotel line --------------------------------------------

## Compact money for graph axes: "$0", "$500", "$12k", "$1.5k", "-$2.5M".
static func money_short(value: int) -> String:
	var a: int = absi(value)
	var sign_s: String = "-" if value < 0 else ""
	if a >= 1000000:
		return "%s$%sM" % [sign_s, _trim_num(float(a) / 1000000.0)]
	if a >= 1000:
		return "%s$%sk" % [sign_s, _trim_num(float(a) / 1000.0)]
	return "%s$%d" % [sign_s, a]


static func _trim_num(v: float) -> String:
	var s: String = "%.1f" % v
	return s.substr(0, s.length() - 2) if s.ends_with(".0") else s


## Round axis for a graph covering [lo, hi] (zero is always included). Returns
## {lo, hi, step} with lo and hi multiples of step (1, 2 or 5 times a power of ten).
static func nice_axis(lo: int, hi: int, target_ticks: int = 4) -> Dictionary:
	var l: int = mini(lo, 0)
	var h: int = maxi(hi, 0)
	if l == 0 and h == 0:
		h = 1000
	var raw: float = float(h - l) / float(maxi(target_ticks, 1))
	var mag: float = pow(10.0, floorf(log(raw) / log(10.0)))
	var step: int = 1
	for m: float in [1.0, 2.0, 5.0, 10.0]:
		step = maxi(1, roundi(m * mag))
		if float(step) >= raw:
			break
	return {"lo": floori(float(l) / step) * step, "hi": ceili(float(h) / step) * step, "step": step}


## The last `max_quarters` ledgers, oldest first.
static func finance_window(ledgers: Array, max_quarters: int = 12) -> Array:
	var n: int = ledgers.size()
	return ledgers.slice(maxi(0, n - max_quarters)) if max_quarters > 0 else ledgers.duplicate()


## Rows of one ledger: [{label, text, kind}], kind "head" (text ""), "row" or "total".
## Income lines carry +, cost lines -, a refund + (spec FF1; grants are apart from net).
static func finance_rows(ledger: Ledger) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"label": "Income", "text": "", "kind": "head"})
	out.append({"label": "Rent", "text": signed_money(ledger.rent), "kind": "row"})
	out.append({"label": "Snack sales", "text": signed_money(ledger.snack_sales), "kind": "row"})
	out.append({"label": "Apartment sales", "text": signed_money(ledger.apartment_sales), "kind": "row"})
	out.append({"label": "Hotel stays", "text": signed_money(ledger.hotel_stays), "kind": "row"})
	out.append({"label": "Costs", "text": "", "kind": "head"})
	out.append({"label": "Upkeep", "text": signed_money(-ledger.upkeep), "kind": "row"})
	out.append({"label": "Construction spent", "text": signed_money(-ledger.construction_spent), "kind": "row"})
	out.append({"label": "Construction refunded", "text": signed_money(ledger.construction_refunded), "kind": "row"})
	out.append({"label": "Net", "text": signed_money(ledger.total_net()), "kind": "total"})
	out.append({"label": "Grants", "text": signed_money(ledger.grants), "kind": "row"})
	out.append({"label": "Closing funds", "text": money(ledger.closing_funds), "kind": "total"})
	return out


## Staff ledger view rows from `Settlement.staff_split()`: the total, then one line per trade.
## Trades with no facility yet (technical, service) are labelled, not hidden. Display only.
static func staff_rows(split: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"label": "Staff cost now, per quarter", "text": signed_money(-int(split.get("total", 0))), "kind": "total"})
	var names: Dictionary = {"technical": "Technical (no office yet)", "cleaning": "Cleaning",
			"security": "Security", "service": "Service (no desks yet)"}
	for t: String in Settlement.STAFF_TRADES:
		out.append({"label": names[t], "text": signed_money(-int(split.get(t, 0))), "kind": "row"})
	return out


## Same rows as plain lines: "Rent  +$1,200"; headings alone.
static func finance_lines(ledger: Ledger) -> PackedStringArray:
	var out := PackedStringArray()
	for r: Dictionary in finance_rows(ledger):
		out.append(String(r["label"]) if r["kind"] == "head" else "%s  %s" % [r["label"], r["text"]])
	return out


## Trend arrow of ledgers[index] vs the quarter before: 1, 0, -1 (0 for the first quarter).
static func finance_trend(ledgers: Array, index: int, flat_band: float) -> int:
	if index <= 0 or index >= ledgers.size():
		return 0
	return Settlement.trend((ledgers[index] as Ledger).total_net(), (ledgers[index - 1] as Ledger).total_net(), flat_band)


## Colour-independent trend text: "^ Up", "v Down", "- Flat".
static func trend_text(direction: int) -> String:
	if direction > 0:
		return "^ Up"
	return "v Down" if direction < 0 else "- Flat"


## Heading for a selected quarter: "Q3 net -$88,000   ^ Up (vs Q2)", or "Q1 net $0   - Flat" for the first.
static func finance_heading(ledgers: Array, index: int, flat_band: float) -> String:
	if index < 0 or index >= ledgers.size():
		return "No closed quarters yet"
	var l: Ledger = ledgers[index]
	var s: String = "Q%d net %s   %s" % [l.quarter + 1, signed_money(l.total_net()),
			trend_text(finance_trend(ledgers, index, flat_band))]
	if index > 0:
		s += " (vs Q%d)" % ((ledgers[index - 1] as Ledger).quarter + 1)
	return s


## Quarter-to-date line from the open ledger: "Q4 to date: income $x, costs $y, net +$z".
static func to_date_line(quarter: int, ledger: Ledger) -> String:
	return "Q%d to date: income %s, costs %s, net %s" % [quarter + 1, money(ledger.income_total()),
			money(ledger.costs_total()), signed_money(ledger.total_net())]


## Hotel line for the Tower report: "Hotel: 12 guests, 3 dirty rooms, 1 unreachable".
static func hotel_line(guests: int, dirty: int, unservable: int) -> String:
	return "Hotel: %d guest%s, %d dirty room%s, %d unreachable" % [guests, "" if guests == 1 else "s",
			dirty, "" if dirty == 1 else "s", unservable]


# --- M5 rent level and neighbour text (spec m5 3.8, 3.9, section 10 B2) ---------------------

## Display name of a rent level: "Low", "Normal", "High" (unknown ids are capitalised).
static func rent_level_name(level: String) -> String:
	return level.capitalize()


## Colourblind-safe button caption: the name plus a text marker ("Low -", "Normal =", "High +"), "* " when selected.
static func rent_button_text(level: String, selected: bool) -> String:
	var mark: String = {"low": "-", "normal": "=", "high": "+"}.get(level, "") as String
	return "%s%s %s" % ["* " if selected else "", rent_level_name(level), mark]


## Effect line from the rent_levels.json row: "Rent x1.30, start stress +10, demand x0.80".
static func rent_effect_text(income: float, start_stress: float, demand: float) -> String:
	return "Rent x%.2f, start stress %s, demand x%.2f" % [income, _signed_num(start_stress), demand]


## Message for a refused set_rent_level (sim returns false): "Cannot set rent level: this facility earns no rent".
static func rent_fail_text(level: String) -> String:
	return "Cannot set rent level %s: this facility earns no rent" % rent_level_name(level)


## Neighbour hint lines from Simulation.neighbour_summary(); empty when not active.
## Header "Neighbours: stress +1.8/day, rent x0.96, visits x0.90", then "Dislikes: Recycling Plant -1.5" and
## "Likes: Bistro +0.8" lines. `names` maps def_id -> display name (falls back to the id).
static func neighbour_lines(summary: Dictionary, names: Dictionary = {}) -> PackedStringArray:
	var out := PackedStringArray()
	if not bool(summary.get("active", false)):
		return out
	out.append("Neighbours: stress %s/day, rent x%.2f, visits x%.2f" % [
			_signed_num(float(summary.get("stress_per_day", 0.0))), float(summary.get("rent_mult", 1.0)),
			float(summary.get("visit_mult", 1.0))])
	for key: String in ["dislikes", "likes"]:
		var rows: Array = summary.get(key, []) as Array
		if rows.is_empty():
			continue
		var parts := PackedStringArray()
		for r: Variant in rows:
			var row: Dictionary = r as Dictionary
			var id: String = str(row.get("def_id", ""))
			parts.append("%s %s%.1f" % [str(names.get(id, id)), "-" if key == "dislikes" else "+",
					float(row.get("effect", 0.0))])
		out.append("%s: %s" % [key.capitalize(), ", ".join(parts)])
	return out


static func _signed_num(v: float) -> String:
	var s: String = _trim_num(absf(v))
	return ("-" if v < 0.0 else "+") + s


# --- Milestone 6: problem feed, event orders, Events log (pure; callers pass text through tr()) ----

## Event type -> order buttons {id, label, cost_key}. Ids are the sim's ORDER_* constants; costs live in
## events.json under `cost_key` (0 or missing = free).
const EVENT_ORDERS: Dictionary = {
	"fire": [{"id": FireEvent.ORDER_BRIGADE, "label": "Call brigade", "cost_key": "brigade_cost"}],
	"security_scare": [
		{"id": ScareEvent.ORDER_POLICE, "label": "Call police", "cost_key": "police_cost"},
		{"id": ScareEvent.ORDER_EVACUATE, "label": "Evacuate", "cost_key": ""}],
	"power_cut": [{"id": PowerCutEvent.ORDER_GENERATOR, "label": "Hire generator", "cost_key": "generator_cost"}],
	"critic": [{"id": CriticEvent.ORDER_RUSH, "label": "Rush clean", "cost_key": "rush_clean_cost"}],
	"pests": [{"id": PestEvent.ORDER_EXTERMINATOR, "label": "Call exterminator", "cost_key": "exterminator_cost"}],
}
const EVENT_TYPE_NAMES: Dictionary = {"fire": "Fire", "security_scare": "Security scare", "power_cut": "Power cut",
		"pests": "Pests", "critic": "Critic visit", "time_capsule": "Time capsule"}
const OUTCOME_NAMES: Dictionary = {"handled": "Handled", "lost": "Lost", "found": "Found", "pending": "Pending"}
## Outcome -> text mark so colour is never the only cue.
const OUTCOME_MARKS: Dictionary = {"handled": JEWEL_OK, "lost": JEWEL_LOST, "found": JEWEL_NEAR, "pending": JEWEL_PENDING}


## Severity tag: icon-like mark plus word (never colour alone). 3 urgent, 2 warning, else info.
static func severity_tag(severity: int) -> String:
	if severity >= 3:
		return JEWEL_NO + " URGENT"
	if severity == 2:
		return JEWEL_NEAR + " WARNING"
	return JEWEL_OK + " INFO"


## Name of an event type for display (the raw id when unknown).
static func event_type_name(type: String) -> String:
	return str(EVENT_TYPE_NAMES.get(type, type))


## "in 1h 05m" until `deadline_min`, "now" when due, "" when there is no deadline (-1).
static func countdown_text(deadline_min: int, now_min: int) -> String:
	if deadline_min < 0:
		return ""
	var left: int = deadline_min - now_min
	if left <= 0:
		return "now"
	if left < 60:
		return "in %dm" % left
	return "in %dh %02dm" % [left / 60, left % 60]


## Age of an entry: "now", "12m ago", "3h ago", "2d ago".
static func age_text(created_min: int, now_min: int) -> String:
	var a: int = maxi(0, now_min - created_min)
	if a < 1:
		return "now"
	if a < 60:
		return "%dm ago" % a
	if a < 1440:
		return "%dh ago" % (a / 60)
	return "%dd ago" % (a / 1440)


## One feed row (a `ProblemFeed.ranked()` row): "[!] URGENT  <text_key> x6  in 20m". The text key is
## returned untranslated inside the line; callers may pre-translate it via `headline`.
static func feed_row_text(row: Dictionary, now_min: int, headline: String = "") -> String:
	return severity_tag(int(row.get("severity", 1))) + "  " + feed_row_body(row, now_min, headline)


## Feed row text without the severity tag ("Fire x2  in 20m"): the Attention dock shows the tag as a jewel.
static func feed_row_body(row: Dictionary, now_min: int, headline: String = "") -> String:
	var parts: PackedStringArray = []
	var h: String = headline if headline != "" else str(row.get("text_key", ""))
	var count: int = int(row.get("count", 1))
	if count > 1:
		h += " x%d" % count
	parts.append(h)
	var cd: String = countdown_text(int(row.get("deadline_min", -1)), now_min)
	if cd != "":
		parts.append(cd)
	return "  ".join(parts)


## Badge text: urgent count when any, else the number of entries.
static func feed_badge(urgent: int, total: int) -> String:
	return "%d urgent" % urgent if urgent > 0 else str(total)


## Order button label: "Call brigade (20,000)" or just the label when free.
static func order_button_text(label: String, cost: int) -> String:
	return "%s (%s)" % [label, money(cost)] if cost > 0 else label


## Why an order button is disabled, "" when it can be pressed.
static func order_disabled_reason(cost: int, funds: int, already_ordered: bool) -> String:
	if already_ordered:
		return "Already ordered"
	if cost > funds:
		return "Need %s more" % money(cost - funds)
	return ""


## One Events log row: "Q3  Fire  Floor 12  [OK] Handled  cost 20,000".
static func log_row_text(row: Dictionary, quarter: int) -> String:
	var outcome: String = str(row.get("outcome", "pending"))
	var cost: int = int(row.get("cost_charged", 0))
	return "Q%d  %s  Floor %s  %s %s  cost %s" % [quarter, event_type_name(str(row.get("type", ""))),
			TowerGrid.floor_label(int(row.get("floor", 0))), str(OUTCOME_MARKS.get(outcome, "?")),
			str(OUTCOME_NAMES.get(outcome, outcome)), money(cost)]


## Banner when a major event starts and the sim slowed down; speed_to is the new speed.
static func event_banner(type: String, speed_to: int, default_speed: int = 1) -> String:
	return "%s! Game slowed to %s." % [event_type_name(type), speed_full_name(speed_to, default_speed)]


## 0-based quarter index of an absolute game minute (for the Events log "quarter" column).
static func quarter_of_minute(minute: int, days_per_quarter: int) -> int:
	return maxi(0, minute) / (1440 * maxi(1, days_per_quarter))


# --- Utilities stage B: Shortages tab (rows from Simulation.supply_report()) ----------------------
# English source strings go through TranslationServer (the same path as Hud.complaints_bbcode); the
# feed.shortage.<need> keys are registered by ShortageStrings. Wording is placeholder, writer may polish.

const SHORTAGE_NEED_NAMES: Dictionary = {"meals": "Lunch", "lift": "Lift trips", "clean": "Room cleaning",
		"power": "Power", "water": "Water"}
const SHORTAGE_KIND_NAMES: Dictionary = {"office": "Offices", "apartment": "Apartments", "condo": "Condos", "hotel": "Hotel rooms", "rooms": "Rooms"}
const SHORTAGE_FIX_NAMES: Dictionary = {"snack_bar": "Snack Bar", "lift": "Lift", "cleaning_crew": "Cleaning Crew",
		"power_station": "Power Station", "water_pumphouse": "Water Pumphouse"}
const SHORTAGE_SEVERITY_NAMES: Array[String] = ["OK", "Watch", "Short", "Critical"]


## Severity label: OK, Watch, Short or Critical (out-of-range values clamp).
static func shortage_severity_name(sev: int) -> String:
	return TranslationServer.translate(SHORTAGE_SEVERITY_NAMES[clampi(sev, 0, 3)])


## Need name for a row ("Lunch", "Lift trips", "Room cleaning").
static func shortage_need_name(need_id: String) -> String:
	return TranslationServer.translate(SHORTAGE_NEED_NAMES.get(need_id, need_id.capitalize()))


## "N wanted, M served, K unmet" (the row's amount.unit is not repeated: the need name carries it).
static func shortage_amount_line(row: Dictionary) -> String:
	var a: Dictionary = row.get("amount", {}) as Dictionary
	if String(row.get("class", "")) == "rooms":
		return TranslationServer.translate("shortage.utility.rooms") % [
				shortage_need_name(String(row.get("need_id", ""))), int(a.get("unmet", 0))]
	return TranslationServer.translate("%d wanted, %d served, %d unmet") % [
			int(a.get("demand", 0)), int(a.get("capacity", 0)), int(a.get("unmet", 0))]


static func _floor_span(floors: Array) -> String:
	if floors.is_empty():
		return ""
	var a: String = TowerGrid.floor_label(int(floors[0]))
	var b: String = TowerGrid.floor_label(int(floors[floors.size() - 1]))
	return (TranslationServer.translate("floor %s") % a) if a == b else (TranslationServer.translate("floors %s-%s") % [a, b])


## "Offices, floors 1-4" or "Hotel rooms, floor 3".
static func shortage_affected_line(row: Dictionary) -> String:
	var af: Dictionary = row.get("affected", {}) as Dictionary
	var kind: String = String(af.get("kind", row.get("class", "")))
	var name: String = TranslationServer.translate(SHORTAGE_KIND_NAMES.get(kind, kind.capitalize()))
	var span: String = _floor_span(af.get("floors", []) as Array)
	return name if span == "" else "%s, %s" % [name, span]


## Reach line: "All in reach" or "N out of reach (floors a-b)".
static func shortage_reach_line(row: Dictionary) -> String:
	var n: int = int((row.get("amount", {}) as Dictionary).get("unreach", 0))
	if n <= 0:
		return TranslationServer.translate("All in reach")
	var span: String = _floor_span(row.get("reach_floors", []) as Array)
	var t: String = TranslationServer.translate("%d out of reach") % n
	return t if span == "" else "%s (%s)" % [t, span]


## "Build: Snack Bar". `build_name` overrides the built-in name table (e.g. the catalog display name).
static func shortage_fix_line(row: Dictionary, build_name: String = "") -> String:
	var id: String = String((row.get("fix", {}) as Dictionary).get("build_id", ""))
	var n: String = build_name if build_name != "" else TranslationServer.translate(SHORTAGE_FIX_NAMES.get(id, id.capitalize()))
	return TranslationServer.translate("Build: %s") % n


## "Getting worse", "Getting better" or "Steady".
static func shortage_trend_text(trend: String) -> String:
	match trend:
		"worse": return TranslationServer.translate("Getting worse")
		"better": return TranslationServer.translate("Getting better")
	return TranslationServer.translate("Steady")


## Trend arrow glyph in plain ASCII so the font always has it: "^" worse, "v" better, "=" steady.
static func shortage_trend_mark(trend: String) -> String:
	return "^" if trend == "worse" else ("v" if trend == "better" else "=")


## "Since day 4".
static func shortage_since_text(day: int) -> String:
	return TranslationServer.translate("Since day %d") % day


## "Caused by: Lift trips" or "" when the row has no root cause above it.
static func shortage_caused_by_line(row: Dictionary) -> String:
	var c: String = String(row.get("caused_by", ""))
	return "" if c == "" else TranslationServer.translate("Caused by: %s") % shortage_need_name(c)


## Friendly empty state, [title, body].
static func shortage_empty_text() -> PackedStringArray:
	return PackedStringArray([TranslationServer.translate("No shortages"),
			TranslationServer.translate("Every need is being met.")])


## Display order and indent for the Shortages tab: [{row: Dictionary, indent: bool}]. A row with caused_by
## follows the first row of that need (indented); with no such row above it, it stays top level. Capped at `max_rows`.
static func shortage_layout(rows: Array, max_rows: int = 8) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used: Dictionary = {}
	var need_ids: Dictionary = {}
	for r: Variant in rows:
		need_ids[String((r as Dictionary).get("need_id", ""))] = true
	for i: int in rows.size():
		var r: Dictionary = rows[i] as Dictionary
		var cb: String = String(r.get("caused_by", ""))
		if used.has(i) or (cb != "" and need_ids.has(cb)):
			continue
		out.append({"row": r, "indent": false})
		used[i] = true
		for j: int in rows.size():
			var d: Dictionary = rows[j] as Dictionary
			if not used.has(j) and String(d.get("caused_by", "")) == String(r.get("need_id", "")) and String(r.get("caused_by", "")) == "":
				out.append({"row": d, "indent": true})
				used[j] = true
	return out.slice(0, max_rows)
