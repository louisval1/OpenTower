class_name EndgameConfig
extends RefCounted
## M7 endgame tuning loaded from assets/data/endgame.json (spec m7-endgame sections 2 and 8).
## Missing keys keep the defaults below, so a catalog-only test world still works.

const DEFAULT_PATH: String = "res://assets/data/endgame.json"

static var _cached: EndgameConfig = null

## Lowest buildable floor index (basement depth), negative.
var min_floor: int = -10
## Cost growth per floor of distance from ground: cost_mult = 1 + cost_slope * |floor|.
var cost_slope: float = 0.004
## Whether offices and apartments (`floors: "above"`) may go underground. Read by A2+/UI; the rule stays `above`.
var allow_residential: bool = false


## Shared default config (parsed once).
static func load_default() -> EndgameConfig:
	if _cached == null:
		_cached = from_dict(_read(DEFAULT_PATH))
	return _cached


## Builds a config from the parsed endgame.json dictionary.
static func from_dict(d: Dictionary) -> EndgameConfig:
	var c := EndgameConfig.new()
	var u: Dictionary = d.get("underground", {})
	c.min_floor = int(u.get("min_floor", c.min_floor))
	c.cost_slope = float(u.get("cost_slope", c.cost_slope))
	c.allow_residential = bool(u.get("allow_residential", c.allow_residential))
	return c


## Price multiplier for building on `floor_index`: 1 + cost_slope * |floor_index| (1.004 at 1, 1.04 at -10, 1.4 at 100).
func cost_mult(floor_index: int) -> float:
	return 1.0 + cost_slope * absf(float(floor_index))


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}
