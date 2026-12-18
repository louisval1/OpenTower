class_name SupplyDemandConfig
extends RefCounted
## Numbers from assets/data/supply_demand.json. Spec: design/quick-specs/utilities-b-supply-demand.md.
## A config built without data is "disabled" (`loaded` false): the simulation then counts nothing.

const DEFAULT_PATH: String = "res://assets/data/supply_demand.json"
const NEEDS: Array[String] = ["meals", "lift", "clean"]

var loaded: bool = false
var enabled: bool = true
var productivity_enabled: bool = true
var fill_alpha: float = 0.5
var need_grace_days: int = 3
var ramp_days: int = 4
var watch_fill: float = 0.9
var stress_per_u: float = 30.0
var svc_pen_per_u: float = 40.0
var prod_loss_max: float = 0.15
var rent_mult_floor: float = 0.85
var shortage_stress_cap: float = 25.0
var report_rows_max: int = 8
var sev_ok_min: float = 0.9
var sev_short_below: float = 0.6
var sev_critical_below: float = 0.3
var weights: Dictionary = {}  ## consumer kind -> {need -> weight}
var lift_wait_ok_minutes: float = 3.0
var clean_ok_minutes: int = 480
var lift_in_effects: bool = false
var min_demand_per_day: int = 1
var exclude_event_blocked: bool = true
var count_out_of_reach_in_effects: bool = false
var errors: Array[String] = []  ## Validation problems; empty when the data is usable.


static func load_default() -> SupplyDemandConfig:
	return load_from_file(DEFAULT_PATH)


static func load_from_file(path: String = DEFAULT_PATH) -> SupplyDemandConfig:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("SupplyDemandConfig: cannot read %s" % path)
		return SupplyDemandConfig.new()
	return from_dict(parsed as Dictionary)


static func from_dict(d: Dictionary) -> SupplyDemandConfig:
	var c := SupplyDemandConfig.new()
	c.loaded = true
	c.enabled = bool(d.get("enabled", c.enabled))
	c.productivity_enabled = bool(d.get("productivity_enabled", c.productivity_enabled))
	c.fill_alpha = float(d.get("fill_alpha", c.fill_alpha))
	c.need_grace_days = int(d.get("need_grace_days", c.need_grace_days))
	c.ramp_days = int(d.get("ramp_days", c.ramp_days))
	c.watch_fill = float(d.get("watch_fill", c.watch_fill))
	c.stress_per_u = float(d.get("stress_per_U", c.stress_per_u))
	c.svc_pen_per_u = float(d.get("svc_pen_per_U", c.svc_pen_per_u))
	c.prod_loss_max = float(d.get("prod_loss_max", c.prod_loss_max))
	c.rent_mult_floor = float(d.get("rent_mult_floor", c.rent_mult_floor))
	c.shortage_stress_cap = float(d.get("shortage_stress_cap", c.shortage_stress_cap))
	c.report_rows_max = int(d.get("report_rows_max", c.report_rows_max))
	var sv: Dictionary = d.get("severity", {}) as Dictionary
	c.sev_ok_min = float(sv.get("ok_min", c.sev_ok_min))
	c.sev_short_below = float(sv.get("short_below", c.sev_short_below))
	c.sev_critical_below = float(sv.get("critical_below", c.sev_critical_below))
	var w: Dictionary = d.get("weights", {}) as Dictionary
	for kind: Variant in w:
		if String(kind).begins_with("_") or not (w[kind] is Dictionary):
			continue
		var row: Dictionary = {}
		for need: Variant in (w[kind] as Dictionary):
			if String(need) in NEEDS:
				row[String(need)] = float((w[kind] as Dictionary)[need])
		c.weights[String(kind)] = row
	c.lift_wait_ok_minutes = float(d.get("lift_wait_ok_minutes", c.lift_wait_ok_minutes))
	c.clean_ok_minutes = int(d.get("clean_ok_minutes", c.clean_ok_minutes))
	c.lift_in_effects = bool(d.get("lift_in_effects", c.lift_in_effects))
	c.min_demand_per_day = int(d.get("min_demand_per_day", c.min_demand_per_day))
	c.exclude_event_blocked = bool(d.get("exclude_event_blocked", c.exclude_event_blocked))
	c.count_out_of_reach_in_effects = bool(d.get("count_out_of_reach_in_effects", c.count_out_of_reach_in_effects))
	c._validate()
	return c


func weight(kind: String, need: String) -> float:
	return float((weights.get(kind, {}) as Dictionary).get(need, 0.0))


func _validate() -> void:
	errors.clear()
	if fill_alpha <= 0.0 or fill_alpha > 1.0:
		errors.append("fill_alpha must be in (0, 1]")
	if ramp_days < 1:
		errors.append("ramp_days must be >= 1")
	if need_grace_days < 0:
		errors.append("need_grace_days must be >= 0")
	if not (sev_critical_below <= sev_short_below and sev_short_below <= sev_ok_min):
		errors.append("severity thresholds must satisfy critical_below <= short_below <= ok_min")
	if report_rows_max < 1:
		errors.append("report_rows_max must be >= 1")
	for kind: String in weights:
		var sum: float = 0.0
		for need: String in (weights[kind] as Dictionary):
			sum += float((weights[kind] as Dictionary)[need])
		if sum > 1.0 + 0.0001:
			errors.append("weights for %s sum above 1" % kind)
	for e: String in errors:
		push_warning("SupplyDemandConfig: " + e)
