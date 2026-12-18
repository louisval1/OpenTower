class_name FacilityDef
extends RefCounted
## Static definition of one buildable item, loaded from facilities.json.

var id: String = ""
var name: String = ""
var kind: String = "facility"  ## "structure", "facility", "shaft" (lift, variable height, cost per floor) or "utility_shaft" (vertical run, see is_vertical_run)
var tab: String = ""
var tier: int = 1
var width: int = 1
var floors_tall: int = 1
var floors_min: int = 0  ## kind "shaft": shortest allowed height in floors
var floors_max: int = 0  ## kind "shaft": tallest allowed height in floors
## Facility kind only: `true` lets same-column copies merge into one taller placement, like lift segments (stairs).
## `floors_tall` is then the default piece height (one click) and `floors_max` the tallest merged stack
## (0 = no extension). `cost` is per `floors_tall` floors, so each added floor costs `cost / floors_tall`.
var stackable: bool = false
var cost: int = 0  ## per cell for structures, per shaft floor for shafts
const NO_MIN_FLOOR: int = -2147483648  ## `min_floor` value meaning "no lower limit"

var min_floor: int = NO_MIN_FLOOR  ## lowest floor a facility may be anchored on (Sky Garden 50)
var floors: String = "any"  ## "ground", "above" or "any"
var color: Color = Color.GRAY
var staff_only: bool = false  ## kind "shaft": only role "staff" may ride (service lift)
## Data switch (facilities.json "movable"): false pins the facility in place. Lifts, shafts and structures are never
## movable whatever this says (see `is_movable`).
var movable: bool = true
var sim: Dictionary = {}  ## optional per-facility simulation numbers (see FacilitySim)


## Builds a def from a parsed JSON dictionary; missing keys keep defaults.
static func from_dict(d: Dictionary) -> FacilityDef:
	var def := FacilityDef.new()
	def.id = str(d.get("id", ""))
	def.name = str(d.get("name", def.id))
	def.kind = str(d.get("kind", "facility"))
	def.tab = str(d.get("tab", ""))
	def.tier = int(d.get("tier", 1))
	def.width = int(d.get("width", 1))
	def.floors_tall = int(d.get("floors_tall", 1))
	def.floors_min = int(d.get("floors_min", 0))
	def.floors_max = int(d.get("floors_max", 0))
	def.stackable = bool(d.get("stackable", false)) and def.kind == "facility"
	def.cost = int(d.get("cost", 0))
	def.floors = str(d.get("floors", "any"))
	def.min_floor = int(d.get("min_floor", NO_MIN_FLOOR))
	def.staff_only = bool(d.get("staff_only", false))
	def.movable = bool(d.get("movable", true))
	def.color = Color.from_string(str(d.get("color", "#808080")), Color.GRAY)
	var sim_value: Variant = d.get("sim", {})
	if sim_value is Dictionary:
		def.sim = (sim_value as Dictionary).duplicate()
	return def


## True for structure items (lobby, floor).
func is_structure() -> bool:
	return kind == "structure"


## True for variable-height shafts (lifts).
func is_shaft() -> bool:
	return kind == "shaft"


## True for every variable-height vertical run priced per floor: lifts ("shaft") and the Utility Shaft
## ("utility_shaft"). Only `is_shaft()` feeds lifts and routing; the Utility Shaft is deliberately not a lift.
func is_vertical_run() -> bool:
	return kind == "shaft" or kind == "utility_shaft"


## True for the Utility Shaft (carries power and water risers, ADR-0001).
func is_utility_shaft() -> bool:
	return kind == "utility_shaft"


## True when a placed copy may be picked up and moved: a facility with `movable` on that is not a shaft or structure.
func is_movable() -> bool:
	return movable and kind == "facility"


## Tallest merged stack for a stackable facility (`floors_max`, never below the default piece height).
func stack_max() -> int:
	return maxi(floors_max, floors_tall)
