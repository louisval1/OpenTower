class_name BalanceMetrics
extends RefCounted
## Per-quarter metric schema and CSV formatting for the balance simulator (spec section 3).
## Deviation from the spec: `wall_ms` is NOT a CSV column (it would make quarters.csv non-deterministic);
## per-quarter wall time goes to summary.json `wall_ms_per_quarter`.

const FIXED_COLUMNS: Array[String] = [
	"q", "population", "pop_worker", "pop_resident", "pop_guest", "pop_visitor", "live_population",
	"size_gate", "funds", "closing_funds", "rent", "sales", "hotel", "grants", "upkeep", "construction",
	"income", "expense", "net", "content", "wait_s", "mix", "tier", "awarded_q", "hold_count", "qualifies",
	"build_met", "lift_wait_max_s", "lift_wait_mean_s", "red_count", "amber_count", "green_count",
	"grey_count", "negative_funds", "floors", "shafts", "cars",
	"unmet", "fac_stress", "fac_service", "fac_score",
	# 03-economy s8 ledger columns that are measurable today (the rest wait for later stages, see tools/balance docs).
	"recurring_income", "staff_clean", "staff_security",
]
const TAIL_COLUMNS: Array[String] = ["rebuilds", "idle_rich", "actions", "critic_floor", "critic_room_state", "critic_good", "dirty_count", "gate_wait_s",
		"landmark_count", "landmark_achieved", "sky_lobby_count", "garden_ok", "util_unserved",
		# Cumulative event counters (observation only): started total and per type, ended, lost, rooms destroyed.
		"ev_started", "ev_fire", "ev_scare", "ev_power_cut", "ev_pests", "ev_critic", "ev_ended", "ev_lost", "ev_destroyed",
		# Utility expansions the bot finished (second plant + shaft + risers + trunk), cumulative.
		"util_expansions"]


## Report quarter for a `quarter_settled` argument: the value itself (0-indexed, tier-3 test convention).
static func report_quarter(quarter: int) -> int:
	return quarter


## Column order: fixed fields, then `n_<id>` for each facility id (sorted), then bot counters.
static func columns(facility_ids: Array[String]) -> Array[String]:
	var ids: Array[String] = facility_ids.duplicate()
	ids.sort()
	var out: Array[String] = FIXED_COLUMNS.duplicate()
	for id: String in ids:
		out.append("n_" + id)
	out.append_array(TAIL_COLUMNS)
	return out


## One CSV value: floats with 3 decimals, bools 0/1, everything else str(); missing -> -1.
static func format_value(v: Variant) -> String:
	if v is float:
		return "%.3f" % v
	if v is bool:
		return "1" if v else "0"
	if v == null:
		return "-1"
	return str(v)


## Header line (no trailing newline).
static func header(cols: Array[String]) -> String:
	return ",".join(cols)


## Row line for a metrics dictionary, in column order (no quotes, no trailing newline).
static func row_line(cols: Array[String], row: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for c: String in cols:
		parts.append(format_value(row.get(c, -1)))
	return ",".join(parts)
