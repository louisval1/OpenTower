class_name HotelFixtures
extends RefCounted
## Fixtures for the M4 hotel, cleaning, service lift and security tests (tier 1 so nothing is locked).

const ROOM_X: int = 20


static func catalog_dict() -> Dictionary:
	var d: Dictionary = SimFixtures.catalog_dict()
	var facs: Array = d["facilities"] as Array
	facs.append({"id": "hotel_single", "kind": "facility", "tab": "structure", "width": 4, "cost": 6000, "floors": "above",
			"sim": {"role": "guest", "occupants": 1, "price_per_night": 600, "clean_minutes": 20, "upkeep_per_quarter": 150}})
	facs.append({"id": "cleaning_crew", "kind": "facility", "tab": "structure", "width": 6, "cost": 20000, "floors": "above",
			"sim": {"role": "staff", "occupants": 1, "upkeep_per_quarter": 2400}})
	facs.append({"id": "security_post", "kind": "facility", "tab": "structure", "width": 6, "cost": 25000, "floors": "above",
			"sim": {"role": "guard", "occupants": 2, "upkeep_per_quarter": 1500}})
	facs.append({"id": "service_lift", "kind": "shaft", "tab": "structure", "width": 4, "floors_min": 2, "floors_max": 30,
			"cost": 2000, "floors": "any", "staff_only": true,
			"sim": {"cars_min": 1, "cars_max": 8, "car_cost": 6000, "upkeep_per_floor_per_quarter": 12, "upkeep_per_car_per_quarter": 120}})
	return d


## Config where every booking roll succeeds (all multipliers 1, cap 1, base 1).
static func sure_booking_config() -> SimConfig:
	var d: Dictionary = SimFixtures.config_dict()
	d["hotel"] = {"base_occupancy": 1.0, "p_max": 1.0,
			"grade_mult": {"green": 1.0, "amber": 1.0, "grey": 1.0, "red": 1.0},
			"day_mult": {"weekday": 1.0, "weekend": 1.0}}
	return SimConfig.from_dict(d)


## Model with floors 1..top and a stairs chain 0..chain_top.
static func make_model(top: int, chain_top: int) -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.from_dict(catalog_dict()))
	for f: int in range(1, top + 1):
		m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, f, SimFixtures.LOBBY_W))
	SimFixtures.add_stairs_chain(m, chain_top)
	return m


static func make_sim(m: TowerModel, sure: bool = true) -> Simulation:
	var cfg: SimConfig = sure_booking_config() if sure else SimFixtures.make_config()
	return UtilityOff.apply(Simulation.new(m, cfg, PrestigeConfig.from_dict(PrestigeFixtures.small_dict())))


static func uid_at(m: TowerModel, x: int, floor_index: int) -> int:
	return m.placement_at(Vector2i(x, floor_index)).uid


static func count_role(sim: Simulation, role: String) -> int:
	var n: int = 0
	for uid: int in sim.person_ids():
		if sim.person(uid).role == role:
			n += 1
	return n
