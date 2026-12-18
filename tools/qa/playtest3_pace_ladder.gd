extends SceneTree
## Empirical clock ladder + lift per-floor time. Run: /tmp/gd/godot --headless --path . -s tools/qa/playtest3_pace_ladder.gd
func build() -> Simulation:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	model.variants = RoomVariants.load_from_file("res://assets/data/room_variants.json")
	model.funds *= 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 9):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + catalog.start_lobby_width): cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	model.place_shaft("lift", Vector2i(58, 0), 9)
	for f in range(1, 5):
		var x := x_lo
		while x + 8 <= x_lo + catalog.start_lobby_width - 1:
			if model.place("office", Vector2i(x, f)) == TowerModel.Result.OK: x += 9
			else: x += 1
	var sim := Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file())
	sim.sync_with_model()
	return sim
func _init() -> void:
	for s in [0, 1, 4, 8, 16]:
		var sim := build()
		sim.set_speed(s)
		var m0 := sim.clock.time_minutes()
		var t := 0.0
		while t < 60.0:
			sim.advance(1.0 / 60.0); t += 1.0 / 60.0
		var dm := sim.clock.time_minutes() - m0
		print("speed ", s, " game min in 60 real s ", snappedf(dm, 0.01), " => real s/day ", (snappedf(1440.0 / (dm / 60.0), 0.1) if dm > 0 else INF))
	var sim := build()
	sim.set_speed(4)
	var sh := sim.lifts.shaft(sim.model.placement_at(Vector2i(58, 0)).uid)
	var car := sh.cars[0] as LiftCar
	var prev := -1.0
	var best := 0.0
	var runs := []
	var run_t := 0.0; var run_d := 0.0
	var t := 0.0
	while t < 600.0:
		sim.advance(1.0 / 120.0); t += 1.0 / 120.0
		var fp := sim.lifts.car_floor_pos(car, sim.clock.sub_fraction())
		if car.state == LiftCar.State.MOVING and prev >= 0.0:
			var v := absf(fp - prev) * 120.0
			best = maxf(best, v)
			run_t += 1.0 / 120.0; run_d += absf(fp - prev)
		prev = fp
	print("LIFT peak floors/real s ", snappedf(best, 0.001), " => s/floor ", snappedf(1.0 / best, 0.001) if best > 0 else -1, " mean while MOVING ", snappedf(run_d / run_t, 0.001) if run_t > 0 else -1, " (cfg lift_floor_s 0.1667 = 6 floors/s)")
	print("cfg floor_s ", sim.lifts.cfg.floor_s if "floor_s" in sim.lifts.cfg else "?", " door_s ", sim.lifts.cfg.door_s if "door_s" in sim.lifts.cfg else "?", " walk cells/real s at x1 ", sim.config.walk_speed * sim.clock.minutes_per_real_second())
	quit()
