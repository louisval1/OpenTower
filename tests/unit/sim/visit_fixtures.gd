class_name VisitFixtures
extends RefCounted
## Fixtures for the M5 visitor tests: the real bistro/car park/recycling numbers at tier 1.

const BAR_X: int = 20


static func catalog_dict() -> Dictionary:
	var d: Dictionary = SimFixtures.catalog_dict()
	var facs: Array = d["facilities"] as Array
	facs.append({"id": "bistro", "kind": "facility", "tab": "structure", "width": 20, "cost": 24000, "floors": "any",
			"sim": {"group": "bistro", "visit_seats": 40, "dwell_min": 50, "price_per_visit": 36, "relief": 10, "v_day": 40,
			"weekend_mult": 1.2, "windows": [{"from": 690, "to": 840, "weight": 0.45}, {"from": 1050, "to": 1290, "weight": 0.55}],
			"upkeep_per_quarter": 1200}})
	facs.append({"id": "car_park", "kind": "facility", "tab": "structure", "width": 14, "cost": 40000, "floors": "any",
			"sim": {"group": "car_park", "spaces": 120, "fee_per_visit": 12, "upkeep_per_quarter": 800}})
	facs.append({"id": "recycling_plant", "kind": "facility", "tab": "structure", "width": 24, "cost": 70000, "floors": "any",
			"sim": {"group": "recycling_plant", "upkeep_per_quarter": 3000}})
	return d


static func make_model() -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.from_dict(catalog_dict()))
	m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, 1, SimFixtures.LOBBY_W))
	SimFixtures.add_stairs_chain(m, 1)
	assert(m.place("bistro", Vector2i(BAR_X, 1)) == TowerModel.Result.OK)
	return m


static func make_sim(m: TowerModel, config_override: Dictionary = {}) -> Simulation:
	var d: Dictionary = SimFixtures.config_dict()
	for section: String in config_override:
		d[section] = config_override[section]
	return UtilityOff.apply(Simulation.new(m, SimConfig.from_dict(d), PrestigeConfig.from_dict(PrestigeFixtures.small_dict())))
