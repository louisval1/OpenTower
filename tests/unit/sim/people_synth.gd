class_name PeopleSynth
extends RefCounted
## Test helper: fills a Simulation with a synthetic population (no move-in flow) for the view-query tests.
## Even uids sit at home (no trip); odd uids walk a 3-segment trip covering the clock time `t`.

const SIM_PATH: String = "res://assets/data/simulation.json"


static func make_sim() -> Simulation:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	return Simulation.new(m, SimConfig.load_from_file(SIM_PATH))


## Adds `count` people spread over `floors` floors and `width` cells; returns how many were added.
static func fill(sim: Simulation, count: int, floors: int = 100, width: int = 120) -> int:
	var t: float = sim.clock.time_minutes()
	var persons: Dictionary = sim._persons
	for i: int in range(count):
		var p := Person.new()
		p.uid = i + 1
		p.role = "office_worker"
		p.home_floor = 1 + i % floors
		p.home_x = float((i * 7) % width)
		p.lane = i % 3
		p.loc = Person.Loc.HOME
		p.stress = float(i % 100)
		if i % 2 == 1:
			var tr := Person.Trip.new()
			var f: int = p.home_floor
			tr.add(Person.State.WALKING, t - 5.0, t - 1.0, f, p.home_x, p.home_x + 3.0)
			tr.add(Person.State.QUEUING, t - 1.0, t + 1.0, f, p.home_x + 3.0, p.home_x + 3.0, 1)
			tr.add(Person.State.CLIMBING, t + 1.0, t + 9.0, f, p.home_x + 3.0, p.home_x + 5.0, 1, f + 1)
			p.trip = tr
		persons[p.uid] = p
	sim._floor_index_dirty = true  # persons were written directly: rebuild the view index
	return count
