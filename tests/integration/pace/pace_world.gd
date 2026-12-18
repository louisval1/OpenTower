extends RefCounted
## Test helper for the pace integration tests: a small real-data tower (lobby row, offices, one local lift) that
## is stepped through Simulation.advance() at 1x in 60 fps frames, like the running game. No hardcoded balance.

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const ROOMS_PATH: String = "res://assets/data/room_variants.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const FLOORS: int = 6
const SHAFT_X: int = 58
const FRAME: float = 1.0 / 60.0
const WEEKDAY_MINUTE: int = 470  ## 07:50, ten minutes before the first arrivals

var sim: Simulation
var model: TowerModel
var catalog: FacilityCatalog
var shaft: LiftShaft
var t: float = 0.0  ## Real seconds advanced since start_run().


## Builds the tower and runs whole minutes to the first weekday 07:50 (offices already let and staffed).
func build() -> void:
	catalog = FacilityCatalog.load_from_file(CATALOG_PATH)
	model = TowerModel.new(catalog)
	model.variants = RoomVariants.load_from_file(ROOMS_PATH)
	model.funds *= 100
	var x_lo: int = catalog.start_lobby_x
	var x_hi: int = x_lo + catalog.start_lobby_width - 1
	for f: int in range(1, FLOORS + 1):
		var cells: Array[Vector2i] = []
		for x: int in range(x_lo, x_hi + 1):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	model.place_shaft("lift", Vector2i(SHAFT_X, 0), FLOORS + 1)
	for f: int in range(1, FLOORS + 1):
		var x: int = x_lo
		while x <= x_hi:
			var ex: Variant = model.placement_at(Vector2i(x, f))
			if ex != null:
				x = ex.cell.x + ex.width
				continue
			if model.place("office", Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def("office").width
			else:
				x += 1
	sim = UtilityOff.apply(Simulation.new(model, SimConfig.load_from_file(SIM_PATH), PrestigeConfig.load_from_file()))
	sim.sync_with_model()
	var guard: int = 5000
	while guard > 0 and not (sim.clock.minute_of_day() == WEEKDAY_MINUTE and not sim.clock.is_weekend() and sim.clock.day() >= 1):
		sim.step_minute()
		guard -= 1
	sim.set_speed(sim.config.default_speed)
	shaft = sim.lifts.shaft(model.placement_at(Vector2i(SHAFT_X, 0)).uid)


## One 60 fps frame at the current speed.
func frame() -> void:
	sim.advance(FRAME)
	t += FRAME
