class_name FireTestKit
extends RefCounted
## World for the fire and scare tests: floors 1..top, stairs chain, one lift, three offices side by side on
## floor 3 (o1 x20, o2 x24, o3 x28), one office above o1 on floor 4 (o4) and an optional Security Post.

const LIFT_X: int = 34


## Returns {sim, o1, o2, o3, o4, post, lift}. `post_floor` < 0 builds no post.
static func world(top: int = 12, post_floor: int = -1) -> Dictionary:
	var cat: Dictionary = SimFixtures.catalog_dict()
	(cat["facilities"] as Array).append({"id": "security_post", "kind": "facility", "tab": "structure", "width": 14,
			"cost": 25000, "floors": "above", "sim": {"upkeep_per_quarter": 1500}})
	(cat["facilities"] as Array).append({"id": "plant_room", "kind": "facility", "tab": "structure", "width": 16,
			"cost": 90000, "floors": "above", "sim": {"upkeep_per_quarter": 2500}})
	(cat["facilities"] as Array).append({"id": "hotel_single", "kind": "facility", "tab": "structure", "width": 4, "cost": 6000,
			"floors": "above", "sim": {"role": "guest", "occupants": 1, "price_per_night": 600, "clean_minutes": 20, "upkeep_per_quarter": 150}})
	var m: TowerModel = TowerModel.new(FacilityCatalog.from_dict(cat))
	for f: int in range(1, top + 1):
		m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, f, SimFixtures.LOBBY_W))
	SimFixtures.add_stairs_chain(m, top)
	m.place_shaft("lift", Vector2i(LIFT_X, 0), top + 1)
	var out: Dictionary = {}
	var cells: Dictionary = {"o1": Vector2i(20, 3), "o2": Vector2i(24, 3), "o3": Vector2i(28, 3), "o4": Vector2i(20, 4)}
	for k: String in cells:
		m.place("office", cells[k])
		out[k] = m.placement_at(cells[k]).uid
	out["post"] = -1
	if post_floor > 0:
		m.place("security_post", Vector2i(20, post_floor))
		out["post"] = m.placement_at(Vector2i(20, post_floor)).uid
	out["lift"] = m.shaft_at(Vector2i(LIFT_X, 0)).uid
	var sim: Simulation = PrestigeFixtures.make_sim(m)
	sim.tier_state.current = 3
	sim.events.natural_rolls = false
	out["sim"] = sim
	return out


## Adds a person at home on `floor_index` (no trip) of placement `home_uid`.
static func add_person(sim: Simulation, uid: int, home_uid: int, floor_index: int) -> Person:
	var p := Person.new()
	p.uid = uid
	p.role = "office_worker"
	p.home_uid = home_uid
	p.home_floor = floor_index
	p.loc = Person.Loc.HOME
	sim._persons[uid] = p
	sim._floor_index_dirty = true
	return p
