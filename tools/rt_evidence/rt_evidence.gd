extends Node
## R9 capture wrapper: runs src/main.tscn with the given --evidence-* user args, then (after the
## evidence setup has paused the sim) resumes it at --rt-speed=N (default 1) so the capture shows
## live real-time motion. Usage: godot ... res://tools/rt_evidence/rt_evidence.tscn -- --evidence-lifts --rt-speed=1

func _ready() -> void:
	var main: Node = load("res://src/main.tscn").instantiate()
	add_child(main)
	var speed := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rt-speed="):
			speed = int(a.substr(11))
	await get_tree().process_frame
	await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rt-zoom="):
			main._camera.set_zoom_index(int(a.substr(10)))
		if a.begins_with("--rt-center="):  # "cellX,floorY": cell offset from the lift evidence shaft, floor units (negative = up)
			var p := a.substr(12).split(",")
			main._camera.center_on(Vector2((main.LIFT_EVIDENCE_X + float(p[0])) * TowerGrid.CELL_W, float(p[1]) * TowerGrid.FLOOR_H))
	main.sim.set_speed(speed)
	print("[rt] speed ", main.sim.speed(), " clock ", main.sim.clock.time_text())


func _process(_d: float) -> void:
	var m := get_child(0)
	if Engine.get_process_frames() % 60 == 0 and m.get("sim") != null and not OS.get_cmdline_user_args().has("--rt-quiet"):
		print("[rt] f", Engine.get_process_frames(), " ", m.sim.clock.time_text(), " speed ", m.sim.speed())


func _physics_process(_d: float) -> void:
	if not OS.get_cmdline_user_args().has("--rt-cars"):
		return
	var m := get_child(0)
	if m.get("sim") == null or Engine.get_physics_frames() % 60 != 0:
		return
	var line := ""
	for uid: int in m.sim.lifts.shaft_uids():
		for car: LiftCar in m.sim.lifts.shaft(uid).cars:
			line += " s%d.c%d:%.2f/st%d/r%d" % [uid, car.idx, m.sim.lifts.car_floor_pos(car, m.sim.clock.sub_fraction()), car.state, car.riders.size()]
	print("[rt] cars ", m.sim.clock.time_text(), line)
