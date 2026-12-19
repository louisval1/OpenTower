class_name UtilityConfig
extends RefCounted
## Utility line tunables loaded from assets/data/utilities.json (design/utilities/01-systems.md s2-5, ADR-0001).
## Missing keys keep the defaults below, so a catalog-only test world still works.

const DEFAULT_PATH: String = "res://assets/data/utilities.json"

static var _cached: UtilityConfig = null

var utilities: Array[String] = ["power", "water"]
## utilities.enforce: consumers (vacancy, income, stress) act on the solved states. Off until ADR-0001 P3b/P4.
var enforce: bool = false
## utilities.compute: UtilityService solves at minute boundaries (skipped entirely with no plants while enforce is off).
var compute: bool = true
## UC1: price of one branch cell.
var branch_cost_per_cell: int = 30
## UC1: price of one riser cell (one floor of one channel), per utility.
var riser_cost_per_floor: Dictionary = {"power": 200, "water": 160}
## Share of the price refunded by undo (1.0) and by removing a cell (0.5).
var undo_refund: float = 1.0
var bulldoze_refund: float = 0.5
var plant_cap: Dictionary = {"power": 800, "water": 500}
var cap_riser: Dictionary = {"power": 1600, "water": 1100}
var cap_branch: Dictionary = {"power": 400, "water": 300}
var strain_pct: float = 0.9
## Solver: residual searches per solve that may re-route a room which would otherwise be shed around full edges
## (0 = off, the old single-tree behaviour). Bounds the extra cost of a saturated tower.
var reroute_budget: int = 64
## Days of grace for rooms present when a save gains `lines`.
var grandfather_days: int = 6
var starter_riser_floors: int = 8
var auto_branch_reach: int = 12
## design/utilities/12 s2: a branch/riser cell within this many cells of a room port also connects (0 = ports only).
var tap_reach: int = 0
## Tier I auto-branch switch (01 s12): with enforce, a placed room draws its own branch to a riser tap in reach.
var auto_branch: bool = true
## Starter core on a new game (free plants, shaft and risers, refund 0, plant upkeep waived at tier I). Needs enforce.
var starter_core: bool = false
## Highest tier at which starter_core still waives plant upkeep (1 = tier I only, the old behaviour).
var plant_upkeep_waived_through_tier: int = 1
## 01 s4: outage stress per hour and its cap, per utility.
var stress_per_hour: Dictionary = {"power": 3.0, "water": 2.0}
var stress_cap: Dictionary = {"power": 40.0, "water": 40.0}
## def id -> {utility: load points}.
var loads: Dictionary = {}


static func load_default() -> UtilityConfig:
	if _cached == null:
		_cached = load_from_file(DEFAULT_PATH)
	return _cached


static func load_from_file(path: String) -> UtilityConfig:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return UtilityConfig.new()
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return from_dict(parsed as Dictionary if parsed is Dictionary else {})


static func from_dict(d: Dictionary) -> UtilityConfig:
	var c := UtilityConfig.new()
	if d.has("utilities"):
		c.utilities.clear()
		for u: Variant in d["utilities"]:
			c.utilities.append(String(u))
	c.enforce = bool(d.get("enforce", c.enforce))
	c.compute = bool(d.get("compute", c.compute))
	c.branch_cost_per_cell = int(d.get("branch_cost_per_cell", c.branch_cost_per_cell))
	c.riser_cost_per_floor = d.get("riser_cost_per_floor", c.riser_cost_per_floor)
	c.undo_refund = float(d.get("undo_refund", c.undo_refund))
	c.bulldoze_refund = float(d.get("bulldoze_refund", c.bulldoze_refund))
	c.plant_cap = d.get("plant_cap", c.plant_cap)
	c.cap_riser = d.get("cap_riser", c.cap_riser)
	c.cap_branch = d.get("cap_branch", c.cap_branch)
	c.reroute_budget = maxi(0, int(d.get("reroute_budget", c.reroute_budget)))
	c.strain_pct = float(d.get("strain_pct", c.strain_pct))
	c.grandfather_days = int(d.get("grandfather_days", c.grandfather_days))
	c.starter_riser_floors = int(d.get("starter_riser_floors", c.starter_riser_floors))
	c.auto_branch_reach = int(d.get("auto_branch_reach", c.auto_branch_reach))
	c.tap_reach = maxi(0, int(d.get("tap_reach", c.tap_reach)))
	c.auto_branch = bool(d.get("auto_branch", c.auto_branch))
	c.starter_core = bool(d.get("starter_core", c.starter_core))
	c.plant_upkeep_waived_through_tier = maxi(1, int(d.get("plant_upkeep_waived_through_tier", c.plant_upkeep_waived_through_tier)))
	c.stress_per_hour = d.get("stress_per_hour", c.stress_per_hour)
	c.stress_cap = d.get("stress_cap", c.stress_cap)
	c.loads = d.get("loads", c.loads)
	return c


## Price of one cell of `layer` ("branch" or "riser") for `utility`.
func cell_cost(utility: String, layer: String) -> int:
	if layer == LineNetwork.RISER:
		return int(riser_cost_per_floor.get(utility, 0))
	return branch_cost_per_cell


## Load points a room `def_id` draws from `utility` (0 when none).
func load_of(def_id: String, utility: String) -> int:
	return int((loads.get(def_id, {}) as Dictionary).get(utility, 0))
