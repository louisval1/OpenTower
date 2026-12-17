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
## Most Transit Hubs a tower may hold.
var max_hubs: int = 2
## Share of eligible inbound trips that start at a fully served hub (FT1 hub_share_max).
var hub_share_max: float = 0.35
## Reached hubs needed for the full share.
var hubs_for_full: int = 1
## Hub arrivals per hub per game minute; the overflow uses the lobby.
var hub_throughput: int = 20
## Hash slot of the hub arrival draw (SimHash.hash_range).
var hub_hash_slot: int = 16
## Floor a hub's top must sit on.
var hub_top_floor: int = -1

## Hash slot of the Sky Garden visit jitter (SimHash.hash_range).
var garden_hash_slot: int = 17
## Sky Gardens counted for the Landmark.
var garden_max_counted: int = 1
## Optional extra stop kind id of an express shaft that serves a Sky Garden base floor.
const GARDEN_STOP_KIND: String = "sky_garden"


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
	var t: Dictionary = d.get("transit", {})
	c.max_hubs = int(t.get("max_hubs", c.max_hubs))
	c.hub_share_max = float(t.get("hub_share_max", c.hub_share_max))
	c.hubs_for_full = maxi(1, int(t.get("hubs_for_full", c.hubs_for_full)))
	c.hub_throughput = int(t.get("throughput", c.hub_throughput))
	c.hub_hash_slot = int(t.get("hash_slot", c.hub_hash_slot))
	c.hub_top_floor = int(t.get("top_floor", c.hub_top_floor))
	var g: Dictionary = d.get("garden", {})
	c.garden_hash_slot = int(g.get("hash_slot", c.garden_hash_slot))
	c.garden_max_counted = int(g.get("max_counted", c.garden_max_counted))
	return c


## Price multiplier for building on `floor_index`: 1 + cost_slope * |floor_index| (1.004 at 1, 1.04 at -10, 1.4 at 100).
func cost_mult(floor_index: int) -> float:
	return 1.0 + cost_slope * absf(float(floor_index))


## FT1 per-trip chance: hub_share_max x min(1, reached_hubs / hubs_for_full); 0 with no reached hub.
func hub_share(reached_hubs: int) -> float:
	if reached_hubs <= 0:
		return 0.0
	return hub_share_max * minf(1.0, float(reached_hubs) / float(hubs_for_full))


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}
