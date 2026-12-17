class_name RentLevels
extends RefCounted
## Rent level table (spec m5 3.9 / FR1) from assets/data/rent_levels.json. Normal is neutral.

const DEFAULT_PATH: String = "res://assets/data/rent_levels.json"
const NORMAL: String = "normal"
const NAMES: Array[String] = ["low", "normal", "high"]

var _levels: Dictionary = {}  ## name -> {income, start_stress, demand}


static func load_default() -> RentLevels:
	return load_from_file(DEFAULT_PATH)


static func load_from_file(path: String) -> RentLevels:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("RentLevels: cannot read %s" % path)
		return RentLevels.new()
	return from_dict(parsed as Dictionary)


static func from_dict(d: Dictionary) -> RentLevels:
	var r := RentLevels.new()
	var levels: Dictionary = d.get("levels", {}) as Dictionary
	for name: String in NAMES:
		if levels.has(name):
			r._levels[name] = levels[name]
	return r


## Problems found (empty when all three levels exist and normal is neutral).
func validate() -> Array[String]:
	var out: Array[String] = []
	for name: String in NAMES:
		if not _levels.has(name):
			out.append("missing rent level %s" % name)
	if _levels.has(NORMAL):
		var n: Dictionary = _levels[NORMAL] as Dictionary
		if float(n.get("income", 1.0)) != 1.0 or float(n.get("demand", 1.0)) != 1.0 \
				or float(n.get("start_stress", 0.0)) != 0.0:
			out.append("normal rent level must be neutral")
	return out


static func is_valid(level: String) -> bool:
	return NAMES.has(level)


func income(level: String) -> float:
	return float((_levels.get(level, {}) as Dictionary).get("income", 1.0))


func start_stress(level: String) -> float:
	return float((_levels.get(level, {}) as Dictionary).get("start_stress", 0.0))


func demand(level: String) -> float:
	return float((_levels.get(level, {}) as Dictionary).get("demand", 1.0))
