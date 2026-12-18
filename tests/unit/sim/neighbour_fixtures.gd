class_name NeighbourFixtures
extends RefCounted
## Real-catalog tower for the neighbour and rent level tests (spec m5-tier3-facilities 3.8, 3.9).

const FLOORS: int = 4


static func catalog() -> FacilityCatalog:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/facilities.json"))
	return FacilityCatalog.from_dict(parsed as Dictionary)


## Tier 3 tower (real catalog), floors 1..FLOORS over the start lobby (x 30..89), ample funds.
static func tower(tier: int = 3) -> TowerModel:
	var m := TowerModel.new(catalog())
	m.tier = tier
	m.funds = 5000000
	for f: int in range(1, FLOORS + 1):
		m.place_many("floor", TowerFixtures.row(m.catalog.start_lobby_x, f, m.catalog.start_lobby_width))
	return m


static func sim(m: TowerModel) -> Simulation:
	return UtilityOff.apply(Simulation.new(m, SimFixtures.make_config(), PrestigeConfig.load_from_file()))


## Places a facility at (x, floor) and returns its uid (ASSERTS on failure).
static func put(m: TowerModel, def_id: String, x: int, floor_index: int) -> int:
	var r: int = m.place(def_id, Vector2i(x, floor_index))
	assert(r == TowerModel.Result.OK)
	return m.placement_at(Vector2i(x, floor_index)).uid


## The FN2 worked example: apartment (x 30..43, floor 1), stairs from the street, office at gap 8,
## clinic at gap 20 (same floor), bistro one floor up overlapping. Returns {apt, office, clinic, bistro}.
static func worked_example(m: TowerModel) -> Dictionary:
	var ids: Dictionary = {}
	ids["apt"] = put(m, "apartment", 30, 1)
	put(m, "stairs", 45, 0)
	ids["office"] = put(m, "office", 52, 1)
	ids["clinic"] = put(m, "clinic", 64, 1)
	ids["bistro"] = put(m, "bistro", 30, 2)
	return ids
