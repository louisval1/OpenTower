class_name UtilityOff
extends RefCounted
## Test helper: gives a fixture simulation its own UtilityConfig with enforce off, so hand-built towers that
## have no power/water plants, shaft or lines are not vacated by the utilities rules (utilities stage D).
## Always a fresh object loaded from the data file; the shared UtilityConfig.load_default() is never mutated.
## Tests that are about utilities build their own config and do not call this.


## A fresh config from assets/data/utilities.json with enforce and starter_core off.
static func config() -> UtilityConfig:
	var c: UtilityConfig = UtilityConfig.load_from_file(UtilityConfig.DEFAULT_PATH)
	c.enforce = false
	c.starter_core = false
	return c


## Points the simulation, its utility service and its model's line network at a fresh enforce-off config.
static func apply(sim: Simulation) -> Simulation:
	var c: UtilityConfig = config()
	sim.utilities.cfg = c
	sim.model.lines.config = c
	return sim
