extends GdUnitTestSuite
## Behaviour-preservation guard for hot-path optimisations: the end state of a fixed tower after a
## fixed number of game days must hash to the value recorded before the optimisation pass
## (milestone 5 tablet pass, production/perf/tablet-m5.md). A mismatch means sim results changed.
## Story type: Logic (BLOCKING).

const FLOORS: int = 40
const POPULATION: int = 1500
const DAYS: int = 3
## Hashes of the saved sim state and the lift state at the end of DAYS days, recorded on the
## pre-optimisation code. Update only for an intended, reviewed change of sim behaviour.
## Re-recorded for R4 (walk 75 cells/min, climb 0.25 min/floor, street leg, departure offset): intended behaviour change.
## Re-recorded for R5+R6 (occupancy table, scaled gates and grant timing): intended behaviour change.
## Re-recorded for two-clock pace R3a (pace block active, 5 s ticks, 20-min day at speed 1, tick departure offsets) merged with the first move-in delay (PR 148): intended.
## Re-recorded for merge of pace slowdown (f=1.5) with main people/home-routine features (PR 165 etc.): intended.
## re-recorded for last_causes counters (complaints)
## Re-recorded for move_in_check_minutes 5 -> 1 (QA-PLAYTEST4 BUG-A, first move-in within 10..30 min): intended.
## re-recorded for tenant_since_day (inspect panel): serialized shape only (state key added), no behaviour change
## re-recorded: SimClock.to_dict now saves a finished minute (ticks_done == ticks_per_minute); the clock dict is part of the hash. Lift hash unchanged.
## re-recorded (merge of Person.home_since, QA6 BUG-6.2, and the lift estimate change) for the lift wait/ride estimate change (BUG-6.1, idle-wait cap, +2*door ride): routing moves, so both hashes move.
const GOLDEN_SIM_HASH: int = 760465675
const GOLDEN_LIFT_HASH: int = 611971826


func _run() -> Array[int]:
	var probe: Dictionary = BigTower.build(FLOORS, BigTower.catalog_dict(6, 2))
	var occ: Vector2i = BigTower.scaled_occupants(int(probe["offices"]), int(probe["apts"]), POPULATION)
	var b: Dictionary = BigTower.build(FLOORS, BigTower.catalog_dict(occ.x, occ.y))
	var cfg: SimConfig = SimConfig.load_from_file("res://assets/data/simulation.json")
	var sim: Simulation = UtilityOff.apply(Simulation.new(b["model"] as TowerModel, cfg, PrestigeConfig.load_from_file()))  # utilities off: the golden predates them
	sim.supply = null  # utilities stage B off (enabled=false path): the golden predates it and must stay identical
	var steps: int = DAYS * cfg.minutes_per_day - cfg.start_minute_of_day
	for i: int in steps:
		sim.step_minute()
	return [JSON.stringify(sim.to_dict()).hash(), sim.lifts.state_hash()]


func test_end_state_matches_recorded_hash() -> void:
	var h: Array[int] = _run()
	print("EQUIV sim=%d lift=%d" % [h[0], h[1]])
	assert_int(h[0]).is_equal(GOLDEN_SIM_HASH)
	assert_int(h[1]).is_equal(GOLDEN_LIFT_HASH)


func test_run_is_repeatable() -> void:
	assert_array(_run()).is_equal(_run())
