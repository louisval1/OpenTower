class_name EventSites
extends RefCounted
## Placement queries shared by the fire and scare events (spec m6 3.1 guard 5, 3.2 spread, FF1 distance).

## Facilities that are never a fire or scare target (services, circulation).
const EXCLUDED_IDS: Array[String] = ["security_post", "plant_room", "stairs", "escalator", "lobby", "sky_lobby", "kiosk"]


## True when the placement is a normal facility (not a lift, structure or excluded service).
static func is_site(sim: Simulation, p: TowerModel.Placement) -> bool:
	var def: FacilityDef = sim.model.catalog.get_def(p.def_id)
	return def != null and def.kind == "facility" and not EXCLUDED_IDS.has(p.def_id)


## Eligible target uids (ascending). The minimum placement age of the spec is not tracked by the model yet.
static func eligible_targets(sim: Simulation, _day: int) -> Array[int]:
	var out: Array[int] = []
	for p: TowerModel.Placement in sim.model.placements():
		if is_site(sim, p):
			out.append(p.uid)
	return out


## Fire neighbours of `p`, ascending uid: same floor edge to edge (gap 0) or the next floor with x overlap.
static func neighbours(sim: Simulation, p: TowerModel.Placement) -> Array[int]:
	var out: Array[int] = []
	for q: TowerModel.Placement in sim.model.placements():
		if q.uid == p.uid or not is_site(sim, q):
			continue
		var floors_meet: bool = q.cell.y < p.cell.y + p.floors_tall and p.cell.y < q.cell.y + q.floors_tall
		var x_overlap: bool = q.cell.x < p.cell.x + p.width and p.cell.x < q.cell.x + q.width
		var edge: bool = q.cell.x == p.cell.x + p.width or q.cell.x + q.width == p.cell.x
		var stacked: bool = q.cell.y == p.cell.y + p.floors_tall or q.cell.y + q.floors_tall == p.cell.y
		if (floors_meet and edge) or (stacked and x_overlap):
			out.append(q.uid)
	out.sort()
	return out


## True when `q` touches `p`: same floor edge to edge (gap 0) or the next floor with x overlap (any facility kind).
static func adjacent(p: TowerModel.Placement, q: TowerModel.Placement) -> bool:
	if p.uid == q.uid:
		return false
	var floors_meet: bool = q.cell.y < p.cell.y + p.floors_tall and p.cell.y < q.cell.y + q.floors_tall
	var x_overlap: bool = q.cell.x < p.cell.x + p.width and p.cell.x < q.cell.x + q.width
	var edge: bool = q.cell.x == p.cell.x + p.width or q.cell.x + q.width == p.cell.x
	var stacked: bool = q.cell.y == p.cell.y + p.floors_tall or q.cell.y + q.floors_tall == p.cell.y
	return (floors_meet and edge) or (stacked and x_overlap)


## Floor distance between a floor and a floor range [bottom, top].
static func floor_distance(floor_index: int, bottom: int, top: int) -> int:
	if floor_index < bottom:
		return bottom - floor_index
	if floor_index > top:
		return floor_index - top
	return 0


## Income posted last quarter by every placement overlapping floors lo..hi.
static func income_on_floors(sim: Simulation, lo: int, hi: int) -> int:
	var sum: int = 0
	for p: TowerModel.Placement in sim.model.placements():
		if p.cell.y <= hi and p.cell.y + p.floors_tall - 1 >= lo:
			sum += sim.income_of_last_quarter(p.uid)
	return sum


## Persons at home (no trip) on floors lo..hi, ascending uid.
static func people_on_floors(sim: Simulation, lo: int, hi: int) -> Array[int]:
	var out: Array[int] = []
	for uid: int in sim.person_ids():
		var p: Person = sim.person(uid)
		if p.trip == null and p.loc == Person.Loc.HOME and p.home_floor >= lo and p.home_floor <= hi:
			out.append(uid)
	return out
