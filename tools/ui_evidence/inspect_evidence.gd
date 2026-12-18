extends Node
## Capture wrapper for the Inspect pop-up and Tower report (run with --write-movie).
## Usage: godot --path . res://tools/ui_evidence/inspect_evidence.tscn --resolution WxH -- --evidence-red --ie=office|apartment|shop|report
## Builds on the --evidence-red tower (offices, ground stairs cut), swaps a few rooms for an apartment and a
## snack bar, then FORCES grades and complaint counters (the real quarter rating is too slow to wait for)
## so every room type shows a complaint: the offices are unreachable/overloaded.

func _ready() -> void:
	var main: Node = load("res://src/main.tscn").instantiate()
	add_child(main)
	for i in 4:
		await get_tree().process_frame
	var mode := "office"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ie="):
			mode = a.substr(5)
	var model: TowerModel = main.model
	var sim: Simulation = main.sim
	var hud: Hud = main._hud
	hud.close_card()
	var offices: Array[TowerModel.Placement] = []
	for p: TowerModel.Placement in model.placements():
		if p.def_id == "office":
			offices.append(p)
	var spots: Array[Vector2i] = [offices[0].cell, offices[1].cell]
	for c: Vector2i in spots:
		model.bulldoze(c)
	model.funds *= 10
	var apt_ok := model.place("apartment", spots[0])
	var shop_ok := TowerModel.Result.OK
	model.place("stairs", Vector2i(56, 0))  # reconnect so apartments and the shop get tenants and visitors; cut again below
	for k in range(2, offices.size()):
		model.bulldoze(offices[k].cell)
		shop_ok = model.place("snack_bar", offices[k].cell)
		if shop_ok == TowerModel.Result.OK:
			break
	print("[ie] place apartment ", apt_ok, " shop ", shop_ok)
	sim.sync_with_model()
	for i in 1500:
		sim.step_minute()
	model.bulldoze(Vector2i(56, 0))
	sim.sync_with_model()
	var n := 0
	for p: TowerModel.Placement in model.placements():
		if p.def_id == "stairs":
			continue
		var fs: FacilityState = sim.facility_state(p.uid)
		if fs == null:
			continue
		n += 1
		fs.grade = FacilityState.Grade.RED if n % 3 != 0 else FacilityState.Grade.AMBER
		fs.reachable = false if p.def_id == "office" else fs.reachable
		fs.wait_minutes = 60.0
		fs.failed_trips = 6
		fs.crowd_stress = 40.0
		fs.turned_away = 8
	sim.set_speed(0)
	print("[ie] complaints ", sim.content_complaints().size())
	if mode == "report":
		hud.set_tower_report(true)
		return
	var want := {"office": "office", "apartment": "apartment", "shop": "snack_bar"}[mode] as String
	var best: TowerModel.Placement = null
	for p: TowerModel.Placement in model.placements():
		if p.def_id == want:
			best = p
			break
	if best == null:
		print("[ie] no ", want)
		return
	main._camera.center_on(Vector2(float(best.cell.x * TowerGrid.CELL_W), -float(best.cell.y) * TowerGrid.FLOOR_H))
	hud.show_inspect_card(best)
	print("[ie] ", want, " uid ", best.uid, " ", sim.inspect_info(best.uid))
