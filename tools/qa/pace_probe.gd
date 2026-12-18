extends SceneTree
const FL := 10
const SX := 58
func _init() -> void:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	model.variants = RoomVariants.load_from_file("res://assets/data/room_variants.json")
	model.funds *= 100
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	print("lobby x ", x_lo, "..", x_hi)
	for f in range(1, FL + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1): cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	model.place_shaft("lift", Vector2i(SX, 0), FL + 1)
	for f in range(1, FL + 1):
		var x := x_lo
		while x <= x_hi:
			var ex := model.placement_at(Vector2i(x, f))
			if ex != null: x = ex.cell.x + ex.width; continue
			if model.place("office", Vector2i(x, f)) == TowerModel.Result.OK: x += catalog.get_def("office").width
			else: x += 1
	var sim := Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file())
	sim.sync_with_model()
	var guard := 5000
	while guard > 0 and not (sim.clock.minute_of_day() == 470 and not sim.clock.is_weekend() and sim.clock.day() >= 1):
		sim.step_minute(); guard -= 1
	print("start ", sim.clock.time_text(), " pop ", sim.population(), " speeds ", sim.config.speeds, " walk ", sim.config.walk_speed)
	sim.set_speed(1)
	# find shaft car
	var shaft_uid := model.placement_at(Vector2i(SX, 0)).uid
	var sh = sim.lifts.shaft(shaft_uid)
	print("cars ", sh.cars.size())
	var dt := 1.0 / 60.0
	var t := 0.0
	var follow := -1
	var last_state := {}
	var prev := {}
	var maxstep := {}
	var car_log := []
	var prev_car_state := -1
	var prev_car_floor := -1.0
	var state_t0 := 0.0
	var walk_samples := {}
	var tl := {}  # uid -> list of [t, state, x, floorpos]
	var next_sample := 0.0
	var car := sh.cars[0] as LiftCar
	while t < 790.0:
		sim.advance(dt)
		t += dt
		# car trace: per frame
		var fp := sim.lifts.car_floor_pos(car, 0.0)
		if car.state != prev_car_state or (car.state == LiftCar.State.MOVING and int(fp * 1000.0) % 1000 == 0 and false):
			car_log.append([snappedf(t, 0.01), car.state, snappedf(fp, 0.01), car.floor, car.riders.size()])
			prev_car_state = car.state
		if (t>=718.0 and t<=722.0) or (t>=778.0 and t<=782.0):
			for v in sim.people_views():
				if v.uid == 23:
					print("F t=%.3f minute=%d td=%d/%d st=%d x=%.2f fp=%.2f" % [t, sim.clock.minute, sim.clock.ticks_done, sim.clock.ticks_per_minute, v.state, v.x, v.floor_pos])
		if t >= next_sample:
			next_sample += 1.0
			for v in sim.people_views():
				var u: int = v.uid
				if not tl.has(u): tl[u] = []
				tl[u].append([snappedf(t, 0.1), v.state, snappedf(v.x, 0.1), snappedf(v.floor_pos, 0.01), v.car_index])
	# car log summary
	print("CAR LOG (t, state[0 idle 1 moving 2 dopen 3 loading 4 dclose], floorpos, floor, riders) first 60")
	for i in range(mini(60, car_log.size())): print(car_log[i])
	# find a person with a lift trip: states include 5 and 6
	var best := -1
	var best_len := 0
	for u in tl:
		var s := {}
		for r in tl[u]: s[r[1]] = true
		if s.has(5) and s.has(6) and s.has(0):
			var n: int = tl[u].size()
			if best == -1 or tl[u][0][0] < tl[best][0][0]: best = u
	print("followed ", best)
	if best != -1:
		var prevr = null
		var mx := 0.0
		for r in tl[best]:
			if r[1]==3 and prevr!=null and prevr[1]==3: continue
			if prevr != null and r[1] != 4 and prevr[1] != 4:
				var dx := absf(r[2] - prevr[2])
				if r[1] == 0 and prevr[1] == 0 and absf(r[3]-prevr[3]) < 0.01: mx = maxf(mx, dx)
			print("t=%s st=%d x=%s fp=%s car=%d" % [r[0], r[1], r[2], r[3], r[4]])
			prevr = r
		print("max 1s WALKING x-step (cells) ", mx)
	# also stair user
	quit()
