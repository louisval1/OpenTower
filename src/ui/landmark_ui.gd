class_name LandmarkUi
extends RefCounted
## Pure rule and formatting helpers for the M7 Tower report Landmark checklist and ceremony card
## (spec m7-endgame 3.5 and 11 B2). No nodes and no state: every function takes plain values.

## Row id of the Sky Lobby count.
const ROW_LOBBIES: StringName = &"landmark_lobbies"
## Row id of the Content streak.
const ROW_CONTENT: StringName = &"landmark_content"
## Row id of the Sky Garden with Express stop.
const ROW_GARDEN: StringName = &"landmark_garden"
## Row id of the tier V requirement.
const ROW_TIER: StringName = &"landmark_tier"
## Row id of the Size requirement.
const ROW_SIZE: StringName = &"landmark_size"


## Checklist rows {id, label, ok} in spec order. Needs come from PrestigeConfig (landmark_*), values from the sim.
## `size` is the latest census total.
static func checklist_rows(lobbies: int, lobbies_need: int, streak: int, streak_need: int, content_pct: int,
		garden_ok: bool, garden_floor: int, tier: int, size: int, size_need: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append({"id": ROW_LOBBIES, "label": "Sky Lobbies %d / %d" % [lobbies, lobbies_need],
			"ok": lobbies >= lobbies_need})
	rows.append({"id": ROW_CONTENT, "label": "Content %d percent streak %d / %d" % [content_pct, mini(streak, 99), streak_need],
			"ok": streak >= streak_need})
	rows.append({"id": ROW_GARDEN, "label": "Sky Garden floor %d+ with Express stop" % garden_floor, "ok": garden_ok})
	rows.append({"id": ROW_TIER, "label": "Tier V held", "ok": tier >= 5})
	rows.append({"id": ROW_SIZE, "label": "Size %s (now %s)" % [thousands(size_need), thousands(size)],
			"ok": size >= size_need})
	return rows


## Checklist rows read from the live sim and its prestige config.
static func rows_for(sim: Simulation) -> Array[Dictionary]:
	var pc: PrestigeConfig = sim.prestige
	var ts: TierState = sim.tier_state
	var size: int = int(sim.last_census().get("total", 0))
	return checklist_rows(sim.sky_lobby_count(), pc.landmark_sky_lobbies, ts.landmark_count, pc.landmark_hold_quarters,
			roundi(pc.landmark_content * 100.0), sim.garden_ok(), pc.landmark_garden_min_floor, ts.current, size,
			roundi(pc.landmark_size))


## Id of the first unmet row, &"" when all are met.
static func first_unmet(rows: Array[Dictionary]) -> StringName:
	for r: Dictionary in rows:
		if not bool(r["ok"]):
			return r["id"] as StringName
	return &""


## BBCode lines for the report: "[x]" or "[ ]" marks, the first unmet row prefixed "> " (as the tier rows do)
## and coloured `unmet_color`; met rows use `ok_color`.
static func report_bbcode(rows: Array[Dictionary], ok_color: String, unmet_color: String) -> String:
	var hot: StringName = first_unmet(rows)
	var t: String = ""
	for r: Dictionary in rows:
		var ok: bool = bool(r["ok"])
		var line: String = "%s %s" % ["[x]" if ok else "[ ]", TranslationServer.translate(String(r["label"]))]
		if r["id"] == hot:
			line = "> " + line
		t += "[color=%s]%s[/color]\n" % [ok_color if ok else unmet_color, line]
	return t


## "9500" -> "9,500".
static func thousands(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## Final statistics lines for the ceremony card: time taken in days, peak population, quarters played.
static func final_stats(days: int, peak_population: int, quarters: int) -> Array[String]:
	return [
		"Time taken: %d days" % days,
		"Peak population: %s" % thousands(peak_population),
		"Quarters: %d" % quarters,
	]


## True when the ceremony card should open: the sim announced it and this session has not shown it yet.
static func should_show(already_shown: bool) -> bool:
	return not already_shown
