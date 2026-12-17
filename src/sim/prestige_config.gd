class_name PrestigeConfig
extends RefCounted
## Tier numbers from assets/data/prestige_tiers.json (spec m4-prestige-tier2 sections 2 and 8).
## A config built without data is "disabled": no rows, so the Simulation never checks tiers.

const DEFAULT_PATH: String = "res://assets/data/prestige_tiers.json"
const NA: float = -1.0  ## Marker for a quarter value that does not exist (no data).

## One tier's gates. `wait` and `mix` are NA when the row has no such gate.
class Row extends RefCounted:
	var tier: int = 0
	var size: float = 0.0
	var content: float = 0.0
	var wait: float = NA
	var mix: float = NA
	var build: Array[String] = []
	var grant: int = 0

var loaded: bool = false
var hold_quarters: int = 2
var census_minute: int = 1320
var size_frac: float = 0.85
var content_pts: float = 0.10
var wait_mult: float = 1.25
var mix_pts: float = 0.05
var peak_windows: Array[Vector2i] = []  ## (from, to) minute of day, to exclusive
var finance_history_quarters: int = 12
var flat_band: float = 0.02
var content_types: Array[String] = []
var rows: Array[Row] = []
## Landmark block (spec m7 3.5). `landmark_size` falls back to the legacy `landmark_population` key.
var landmark_size: float = 1900.0
var landmark_content: float = 0.80
var landmark_hold_quarters: int = 4
var landmark_sky_lobbies: int = 3
var landmark_garden_min_floor: int = 50
var landmark_ceremony_hour: int = 6


static func load_from_file(path: String = DEFAULT_PATH) -> PrestigeConfig:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("PrestigeConfig: cannot read %s" % path)
		return PrestigeConfig.new()
	return from_dict(parsed as Dictionary)


static func from_dict(d: Dictionary) -> PrestigeConfig:
	var c := PrestigeConfig.new()
	c.loaded = true
	c.hold_quarters = int(d.get("tier_hold_quarters", 2))
	c.census_minute = int(d.get("census_minute", 1320))
	var band: Dictionary = d.get("amber_band", {}) as Dictionary
	c.size_frac = float(band.get("size_frac", 0.85))
	c.content_pts = float(band.get("content_pts", 0.10))
	c.wait_mult = float(band.get("wait_mult", 1.25))
	c.mix_pts = float(band.get("mix_pts", 0.05))
	for w: Variant in d.get("peak_windows", []):
		c.peak_windows.append(Vector2i(int((w as Dictionary).get("from", 0)), int((w as Dictionary).get("to", 0))))
	c.finance_history_quarters = int(d.get("finance_history_quarters", 12))
	c.flat_band = float(d.get("flat_band", 0.02))
	for t: Variant in d.get("content_types", []):
		c.content_types.append(str(t))
	var lm: Dictionary = d.get("landmark", {}) as Dictionary
	c.landmark_size = float(lm.get("size", d.get("landmark_population", c.landmark_size)))
	c.landmark_content = float(lm.get("content", c.landmark_content))
	c.landmark_hold_quarters = int(lm.get("hold_quarters", c.landmark_hold_quarters))
	c.landmark_sky_lobbies = int(lm.get("sky_lobbies", c.landmark_sky_lobbies))
	c.landmark_garden_min_floor = int(lm.get("garden_min_floor", c.landmark_garden_min_floor))
	c.landmark_ceremony_hour = int(lm.get("ceremony_hour", c.landmark_ceremony_hour))
	for item: Variant in d.get("tiers", []):
		var it: Dictionary = item as Dictionary
		var r := Row.new()
		r.tier = int(it.get("tier", 0))
		r.size = float(it.get("size", 0))
		r.content = float(it.get("content", 0.0))
		r.wait = float(it["wait"]) if it.get("wait") != null else NA
		r.mix = float(it["mix"]) if it.get("mix") != null else NA
		for b: Variant in it.get("build", []):
			r.build.append(str(b))
		r.grant = int(it.get("grant", 0))
		c.rows.append(r)
	return c


## Problems that make the data unusable (empty when fine). Tier rows must ascend.
func validate() -> Array[String]:
	var out: Array[String] = []
	if rows.is_empty():
		out.append("no tier rows")
	for i: int in range(1, rows.size()):
		if rows[i].tier <= rows[i - 1].tier or rows[i].size < rows[i - 1].size:
			out.append("tier rows must ascend")
	if hold_quarters < 1:
		out.append("tier_hold_quarters must be at least 1")
	return out


## Row for a tier, or null.
func row_for(tier: int) -> Row:
	for r: Row in rows:
		if r.tier == tier:
			return r
	return null


## True when minute-of-day `m` on a weekday lies in a peak window.
func in_peak_window(m: int) -> bool:
	for w: Vector2i in peak_windows:
		if m >= w.x and m < w.y:
			return true
	return false


## FT4: all gates inclusive (Size, Content >=; Wait, Mix <=). NA content or a NA wait/mix on a gated row fails.
static func qualifies(row: Row, size: float, content: float, wait: float, mix: float) -> bool:
	if size < row.size:
		return false
	if content == NA or content < row.content:
		return false
	if row.wait != NA and (wait == NA or wait > row.wait):
		return false
	if row.mix != NA and (mix == NA or mix > row.mix):
		return false
	return true


## Requirement rows for the Tower report. Each: {id, label, current, target, status ("green"/"amber"/"red"),
## met (bool), na (bool, current has no data), higher_is_better (bool)}. Build rows use 1.0/0.0 for current.
## `build_met` maps build id -> bool; unknown ids are unmet.
func requirement_rows(row: Row, size: float, content: float, wait: float, mix: float, build_met: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(_gate("size", "Population", size, row.size, true, size_frac * row.size, false))
	out.append(_gate("content", "Content", content, row.content, true, row.content - content_pts, content == NA))
	if row.wait != NA:
		out.append(_gate("wait", "Peak wait (s)", wait, row.wait, false, row.wait * wait_mult, wait == NA))
	if row.mix != NA:
		out.append(_gate("mix", "Largest role share", mix, row.mix, false, row.mix + mix_pts, mix == NA))
	for b: String in row.build:
		var met: bool = bool(build_met.get(b, false))
		out.append({"id": "build:" + b, "label": b, "current": 1.0 if met else 0.0, "target": 1.0,
				"status": "green" if met else "red", "met": met, "na": false, "higher_is_better": true})
	return out


static func _gate(id: String, label: String, current: float, target: float, higher: bool, amber_edge: float, na: bool) -> Dictionary:
	var met: bool = false
	var status: String = "red"
	if not na:
		if higher:
			met = current >= target
			status = "green" if met else ("amber" if current >= amber_edge else "red")
		else:
			met = current <= target
			status = "green" if met else ("amber" if current <= amber_edge else "red")
	return {"id": id, "label": label, "current": current, "target": target, "status": status,
			"met": met, "na": na, "higher_is_better": higher}
