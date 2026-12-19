class_name Main
extends Node
## Game root: builds the model, wires view, camera, build controller and HUD.
##
## Command-line evidence args (after `--`) let a cloud capture put the game in a known
## state deterministically, e.g. `-- --evidence-tower`. See production/qa/README.md.
## Implements milestone 1 (tower view + floor placement), design/GDD.md sections 2 and 11.

const CATALOG_PATH := "res://assets/data/facilities.json"
const SIM_CONFIG_PATH := "res://assets/data/simulation.json"
const VARIANTS_PATH := "res://assets/data/room_variants.json"
const DAY_NIGHT_PATH := "res://assets/data/day_night.json"
const SKY := Color("#9CC9E8")  ## Fallback clear colour; equals the day horizon colour in day_night.json.
const EVIDENCE_HOVER := Vector2i(36, 11)
const EVIDENCE_QUEUE_MIN_WAITING := 8  ## people queuing at once before the queue capture holds

var model: TowerModel
var catalog: FacilityCatalog
var sim: Simulation
var _audio_hooks: AudioHooks  ## Keeps the audio signal wiring alive.
var save_session: SaveSession
var settings: SettingsStore
var _pause: PauseMenu
var _menu_layer: CanvasLayer
var _prior_speed: int = -1  ## Sim speed to restore when the pause menu closes; -1 when not paused by it.
var _sub_menu: Control  ## Save, Load or Options screen open over the pause menu.
var _people_view: PeopleView
var _lift_view: LiftView
var _day_night: DayNight
var _sky: SkyBackdrop
var _glow: GlowLayer
var _detail_layer: DetailLayer
var _events_ui: EventsUi
var _events_overlay: EventsOverlay
var _tutorial: TutorialHost  ## Guide; starts on Help (or on launch when `tutorial/auto_start` is set).
var _sky_step_minute: float = -1.0  ## Quantised minute of the last sky update.
var _sky_step_dark: float = -1.0  ## Quantised darkness of the last sky update.
var _ambient_minute: float = -1.0  ## Clock time of the last ambient update.

@onready var _view: TowerView = %TowerView
@onready var _camera: CameraRig = %CameraRig
@onready var _controller: BuildController = %BuildController
@onready var _hud: Hud = %Hud


## Connects the touch path: HUD blocker rects for touch-down, Confirm bar, floating cluster, detail card.
## Spec: design/ui/touch-controls-spec.md sections 3, 5 and 6.
func _wire_touch_ui() -> void:
	_camera.set_touch_ui_blocker(_hud.blocks_point)
	_hud.confirm_pressed.connect(_controller.confirm)
	_hud.cancel_pressed.connect(_controller.cancel)
	_hud.zoom_pressed.connect(func(step: int) -> void:
		_camera.zoom_step_at(step, _camera.get_viewport_rect().size * 0.5))
	_hud.hand_toggled.connect(func(on: bool) -> void: _controller.hand_mode = on)
	_hud.quick_build_toggled.connect(func(on: bool) -> void: settings.set_value("quick_build", on))
	_controller.pending_changed.connect(_hud.set_pending)
	_controller.inspect_card_requested.connect(_hud.show_cell_card)
	_controller.inspect_card_dismissed.connect(_hud.close_card)
	_controller.tool_changed.connect(func(_t: int, _id: String) -> void:
		_hud.set_touch_toggles(_controller.hand_mode, _controller.quick_build))
	_hud.floor_jump_requested.connect(func(f: int) -> void: _camera.jump_to_floor(f))
	_hud.minimap_pan_requested.connect(func(w: Vector2) -> void: _camera.pan_to_world(w))
	_camera.input_mode.input_mode_changed.connect(func(m: int) -> void:
		_hud.set_touch_mode(m == InputModeService.Mode.TOUCH))
	_hud.set_touch_mode(_camera.input_mode.is_touch())
	_apply_touch_settings()
	settings.changed.connect(func(key: String, _v: Variant) -> void:
		if key == "quick_build" or key == "left_handed":
			_apply_touch_settings()
		elif key == "reduce_motion":
			_hud.reduce_motion = bool(settings.get_value("reduce_motion")))


## Pushes the quick_build and left_handed settings to BuildController, Hud and the cluster toggles.
func _apply_touch_settings() -> void:
	_controller.quick_build = bool(settings.get_value("quick_build"))
	_hud.left_handed = bool(settings.get_value("left_handed"))
	_hud.reduce_motion = bool(settings.get_value("reduce_motion"))
	_hud.set_touch_toggles(_controller.hand_mode, _controller.quick_build)


func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY)
	var args := evidence_args(OS.get_cmdline_user_args())
	var big := BigTower.parse_options(OS.get_cmdline_user_args(), _web_query())
	if big["enabled"]:
		var b := BigTower.build_scaled(BigTower.DEFAULT_FLOORS, BigTower.DEFAULT_POPULATION)
		catalog = b["catalog"]
		model = b["model"]
	else:
		catalog = FacilityCatalog.load_from_file(CATALOG_PATH)
		model = TowerModel.new(catalog)
		model.variants = RoomVariants.load_from_file(VARIANTS_PATH)
	settings = SettingsStore.shared()
	settings.load_file()
	InputActions.register_all(settings)
	settings.apply_all(get_window())

	_view.camera = _camera
	_view.setup(model)
	_controller.setup(model, _view, _camera, catalog)
	_hud.setup(model, catalog)

	sim = Simulation.new(model, SimConfig.load_from_file(SIM_CONFIG_PATH), PrestigeConfig.load_from_file())
	_lift_view = LiftView.new()
	_lift_view.name = "LiftView"
	_view.add_child(_lift_view)  # before PeopleView: figures draw in front of cars
	_lift_view.setup(model, sim, _camera)
	_people_view = PeopleView.new()
	_people_view.name = "PeopleView"
	_view.add_child(_people_view)  # child of the tower view: drawn in front of facilities
	_people_view.setup(sim, _camera)
	_view.bind_dirty(func(uid: int) -> bool: return sim.room_state(uid) == FacilityState.Room.DIRTY, sim.minute_ticked, sim.room_dirty_changed)
	_hud.bind_simulation(sim)
	_hud.attach_rent_panel()
	_events_ui = _hud.attach_events_ui()
	_hud.problem_jump_requested.connect(func(fl: int, x: int) -> void: _camera.focus_cell(Vector2i(x, fl)))
	_events_overlay = EventsOverlay.new()
	_events_overlay.name = "EventsOverlay"
	_view.add_child(_events_overlay)  # above facilities and people; draws only while an event is active
	_events_overlay.setup(sim, _camera)
	_audio_hooks = AudioHooks.bind(Audio, _controller, model, sim, _hud)
	sim.frame_budget_ms = sim.config.frame_budget_ms
	save_session = SaveSession.new(model, sim, settings)
	save_session.deferred_autosave = true
	var ceremony := LandmarkCeremony.new()  # B2: Landmark card, auto-pause and autosave
	ceremony.name = "LandmarkCeremony"
	add_child(ceremony)
	ceremony.setup(sim, save_session)
	save_session.finished.connect(_on_save_finished)
	_setup_day_night()
	_setup_details()
	_controller.shaft_selected.connect(_hud.show_shaft)

	_hud.item_chosen.connect(func(id: String) -> void: _controller.select_tool(BuildController.Tool.PLACE, id))
	_hud.tool_chosen.connect(func(t: int) -> void: _controller.select_tool(t))
	_hud.undo_pressed.connect(_controller.undo)
	_hud.lines_utility_chosen.connect(_controller.set_lines_utility)
	_controller.utilities = sim.utilities
	_hud.show_in_utility_view.connect(_on_show_in_utility_view)
	_controller.lines_utility_changed.connect(_hud.set_lines_utility)
	var lines_overlay := LinesOverlay.new()
	lines_overlay.name = "LinesOverlay"
	_view.add_child(lines_overlay)  # utility lines of the chosen utility, only while the Lines tool is armed
	lines_overlay.setup(model, _controller, _camera)
	lines_overlay.bind_simulation(sim)  # room service tags (04-ux s3.2)
	_controller.handle_limit_provider = _hud.right_dock_left_edge
	_hud.pointer_over_ui_changed.connect(_controller.set_pointer_over_ui)
	_controller.status_changed.connect(_on_controller_status)
	_hud.inspect_card_closed.connect(func() -> void:
		if _controller.tool == BuildController.Tool.INSPECT:
			_controller.handle_escape())  # X on the pop-up clears the selection like Esc
	_wire_touch_ui()
	_controller.tool_changed.connect(_hud.set_active)
	_controller.utility_view_changed.connect(_hud.set_utility_view)
	_controller.selection_changed.connect(_on_selection_changed)

	_hud.lift_overlay_toggled.connect(_lift_view.set_overlay)
	_controller.placement_committed.connect(_hud.notify_placement_committed)
	_controller.placement_rejected.connect(_hud.notify_placement_rejected)

	_tutorial = TutorialHost.new()
	_tutorial.name = "TutorialHost"
	add_child(_tutorial)
	_tutorial.setup(_hud, model, sim, _controller)
	_hud.help_requested.connect(_tutorial.on_help_requested)

	_setup_pause_menu()
	_hud.menu_requested.connect(_pause.open_menu)  # top bar menu button, same as Esc with nothing to cancel
	_frame_start()
	if SaveSession.pending_load_slot == "" and not big["enabled"]:
		StarterCore.apply(model, sim.utilities.cfg)  # new game only (01 s12); a loaded save never gets it
	_tutorial.start_if_auto()
	if SaveSession.pending_load_slot != "":
		save_session.load_pending()  # the menu asked for a saved tower
	elif big["enabled"]:
		_camera.edge_scroll_enabled = false
		_fast_forward_to_rush()
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2), -2.5 * TowerGrid.FLOOR_H))
		if not sim.set_speed(big["speed"]):
			sim.set_speed(sim.config.speeds.max())  # not a ladder step (the perf default predates the two-clock ladder)
		var overlay := PerfOverlay.new()
		overlay.name = "PerfOverlay"
		overlay.setup(sim)
		add_child(overlay)
		print("[evidence] bigtower, %s, population %d, speed %d" % [sim.clock.time_text(), sim.population(), sim.speed()])
	elif args.has("--evidence-lobby") or args.has("--evidence-lobby-zoom1") or args.has("--evidence-lobby-wide"):
		# Default starting tower: full 60-cell ground lobby run plus ten floors; ground floor in view.
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		sim.set_speed(0)
		if _evidence_daynight_minute(args) >= 0:
			_fast_forward_to_rush(_evidence_daynight_minute(args))
		var lcx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		if args.has("--evidence-lobby-wide"):  # 0.25x: about two thirds of the run
			_camera.set_zoom_index(0)
			_camera.center_on(Vector2(lcx - 8.0 * TowerGrid.CELL_W, 0.83 * TowerGrid.FLOOR_H))
		elif args.has("--evidence-lobby-zoom1"):
			_camera.set_zoom_index(2)
			_camera.center_on(Vector2(lcx, -0.13 * TowerGrid.FLOOR_H))
		else:
			_camera.set_zoom_index(1)
			_camera.center_on(Vector2(lcx, 0.16 * TowerGrid.FLOOR_H))
		print("[evidence] lobby run, %d lobby cells" % _count_structure("lobby"))
	elif _evidence_daynight_minute(args) >= 0 and not args.has("--evidence-anim") and not args.has("--evidence-m5-rooms-wide") and not args.has("--evidence-critic-transit") and not args.has("--evidence-skygarden") and not args.has("--evidence-offices") and not args.has("--evidence-wave3") and not args.has("--evidence-shops") and not args.has("--evidence-details") and not args.has("--evidence-details-food") and not args.has("--evidence-tv") and not args.has("--evidence-food") and not args.has("--evidence-home") and not args.has("--evidence-sleep") and not args.has("--evidence-zones") and not args.has("--evidence-homes") and not args.has("--evidence-homedetails") and not args.has("--evidence-shopdetails") and not args.has("--evidence-tanks") and not args.has("--evidence-tank") and not args.has("--evidence-guests") and not args.has("--evidence-standrooms"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		_fast_forward_to_rush(_evidence_daynight_minute(args))
		var dcx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(0)  # wide: tower plus sky, sun/moon and skyline
		_camera.center_on(Vector2(dcx, (-1.5 if args.has("--evidence-ground") else -5.0) * TowerGrid.FLOOR_H))  # --evidence-ground frames street level and skyline
		print("[evidence] daynight, %s" % sim.clock.time_text())
	elif args.has("--evidence-tower"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		_camera.frame_rect(Rect2(
			float(catalog.start_lobby_x * TowerGrid.CELL_W) - 96.0 * TowerGrid.LEGACY_SCALE, float(-12 * TowerGrid.FLOOR_H),
			float(catalog.start_lobby_width * TowerGrid.CELL_W) + 192.0 * TowerGrid.LEGACY_SCALE, float(12 * TowerGrid.FLOOR_H)))
		# The tower is taller than the screen at the smallest zoom; bias towards the top so the
		# ghost on floor 11 stays visible above the HUD.
		_camera.center_on(Vector2(_camera.position.x, -800.0 * TowerGrid.LEGACY_SCALE))
		_controller.select_tool(BuildController.Tool.PLACE, "floor")
		_controller.set_hover_cell(EVIDENCE_HOVER)
		if args.has("--evidence-touch"):
			_hud.set_touch_mode(true)
		if args.has("--evidence-inspect-card"):  # opens the top-right pop-up for a non-lobby facility (layout evidence)
			var ps := model.placements()
			var pick: TowerModel.Placement = ps[ps.size() - 1] if not ps.is_empty() else null
			for cand in ps:
				if cand.def_id != "lobby" and cand.def_id != "stairs":
					pick = cand
					break
			_hud.show_inspect_card(pick)
		print("[evidence] tower")
	elif args.has("--evidence-move") or args.has("--evidence-move-rail"):
		# MOVE tool: rail with the Move button active; --evidence-move also carries an office (ghost shown).
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		_camera.frame_rect(Rect2(
			float(catalog.start_lobby_x * TowerGrid.CELL_W) - 96.0 * TowerGrid.LEGACY_SCALE, float(-12 * TowerGrid.FLOOR_H),
			float(catalog.start_lobby_width * TowerGrid.CELL_W) + 192.0 * TowerGrid.LEGACY_SCALE, float(12 * TowerGrid.FLOOR_H)))
		_camera.center_on(Vector2(_camera.position.x, -800.0 * TowerGrid.LEGACY_SCALE))
		_controller.select_tool(BuildController.Tool.MOVE)
		if args.has("--evidence-move"):
			var src_cell := Vector2i(catalog.start_lobby_x + 2, 3)
			_controller.call("_pick_up_at", src_cell)  # pick up the office on floor 3 (_left_pressed would re-read the mouse)
			_controller.set_hover_cell(Vector2i(EVIDENCE_HOVER.x, 9))  # ghost over a different floor
		print("[evidence] move, moving uid %d" % _controller.moving_uid())
	elif args.has("--evidence-lines"):
		# LINES tool: starter-core plants, shaft and risers, a tower above, and a mid-drag power branch ghost.
		_camera.edge_scroll_enabled = false
		var ucfg: UtilityConfig = model.lines.config
		ucfg.enforce = true
		ucfg.starter_core = true
		StarterCore.apply(model, ucfg)
		_build_evidence_tower()
		ucfg.enforce = false
		var shaft_x := catalog.start_lobby_x + 20
		for pl: TowerModel.Placement in model.placements():
			if pl.def_id == "utility_shaft":
				shaft_x = pl.cell.x
		_camera.frame_rect(Rect2(
			float(catalog.start_lobby_x * TowerGrid.CELL_W) - 96.0 * TowerGrid.LEGACY_SCALE, float(-12 * TowerGrid.FLOOR_H),
			float(catalog.start_lobby_width * TowerGrid.CELL_W) + 192.0 * TowerGrid.LEGACY_SCALE, float(14 * TowerGrid.FLOOR_H)))
		_controller.stage_lines_stroke("power", Vector2i(shaft_x, 4), Vector2i(shaft_x + 7, 4), Vector2(120.0, 3.0))
		print("[evidence] lines, shaft x %d, power cells %d" % [shaft_x, model.lines.cell_count("power", LineNetwork.RISER) + model.lines.cell_count("power", LineNetwork.BRANCH)])
	elif args.has("--evidence-lines-tags") or args.has("--evidence-utility-normal"):
		# LINES tool with the overlay on: starter core auto-connects the rooms left of the shaft; the power plant is
		# one load short (one room Overloaded) and the rooms right of the shaft stay unconnected (04-ux s3.2).
		_camera.edge_scroll_enabled = false
		var gcfg: UtilityConfig = model.lines.config
		gcfg.enforce = true
		gcfg.starter_core = true
		StarterCore.apply(model, gcfg)
		_build_evidence_tower()
		var gshaft_x := catalog.start_lobby_x + 20
		for pl: TowerModel.Placement in model.placements():
			if pl.def_id == "utility_shaft":
				gshaft_x = pl.cell.x
		sim.utilities.update(sim.tier())
		var plant_used := 0
		for pl: TowerModel.Placement in model.placements():
			if pl.def_id == "power_station":
				plant_used = int(sim.utilities.plant_usage(pl.uid).get("load", 0))
		catalog.get_def("power_station").sim["plant_cap"] = maxi(1, plant_used - 1)  # one room short: one is shed
		sim.utilities.invalidate()
		sim.utilities.update(sim.tier())
		_camera.frame_rect(Rect2(
			float(gshaft_x * TowerGrid.CELL_W) - 100.0 * TowerGrid.LEGACY_SCALE, float(-6 * TowerGrid.FLOOR_H),
			360.0 * TowerGrid.LEGACY_SCALE, float(6 * TowerGrid.FLOOR_H)))
		if not args.has("--evidence-utility-normal"):  # normal view: same tower, Utility view left off
			_controller.select_tool(BuildController.Tool.LINES)
			_controller.set_lines_utility("power")
		var counts := {}
		for pl: TowerModel.Placement in model.placements():
			if sim.utilities.draws(pl.uid, "power"):
				var gst: int = sim.utilities.state(pl.uid, "power")
				counts[gst] = int(counts.get(gst, 0)) + 1
		print("[evidence] lines-tags, power state counts (0 none, 3 shed, 5 ok): ", counts)
	elif args.has("--evidence-lines-touch"):
		# LINES tool on touch: starter core, a painted power branch left as a pending ghost, Confirm bar visible.
		_camera.edge_scroll_enabled = false
		var tcfg: UtilityConfig = model.lines.config
		tcfg.enforce = true
		tcfg.starter_core = true
		StarterCore.apply(model, tcfg)
		_build_evidence_tower()
		tcfg.enforce = false
		var tshaft_x := catalog.start_lobby_x + 20
		for pl: TowerModel.Placement in model.placements():
			if pl.def_id == "utility_shaft":
				tshaft_x = pl.cell.x
		_camera.frame_rect(Rect2(
			float(catalog.start_lobby_x * TowerGrid.CELL_W) - 96.0 * TowerGrid.LEGACY_SCALE, float(-12 * TowerGrid.FLOOR_H),
			float(catalog.start_lobby_width * TowerGrid.CELL_W) + 192.0 * TowerGrid.LEGACY_SCALE, float(14 * TowerGrid.FLOOR_H)))
		_hud.set_touch_mode(true)
		_controller.select_tool(BuildController.Tool.LINES)
		_controller.stage_lines_touch_stroke("power", Vector2i(tshaft_x, 4), Vector2i(tshaft_x + 7, 4))
		print("[evidence] lines-touch, shaft x %d, pending %s" % [tshaft_x, _controller.has_pending()])
	elif args.has("--evidence-anim"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		_fast_forward_to_rush(maxi(_evidence_daynight_minute(args), 510) if _evidence_daynight_minute(args) < 0 else _evidence_daynight_minute(args))
		if args.has("--evidence-anim-pilot"):
			_people_view.debug_force_sheet = 0  # pilot character char_body1_cw1 (AR-018)
		var acx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(acx, -2.5 * TowerGrid.FLOOR_H))
		print("[evidence] anim, %s, population %d" % [sim.clock.time_text(), sim.population()])
	elif args.has("--evidence-people"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		_fast_forward_to_rush()
		# Close-up on the lower floors so figures are legible.
		var cx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(cx, -2.5 * TowerGrid.FLOOR_H))
		print("[evidence] people, %s, population %d, visible %d" % [sim.clock.time_text(), sim.population(), sim.people_views().size()])
	elif args.has("--evidence-quarter"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		_advance_through_quarter()
		var qx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(qx, -2.5 * TowerGrid.FLOOR_H))
		print("[evidence] quarter, %s, quarters settled %d" % [sim.clock.time_text(), sim.ledgers().size()])
	elif args.has("--evidence-queue"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower(true)
		_fast_forward_to_queue()
		var sx := 56.0 * TowerGrid.CELL_W
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(sx, -1.0 * TowerGrid.FLOOR_H))
		var q := 0
		for v in sim.people_views():
			if v.state == Person.State.QUEUING:
				q += 1
		print("[evidence] queue, %s, visible %d, queuing %d" % [sim.clock.time_text(), sim.people_views().size(), q])
	elif args.has("--evidence-red"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower(true)
		_cut_stairs_after_move_in()
		_advance_through_quarter()
		var worst := _worst_facility()
		var wx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(wx, -2.5 * TowerGrid.FLOOR_H))
		if worst != null:
			_hud.inspect_placement(worst)
			print("[evidence] red: ", _hud.facility_text(worst))
	elif args.has("--evidence-lifts") or args.has("--evidence-lift-overlay"):
		_camera.edge_scroll_enabled = false
		_build_evidence_lift_tower()
		_fast_forward_to_lift_rush()
		_lift_view.set_overlay(args.has("--evidence-lift-overlay"))
		var lx := float(LIFT_EVIDENCE_X * TowerGrid.CELL_W) + 2.0 * TowerGrid.CELL_W
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(lx, -3.2 * TowerGrid.FLOOR_H))
		var wait := 0
		for v in sim.people_views():
			if v.state == Person.State.LIFT_WAIT:
				wait += 1
		print("[evidence] lifts, %s, population %d, waiting %d, overlay %s" % [sim.clock.time_text(), sim.population(), wait, args.has("--evidence-lift-overlay")])
	elif args.has("--evidence-lift-editor"):
		_camera.edge_scroll_enabled = false
		_build_evidence_lift_tower()
		_fast_forward_to_rush()
		var ex := float(LIFT_EVIDENCE_X * TowerGrid.CELL_W) + 2.0 * TowerGrid.CELL_W
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(ex, -3.2 * TowerGrid.FLOOR_H))
		var shaft := model.placement_at(Vector2i(LIFT_EVIDENCE_X, 0))
		if shaft != null:
			_hud.show_shaft(shaft.uid)
		print("[evidence] lift editor, %s, shaft %d" % [sim.clock.time_text(), shaft.uid if shaft != null else -1])
	elif args.has("--evidence-sky"):
		_camera.edge_scroll_enabled = false
		_build_evidence_sky_tower()
		_fast_forward_to_rush()
		var kx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(kx, -13.5 * TowerGrid.FLOOR_H))
		var cnt := {}
		for pl in model.placements():
			cnt[pl.def_id] = int(cnt.get(pl.def_id, 0)) + 1
		print("[evidence] sky placements ", cnt, " tier ", model.tier)
		print("[evidence] sky, %s, population %d, visible %d" % [sim.clock.time_text(), sim.population(), sim.people_views().size()])
	elif args.has("--evidence-m5-facilities"):
		_camera.edge_scroll_enabled = false
		_build_evidence_sky_tower()
		sim.set_speed(0)
		var fx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(fx, -16.0 * TowerGrid.FLOOR_H))
		print("[evidence] m5 facilities")
	elif args.has("--evidence-rent-panel"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		sim.set_speed(0)
		var rp := model.placement_at(Vector2i(catalog.start_lobby_x, 1))
		var rpx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(rpx, -2.0 * TowerGrid.FLOOR_H))
		if rp != null:
			_hud.inspect_placement(rp)
		print("[evidence] rent panel, uid %d" % (rp.uid if rp != null else -1))
	elif args.has("--evidence-poses"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower(true)
		_fast_forward_to_queue()
		_force_evidence_stress()
		var px := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(56.0 * TowerGrid.CELL_W, -1.0 * TowerGrid.FLOOR_H))
		var counts := {}
		for v in sim.people_views():
			var k := "%s/%s" % [Person.State.keys()[v.state], StressModel.Tint.keys()[v.tint]]
			counts[k] = int(counts.get(k, 0)) + 1
		print("[evidence] poses, %s, state/tint counts %s" % [sim.clock.time_text(), counts])
	elif _evidence_tab(args) != "" and not args.has("--evidence-m7-basement"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		_hud.show_tab(_evidence_tab(args))
		if args.has("--evidence-tray"):  # open the build tray on that tab at start (no slide: Reduce motion)
			_hud.reduce_motion = true
			_hud.open_tray(_evidence_tab(args))
		print("[evidence] tab ", _evidence_tab(args))

	elif args.has("--evidence-tower-report"):
		_evidence_m4_tower(1)
		_hud.set_tower_report(true)
		print("[evidence] tower report, %s, quarters settled %d" % [sim.clock.time_text(), sim.ledgers().size()])
	elif args.has("--evidence-shortages"):
		# Hotel tower (offices, hotel rooms, service lift) with ONE snack bar, two sim days run, then the
		# supply fill states seeded directly (staging only) so the Shortages tab shows four rows.
		_camera.edge_scroll_enabled = false
		_build_evidence_hotel_tower()
		var bar_res := model.place("snack_bar", Vector2i(catalog.start_lobby_x + 48, 1))
		print("[evidence] snack bar place result ", bar_res)
		sim.sync_with_model()
		for _m in range(sim.config.minutes_per_day * 2):
			sim.step_minute()
		sim.set_speed(0)
		_evidence_seed_shortages()
		_hud.reduce_motion = true
		_hud.set_tower_report(true)
		_hud.set_report_tab("shortages")
		var srows := sim.supply_report()
		print("[evidence] shortages, %s, rows %d, severities %s" % [sim.clock.time_text(), srows.size(), srows.map(func(r: Dictionary) -> int: return int(r["severity"]))])
	elif args.has("--evidence-finance-report"):
		_evidence_m4_tower(3)
		_hud.set_finance_report(true)
		print("[evidence] finance report, %s, quarters settled %d" % [sim.clock.time_text(), sim.ledgers().size()])
	elif args.has("--evidence-staff-ledger"):
		# Tier II hotel tower (cleaning crew) plus a security post, two quarters closed, Finance report open.
		_camera.edge_scroll_enabled = false
		_build_evidence_hotel_tower()
		model.place("security_post", Vector2i(catalog.start_lobby_x + 44, 1))
		model.funds = model.funds * 3
		_advance_through_quarter(2)
		_hud.set_finance_report(true)
		print("[evidence] staff ledger, %s, staff split %s" % [sim.clock.time_text(), Settlement.staff_split(Settlement.staff_rows(model))])
	elif args.has("--evidence-fire") or args.has("--evidence-power-cut") or args.has("--evidence-events-log") or args.has("--evidence-pests"):
		_camera.edge_scroll_enabled = false
		_build_evidence_hotel_tower()
		_fast_forward_to_hotel_evening()
		_evidence_events(args)
	elif args.has("--evidence-hotel"):
		_camera.edge_scroll_enabled = false
		_build_evidence_hotel_tower()
		_fast_forward_to_hotel_evening()
		var hx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(hx, -2.2 * TowerGrid.FLOOR_H))
		print("[evidence] hotel, %s, population %d, dirty %d, cleaners %d" % [sim.clock.time_text(), sim.population(), sim.dirty_count(), sim.cleaner_ids().size()])
	elif args.has("--evidence-guests"):
		# Hotel guests drawn inside their rooms (AR-027): the hotel tower at 21:30 of the first evening with a dirty room.
		_camera.edge_scroll_enabled = false
		_build_evidence_hotel_tower()
		_fast_forward_to_hotel_evening()
		var gguard := sim.config.minutes_per_day * 3
		var gtarget := _evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 1290  # --evidence-daynight=HH:MM overrides 21:30
		while sim.clock.minute_of_day() != gtarget and gguard > 0:
			sim.step_minute()
			gguard -= 1
		var gx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(gx, -2.2 * TowerGrid.FLOOR_H))
		print("[evidence] guests, %s, population %d" % [sim.clock.time_text(), sim.population()])
	elif args.has("--evidence-visit-shops"):
		# Visit shops (boutique, bistro) with visitors drawn inside during their dwell. Sim is paused at a busy moment.
		_camera.edge_scroll_enabled = false
		sim.tier_state.current = 3
		model.tier = 3
		model.funds = model.funds * 10
		model.lines.config.enforce = false  # evidence only: the starter core does not supply this tower
		var vx_lo := catalog.start_lobby_x
		var vx_hi := vx_lo + catalog.start_lobby_width - 1
		for vf in range(1, 3):
			var vcells: Array[Vector2i] = []
			for vx in range(vx_lo, vx_hi + 1):
				vcells.append(Vector2i(vx, vf))
			model.place_many("floor", vcells)
		model.place("stairs", Vector2i(vx_lo + 46, 0))  # clear of the boutique (x_lo+22..33) and the utility shaft (x_lo+20..21)
		model.place("stairs", Vector2i(vx_lo + 50, 1))
		model.place("bistro", Vector2i(vx_lo, 1))
		var bv := _evidence_arg_int(args, "--evidence-bistro-variant=", -1)  # evidence-only: force the bistro's sprite variant (2 = blue velvet chairs)
		if bv >= 0 and model.placement_at(Vector2i(vx_lo, 1)) != null:
			model.placement_at(Vector2i(vx_lo, 1)).variant = bv
		print("[evidence] visit-shops boutique f1 ", TowerModel.result_text(model.place("boutique", Vector2i(vx_lo + 22, 1))))
		print("[evidence] visit-shops boutique f2 ", TowerModel.result_text(model.place("boutique", Vector2i(vx_lo + 22, 2))))
		for vf in range(1, 3):  # offices fill the free floor cells so the census (visit demand) is not zero
			var ox := vx_lo
			while ox <= vx_hi - 8:
				if model.placement_at(Vector2i(ox, vf)) != null:
					var ex := model.placement_at(Vector2i(ox, vf))
					ox = ex.cell.x + ex.width
				elif model.place("office", Vector2i(ox, vf)) == TowerModel.Result.OK:
					ox += catalog.get_def("office").width
				else:
					ox += 1
		if args.has("--evidence-log-serves"):
			_people_view.debug_log_serves = true
		sim.sync_with_model()
		var vguard := sim.config.minutes_per_day * 6
		var ease_first := args.has("--evidence-bistro-ease")  # stop at the first visitor just arrived in the bistro (mid-ease) and close in on it
		var ease_x := -1.0
		while vguard > 0:
			sim.step_minute()
			vguard -= 1
			var inside := 0
			for pv in sim.people_views():
				if pv.role == "visitor" and pv.state == Person.State.USING:
					inside += 1
					if ease_first and pv.floor_pos > 0.5 and pv.floor_pos < 1.5 and pv.x < vx_lo + 22:
						ease_x = pv.x
			if args.has("--evidence-log-serves"):  # stop at 12:30 so arrivals happen live under the view
				if sim.clock.day() >= 1 and fmod(sim.clock.time_minutes(), 1440.0) >= 750.0:
					break
				continue
			if ease_first and ease_x >= 0.0:
				break
			if not ease_first and inside >= 2:
				break
		if ease_first:  # --evidence-bistro-extra=N: run N more minutes so the visitor has reached its chair (seated frame)
			for _m in _evidence_arg_int(args, "--evidence-bistro-extra=", 0):
				sim.step_minute()
		sim.set_speed(3 if args.has("--evidence-log-serves") else 0)  # log mode stays live so the view sees arrivals
		var vcx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(vcx - 6.0 * TowerGrid.CELL_W, -1.8 * TowerGrid.FLOOR_H))
		if ease_first:
			_camera.set_zoom_index(3)
			_camera.center_on(Vector2((float(vx_lo) + 6.0) * TowerGrid.CELL_W, -1.5 * TowerGrid.FLOOR_H))
		print("[evidence] visit shops, %s, population %d, drawn %d" % [sim.clock.time_text(), sim.population(), sim.people_views().size()])
	elif args.has("--evidence-snack-lunch"):
		# Snack bar with lunch diners seated on its chairs: offices on floors 1-2, run to about 12:30, then paused.
		_camera.edge_scroll_enabled = false
		var lx_lo := catalog.start_lobby_x
		var lx_hi := lx_lo + catalog.start_lobby_width - 1
		for lf in range(1, 3):
			var lcells: Array[Vector2i] = []
			for lx in range(lx_lo, lx_hi + 1):
				lcells.append(Vector2i(lx, lf))
			model.place_many("floor", lcells)
		model.place("stairs", Vector2i(lx_lo + 46, 0))
		model.place("stairs", Vector2i(lx_lo + 50, 1))
		model.place("snack_bar", Vector2i(lx_lo, 1))
		for lf in range(1, 3):
			var lox := lx_lo
			while lox <= lx_hi - 8:
				if model.placement_at(Vector2i(lox, lf)) != null:
					var lex := model.placement_at(Vector2i(lox, lf))
					lox = lex.cell.x + lex.width
				elif model.place("office", Vector2i(lox, lf)) == TowerModel.Result.OK:
					lox += catalog.get_def("office").width
				else:
					lox += 1
		sim.sync_with_model()
		var lguard := sim.config.minutes_per_day * 3
		var ldiners := 0
		while lguard > 0:
			sim.step_minute()
			lguard -= 1
			if sim.clock.minute_of_day() < 12 * 60 + 20:
				continue
			ldiners = 0
			for lv in sim.people_views():
				if lv.state == Person.State.USING and lv.role != "clerk" and lv.floor_pos > 0.5 and lv.floor_pos < 1.5 and lv.x < lx_lo + 12:
					ldiners += 1
			if ldiners >= 3 or sim.clock.minute_of_day() > 13 * 60:
				break
		sim.set_speed(0)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float((lx_lo + 6) * TowerGrid.CELL_W), -1.5 * TowerGrid.FLOOR_H))
		print("[evidence] snack lunch, %s, diners %d" % [sim.clock.time_text(), ldiners])
	elif args.has("--evidence-shop-staff"):
		# Shop clerks: snack bar, bistro and boutique on floor 1, staffed at about 12:00. Sim is paused.
		_camera.edge_scroll_enabled = false
		sim.tier_state.current = 3
		model.tier = 3
		model.funds = model.funds * 10
		var sx_lo := catalog.start_lobby_x
		var sx_hi := sx_lo + catalog.start_lobby_width - 1
		var scells: Array[Vector2i] = []
		for sx in range(sx_lo, sx_hi + 1):
			scells.append(Vector2i(sx, 1))
		model.place_many("floor", scells)
		model.place("stairs", Vector2i(sx_lo + 46, 0))
		var shop_x := sx_lo
		for shop_id: String in ["snack_bar", "bistro", "boutique"]:
			model.place(shop_id, Vector2i(shop_x, 1))
			shop_x += catalog.get_def(shop_id).width
		sim.sync_with_model()
		var sguard := sim.config.minutes_per_day * 3
		while sguard > 0 and not (sim.clock.minute_of_day() >= 12 * 60 and sim.clock.minute_of_day() < 13 * 60):
			sim.step_minute()
			sguard -= 1
		for _i in range(10):  # let the clerks finish their walk-in
			sim.step_minute()
		sim.set_speed(0)
		var scx := float((sx_lo + 22) * TowerGrid.CELL_W)  # centre of the three shops (x 30..74)
		_camera.set_zoom_index(0)  # 0.25x: all three shops (44 cells) fit the 1280 px frame
		_camera.center_on(Vector2(scx, -1.0 * TowerGrid.FLOOR_H))
		var clerks := 0
		for cuid in sim.person_ids():
			if sim.person(cuid).role == "clerk":
				clerks += 1
				print("[evidence] clerk x=%.1f loc=%d" % [sim.person(cuid).home_x, sim.person(cuid).loc])
		print("[evidence] shop staff, %s, clerks %d (shops at x %d..%d)" % [sim.clock.time_text(), clerks, sx_lo, shop_x])
	elif args.has("--evidence-shop-staff-close"):
		# Close-up of clerk anchors and browse spots: bistro (20 wide) and boutique (12 wide) side by side on
		# floor 1 at 0.5x, run until each holds a clerk and a visitor, then paused.
		_camera.edge_scroll_enabled = false
		sim.tier_state.current = 3
		model.tier = 3
		model.funds = model.funds * 10
		model.lines.config.enforce = false  # evidence only: the starter core does not supply this tower (no hatching, offices staffed)
		var cx_lo := catalog.start_lobby_x
		var cx_hi := cx_lo + catalog.start_lobby_width - 1
		for cf in range(1, 3):
			var ccells: Array[Vector2i] = []
			for cx in range(cx_lo, cx_hi + 1):
				ccells.append(Vector2i(cx, cf))
			model.place_many("floor", ccells)
		model.place("stairs", Vector2i(cx_lo + 46, 0))
		model.place("stairs", Vector2i(cx_lo + 50, 1))
		var bistro_x := cx_lo
		var boutique_x := cx_lo + catalog.get_def("bistro").width + 2  # skip the starter utility shaft (x_lo+20..21)
		print("[evidence] close bistro ", TowerModel.result_text(model.place("bistro", Vector2i(bistro_x, 1))))
		print("[evidence] close boutique ", TowerModel.result_text(model.place("boutique", Vector2i(boutique_x, 1))))
		var snack_x := boutique_x + catalog.get_def("boutique").width
		print("[evidence] close snack ", TowerModel.result_text(model.place("snack_bar", Vector2i(snack_x, 1))))
		for cf in range(1, 3):  # offices elsewhere so the census (visit demand) is not zero
			var cox := cx_lo
			while cox <= cx_hi - 8:
				if model.placement_at(Vector2i(cox, cf)) != null:
					var cex := model.placement_at(Vector2i(cox, cf))
					cox = cex.cell.x + cex.width
				elif model.place("office", Vector2i(cox, cf)) == TowerModel.Result.OK:
					cox += catalog.get_def("office").width
				else:
					cox += 1
		sim.sync_with_model()
		var cguard := sim.config.minutes_per_day * 6
		var bw := catalog.get_def("bistro").width
		var tw := catalog.get_def("boutique").width
		while cguard > 0:
			sim.step_minute()
			cguard -= 1
			if sim.clock.minute_of_day() < 11 * 60 or sim.clock.minute_of_day() > 18 * 60:
				continue
			var in_bistro := 0
			var in_boutique := 0
			var cclerks := 0
			for cpv in sim.people_views():
				if cpv.role == "clerk":
					cclerks += 1
				elif cpv.role == "visitor" and cpv.state == Person.State.USING:
					if cpv.x >= bistro_x and cpv.x < bistro_x + bw:
						in_bistro += 1
					elif cpv.x >= boutique_x and cpv.x < boutique_x + tw:
						in_boutique += 1
			if cclerks >= 3 and in_bistro >= 1 and in_boutique >= 1:
				break
		sim.set_speed(0)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float((bistro_x + (boutique_x + tw - bistro_x) / 2.0) * TowerGrid.CELL_W), -1.0 * TowerGrid.FLOOR_H))
		for carg in args:  # --evidence-clerk-focus=snack|bistro|boutique, --evidence-clerk-cell=N (forced clerk cell, e.g. 17)
			if carg.begins_with("--evidence-clerk-focus="):
				var fx := {"bistro": float(bistro_x + 10), "boutique": float(boutique_x + 6), "snack": float(snack_x + 6)}  # clerk x of this scenario (shops sit either side of the utility shaft)
				var fk := carg.substr("--evidence-clerk-focus=".length())
				if fx.has(fk):
					_camera.set_zoom_index(2)
					_camera.center_on(Vector2(float(fx[fk]) * TowerGrid.CELL_W, -1.5 * TowerGrid.FLOOR_H))
			elif carg.begins_with("--evidence-clerk-cell="):
				_people_view.debug_clerk_cell = int(carg.substr("--evidence-clerk-cell=".length()))
		for cqv in sim.people_views():
			if cqv.role == "clerk" or cqv.role == "visitor":
				print("[evidence] %s state=%d x=%.1f floor=%.1f" % [cqv.role, cqv.state, cqv.x, cqv.floor_pos])
		for cpl in model.placements():
			if cpl.def_id == "bistro" or cpl.def_id == "boutique":
				print("[evidence] %s variant %d anchors %s browse %s" % [cpl.def_id, cpl.variant, model.variants.staff_anchors(cpl.def_id, cpl.variant), model.variants.browse_spots(cpl.def_id, cpl.variant)])
		print("[evidence] shop staff close, %s (bistro x %d..%d, boutique x %d..%d)" % [sim.clock.time_text(), bistro_x, bistro_x + bw, boutique_x, boutique_x + tw])
	elif args.has("--evidence-guards"):
		# Guards (utilities 07 s6): a Security Post on floor 1 with its day guard on shift at about 12:00. Sim is paused.
		_camera.edge_scroll_enabled = false
		sim.tier_state.current = 3
		model.tier = 3
		model.funds = model.funds * 10
		var gx_lo := catalog.start_lobby_x
		var gcells: Array[Vector2i] = []
		for gx in range(gx_lo, gx_lo + catalog.start_lobby_width):
			gcells.append(Vector2i(gx, 1))
		model.place_many("floor", gcells)
		model.place("stairs", Vector2i(gx_lo + 46, 0))
		var post_x := gx_lo + 20
		model.place("security_post", Vector2i(post_x, 1))
		sim.sync_with_model()
		var gleft := sim.config.minutes_per_day * 3
		while gleft > 0 and not (sim.clock.minute_of_day() >= 12 * 60 and sim.clock.minute_of_day() < 13 * 60):
			sim.step_minute()
			gleft -= 1
		for _i in range(5):
			sim.step_minute()
		sim.set_speed(0)
		_camera.set_zoom_index(2)
		_camera.center_on(Vector2(float((post_x + 6) * TowerGrid.CELL_W), -1.0 * TowerGrid.FLOOR_H))
		var guards := 0
		for guid in sim.person_ids():
			if sim.person(guid).role == "guard":
				guards += 1
				print("[evidence] guard x=%.1f loc=%d" % [sim.person(guid).home_x, sim.person(guid).loc])
		print("[evidence] guards, %s, guards %d, population %d (post at x %d)" % [sim.clock.time_text(), guards, sim.population(), post_x])
	elif args.has("--evidence-m4-rooms") or args.has("--evidence-m4-rooms-wide"):
		_camera.edge_scroll_enabled = false
		_build_evidence_m4_rooms_tower()
		sim.set_speed(0)
		var rx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
		if args.has("--evidence-m4-rooms-wide"):  # 0.25x: whole tower
			_camera.set_zoom_index(0)
			_camera.center_on(Vector2(rx, -2.0 * TowerGrid.FLOOR_H))
		else:  # 0.5x: left half, floors 2-4 (penthouses, security post)
			_camera.set_zoom_index(1)
			_camera.center_on(Vector2(rx - 10.0 * TowerGrid.CELL_W, -3.0 * TowerGrid.FLOOR_H))
		var ids := {}
		for pl in model.placements():
			ids[pl.def_id] = int(ids.get(pl.def_id, 0)) + 1
		print("[evidence] m4 rooms, placements %s" % ids)
	elif args.has("--evidence-m5-rooms") or args.has("--evidence-m5-rooms-wide"):
		_camera.edge_scroll_enabled = false
		_build_evidence_m5_rooms_tower()
		sim.set_speed(0)
		if _evidence_daynight_minute(args) >= 0:  # night view: fast-forward the clock, then hold paused
			_fast_forward_to_rush(_evidence_daynight_minute(args))
		if args.has("--evidence-m5-rooms-wide"):  # 0.25x: whole tower
			_camera.set_zoom_index(0)
			_camera.center_on(Vector2(float(60 * TowerGrid.CELL_W), -3.0 * TowerGrid.FLOOR_H))
		else:  # 0.5x: left half, floors 1-4 (bistro, boutique, cinema, recycling plant)
			_camera.set_zoom_index(1)
			_camera.center_on(Vector2(float(50 * TowerGrid.CELL_W), -3.0 * TowerGrid.FLOOR_H))
		var m5ids := {}
		for pl in model.placements():
			m5ids[pl.def_id] = int(m5ids.get(pl.def_id, 0)) + 1
		print("[evidence] m5 rooms, placements %s, sky lobby cells %d" % [m5ids, _count_structure("sky_lobby")])
	elif args.has("--evidence-offices"):
		# Corporate offices: 4 floors of offices side by side, all variants.
		_camera.edge_scroll_enabled = false
		_build_evidence_offices_tower()
		sim.set_speed(0)
		if _evidence_daynight_minute(args) >= 0:
			_fast_forward_to_rush(_evidence_daynight_minute(args))
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 14) * TowerGrid.CELL_W), -2.5 * TowerGrid.FLOOR_H))
	elif args.has("--evidence-shops"):
		# Wave 3 shops: floors 1-2 boutiques 3-6, 3-4 snack bars 4-7, 5-6 bistros 3-6 (two per floor); time from --evidence-daynight.
		_camera.edge_scroll_enabled = false
		_build_evidence_shops_tower()
		sim.set_speed(0)
		if _evidence_daynight_minute(args) >= 0:
			_fast_forward_to_rush(_evidence_daynight_minute(args))
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 28) * TowerGrid.CELL_W), -3.5 * TowerGrid.FLOOR_H))
		print("[evidence] shops, %s" % sim.clock.time_text())
	elif args.has("--evidence-wave3"):
		# Wave 3 art: the six new offices on floors 1-2, stairs and escalator variants (0-2) on floors 3-5.
		_camera.edge_scroll_enabled = false
		_build_evidence_wave3_tower()
		sim.set_speed(0)
		if _evidence_daynight_minute(args) >= 0:
			_fast_forward_to_rush(_evidence_daynight_minute(args))
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + (14 if not args.has("--evidence-wave3-transit") else 9)) * TowerGrid.CELL_W), (-2.5 if not args.has("--evidence-wave3-transit") else -4.0) * TowerGrid.FLOOR_H))
	elif args.has("--evidence-details"):
		# Room details (clocks, monitors) on one office floor at 1.0x; time from --evidence-daynight=HH:MM (default 10:10).
		_camera.edge_scroll_enabled = false
		_build_evidence_offices_tower()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 610)
		_detail_layer.debug_boxes = args.has("--evidence-details-debug")
		_camera.set_zoom_index(2)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 9) * TowerGrid.CELL_W), -2.5 * TowerGrid.FLOOR_H))
		print("[evidence] details, %s, population %d" % [sim.clock.time_text(), sim.population()])
	elif args.has("--evidence-details-food"):
		# Wave 2 details (steam, LEDs, neon, clocks) on the food tower; `--evidence-food-right` frames the bistros;
		# time from --evidence-daynight=HH:MM (default 12:30); zoom 2 (1.0x).
		_camera.edge_scroll_enabled = false
		if args.has("--evidence-rooms"):
			_build_evidence_rooms_tower()
		else:
			_build_evidence_food_tower()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 750)
		_detail_layer.debug_boxes = args.has("--evidence-details-debug")
		_camera.set_zoom_index(2)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + _evidence_arg_int(args, "--evidence-cx=", 30)) * TowerGrid.CELL_W), -(float(_evidence_arg_int(args, "--evidence-fl=", 3)) + 0.5) * TowerGrid.FLOOR_H))
		print("[evidence] details-food, %s" % sim.clock.time_text())
	elif args.has("--evidence-tv"):
		# Wave 4 living-room TVs: apartments with TV variants 2 and 3 on floors 1-3 at 1.0x; time from --evidence-daynight=HH:MM
		# (default 21:00); `--evidence-cx=N` is the camera x in cells from the lobby start (default 33, between the two TV rooms).
		_camera.edge_scroll_enabled = false
		_build_evidence_home_tower(["apartment", "apartment"])
		var tv_variant := 2
		for pl: TowerModel.Placement in model.placements():
			if pl.def_id == "apartment":
				pl.variant = tv_variant
				tv_variant = 5 - tv_variant
		model.changed.emit()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 1260)
		_detail_layer.debug_boxes = args.has("--evidence-details-debug")
		_camera.set_zoom_index(_evidence_arg_int(args, "--evidence-zoom=", 2))
		_camera.center_on(Vector2(float((catalog.start_lobby_x + _evidence_arg_int(args, "--evidence-cx=", 33)) * TowerGrid.CELL_W), -(float(_evidence_arg_int(args, "--evidence-fl=", 2)) + 0.5) * TowerGrid.FLOOR_H))
		print("[evidence] tv, %s" % sim.clock.time_text())
	elif args.has("--evidence-food"):
		# Food rooms: 4 floors of 3 snack bars + 2 bistros + offices, stairs at the left end, run at lunch (`--evidence-food-right` frames the bistros).
		_camera.edge_scroll_enabled = false
		_build_evidence_food_tower()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 750)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + (78 if args.has("--evidence-food-right") else 36)) * TowerGrid.CELL_W), -2.5 * TowerGrid.FLOOR_H))
		print("[evidence] food, %s, population %d" % [sim.clock.time_text(), sim.population()])
	elif args.has("--evidence-home"):
		# Home life (AR-021): floors 1-4 of apartments and condos, run in the evening so residents are home.
		_camera.edge_scroll_enabled = false
		_build_evidence_home_tower()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 1200)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 20) * TowerGrid.CELL_W), -2.5 * TowerGrid.FLOOR_H))
		print("[evidence] home, %s, population %d" % [sim.clock.time_text(), sim.population()])
	elif args.has("--evidence-homes"):
		# AR-026 homes: floors 1-6 each one new apartment (variants 6-11) with new condos (variants 4-7) beside them on floors 1-4;
		# default 20:00 (residents home, on couches); `--evidence-daynight=02:00` shows sleepers in the new beds.
		_camera.edge_scroll_enabled = false
		_build_evidence_homes_tower()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 1200)
		_camera.set_zoom_index(_evidence_arg_int(args, "--evidence-zoom=", 0))  # --evidence-zoom=N, --evidence-cx=N, --evidence-fl=N frame a close look
		_camera.center_on(Vector2(float((catalog.start_lobby_x + _evidence_arg_int(args, "--evidence-cx=", 24)) * TowerGrid.CELL_W), -(float(_evidence_arg_int(args, "--evidence-fl=", 3)) + 0.5) * TowerGrid.FLOOR_H))
		print("[evidence] homes, %s, population %d" % [sim.clock.time_text(), sim.population()])
	elif args.has("--evidence-homedetails"):
		# Wave 6 home details (wall clocks, TVs): floors 1-4, each one apartment plus one condo. `--evidence-page=N` (0-3) picks apartment
		# variants 4N..4N+3 (13 total) and condo variants (4N+f-1) mod 8; time from --evidence-daynight=HH:MM (default 21:00);
		# `--evidence-details-debug` draws anchor boxes; `--evidence-zoom=N`, `--evidence-cx=N`, `--evidence-fl=N` frame the shot.
		_camera.edge_scroll_enabled = false
		_build_evidence_homedetails_tower(_evidence_arg_int(args, "--evidence-page=", 0))
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 1260)
		_detail_layer.debug_boxes = args.has("--evidence-details-debug")
		_camera.set_zoom_index(_evidence_arg_int(args, "--evidence-zoom=", 1))
		_camera.center_on(Vector2(float((catalog.start_lobby_x + _evidence_arg_int(args, "--evidence-cx=", 26)) * TowerGrid.CELL_W), -(float(_evidence_arg_int(args, "--evidence-fl=", 2)) + 0.5) * TowerGrid.FLOOR_H))
		print("[evidence] homedetails, %s" % sim.clock.time_text())
	elif args.has("--evidence-shopdetails"):
		# Wave 6B shop/hotel details: `--evidence-type=<facility id>` (default snack_bar) with `--evidence-page=N` (0-based) showing variants 4N..4N+3
		# one per floor 1-4, starting at cell 12; time from --evidence-daynight=HH:MM (default 21:00); `--evidence-details-debug` draws anchor boxes;
		# `--evidence-variant=N` instead places only variant N on floor 1 (for tall rooms: cinema, sky garden, transit hub);
		# `--evidence-zoom=N`, `--evidence-cx=N`, `--evidence-fl=N` frame the shot.
		_camera.edge_scroll_enabled = false
		_build_evidence_shopdetails_tower(_evidence_arg_str(args, "--evidence-type=", "snack_bar"), _evidence_arg_int(args, "--evidence-page=", 0))
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 1260)
		_detail_layer.debug_boxes = args.has("--evidence-details-debug")
		_camera.set_zoom_index(_evidence_arg_int(args, "--evidence-zoom=", 1))
		# Default framing follows the builder: rooms sit right of the utility shaft (cell 34, or 26 when wider than 24), so centre on
		# the room's own width; a single tall variant is centred on its floors, a page of four on floors 1-4.
		var sd_def := catalog.get_def(_evidence_arg_str(args, "--evidence-type=", "snack_bar"))
		var sd_single := _evidence_arg_int(args, "--evidence-variant=", -1) >= 0
		var sd_tall := sd_def != null and (sd_def.id == "transit_hub" or sd_def.id == "sky_garden")
		var sd_cx := float(_evidence_shopdetails_x(_evidence_arg_str(args, "--evidence-type=", "snack_bar"))) + (float(sd_def.width) / 2.0 if sd_def != null else 6.0)
		var sd_fl := float(sd_def.floors_tall) / 2.0 if sd_single and sd_def != null else 2.0
		if _evidence_arg_int(args, "--evidence-fl=", -999) != -999:
			sd_fl = float(_evidence_arg_int(args, "--evidence-fl=", 2))
		if _evidence_arg_int(args, "--evidence-cx=", -999) != -999:
			sd_cx = float(_evidence_arg_int(args, "--evidence-cx=", 24))
		if sd_tall and _evidence_arg_int(args, "--evidence-fl=", -999) == -999:  # hub: floors -3..-1 at x_lo+22; garden: floors 50-53 at x_lo
			sd_fl = -2.0 if sd_def.id == "transit_hub" else 52.0
			sd_cx = (22.0 if sd_def.id == "transit_hub" else 0.0) + float(sd_def.width) / 2.0
		_camera.center_on(Vector2((float(catalog.start_lobby_x) + sd_cx) * TowerGrid.CELL_W, -(sd_fl + 0.5) * TowerGrid.FLOOR_H))
		print("[evidence] shopdetails, %s" % sim.clock.time_text())
		for sdp in model.placements():  # why is the room empty? visit counters of the public rooms
			if sdp.def_id == "transit_hub" or sdp.def_id == "sky_garden":
				var sdfs := sim.facility_state(sdp.uid)
				print("[evidence] shopdetails %s uid %d visit demand: wanted %d served %d lost %d reachable %s population %d" % [sdp.def_id, sdp.uid, sdfs.wanted if sdfs != null else -1, sdfs.visits_served if sdfs != null else -1, sdfs.visits_lost if sdfs != null else -1, sim.planner.is_reachable_from_street(sdp), sim.population()])
	elif args.has("--evidence-standrooms"):
		# People audit fix 4: chairless rooms (clinic, security post, plant room, recycling plant, cinema) at midday.
		_camera.edge_scroll_enabled = false
		_build_evidence_standrooms_tower()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 780)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 20) * TowerGrid.CELL_W), -3.5 * TowerGrid.FLOOR_H))
		print("[evidence] standrooms, %s, population %d" % [sim.clock.time_text(), sim.population()])
	elif args.has("--evidence-tanks") or args.has("--evidence-tank"):
		# AR-027 tank and neon rooms: floor 1 aquarium office, 2 neon bistro, 3 neon snack bar, 4 tank apartment; `--evidence-daynight=HH:MM` sets the time (default 20:00).
		# `--evidence-tank` (wave 5 detail check) also takes --evidence-zoom=N, --evidence-cx=N (cells from lobby start), --evidence-fl=N and --evidence-details-debug (anchor boxes).
		_camera.edge_scroll_enabled = false
		_build_evidence_tanks_tower()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 1200)
		_detail_layer.debug_boxes = args.has("--evidence-details-debug")
		_camera.set_zoom_index(_evidence_arg_int(args, "--evidence-zoom=", 1))
		_camera.center_on(Vector2(float((catalog.start_lobby_x + _evidence_arg_int(args, "--evidence-cx=", 22)) * TowerGrid.CELL_W), -(float(_evidence_arg_int(args, "--evidence-fl=", 2)) + 0.5) * TowerGrid.FLOOR_H))
		print("[evidence] tanks, %s" % sim.clock.time_text())
	elif args.has("--evidence-sleep"):
		# Night sleep (AR-023): apartments and hotel rooms at 02:00 (or the daynight minute), residents in bed with Zzz bubbles.
		_camera.edge_scroll_enabled = false
		_build_evidence_home_tower(["apartment", "hotel_single", "hotel_double", "hotel_single", "hotel_double"])
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 120)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 20) * TowerGrid.CELL_W), -2.5 * TowerGrid.FLOOR_H))
		print("[evidence] sleep, %s, population %d" % [sim.clock.time_text(), sim.population()])
	elif args.has("--evidence-zones"):
		# Home zones (AR-024): residents at 07:00 run the wake chain at the kitchen, shower, sink and couch spots.
		_camera.edge_scroll_enabled = false
		_build_evidence_home_tower()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 420)
		_camera.set_zoom_index(1)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 20) * TowerGrid.CELL_W), -2.5 * TowerGrid.FLOOR_H))
		print("[evidence] zones, %s, population %d" % [sim.clock.time_text(), sim.population()])
	elif args.has("--evidence-skygarden"):
		# Two Sky Gardens (landmark, floor 50+) on a bare floor-50 slab.
		_camera.edge_scroll_enabled = false
		_build_evidence_skygarden_tower(2, _evidence_arg_int(args, "--evidence-variant=", -1))  # --evidence-variant=2 gives both gardens the seated variant
		sim.set_speed(0)
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 600)  # visitors arrive
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 14) * TowerGrid.CELL_W), -54.5 * TowerGrid.FLOOR_H))  # both gardens (x_lo..+27, floors 50-57)
	elif args.has("--evidence-critic-transit"):
		# Critic Suites (clean + one dirty) and a Transit Hub, from the glossy art.
		_camera.edge_scroll_enabled = false
		_build_evidence_critic_transit_tower()
		sim.set_speed(0)
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 600)  # daytime default (10:00), like --evidence-skygarden
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 26) * TowerGrid.CELL_W), -1.6 * TowerGrid.FLOOR_H))  # hub floors -3..-1 up to the critic suites on floor 5
	elif args.has("--evidence-m7-basement"):
		# Transit Hub built at floor -1 (3 floors tall, floors -3..-1) under a small tower; camera on the basement.
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		_build_evidence_m7_hub()
		_fast_forward_to_rush(_evidence_daynight_minute(args) if _evidence_daynight_minute(args) >= 0 else 600)  # people use the hub
		sim.set_speed(0)
		if _evidence_tab(args) != "":
			_hud.show_tab(_evidence_tab(args))  # e.g. --evidence-tab=visitors for the Transit Hub card
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 32) * TowerGrid.CELL_W), 1.5 * TowerGrid.FLOOR_H))  # hub at x_lo+22..51, floors -3..-1
	elif args.has("--evidence-m7-garden-ok") or args.has("--evidence-m7-garden-bad"):
		# Sky Garden ghost on floor 50 (valid) or floor 49 (invalid), slab floors 1-55, tier V.
		_camera.edge_scroll_enabled = false
		_build_evidence_m7_slab(55)
		sim.set_speed(0)
		var gfloor := 50 if args.has("--evidence-m7-garden-ok") else 49
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(float((catalog.start_lobby_x + 30) * TowerGrid.CELL_W), -(float(gfloor) + 1.5) * TowerGrid.FLOOR_H))
		_controller.select_tool(BuildController.Tool.PLACE, "sky_garden")
		_controller.set_hover_cell(Vector2i(catalog.start_lobby_x + 30, gfloor))
		print("[evidence] m7 garden ghost floor %d" % gfloor)
	elif args.has("--evidence-m7-report"):
		# Tower report at tier V with the Landmark checklist partly met (streak 2 of the needed quarters).
		_camera.edge_scroll_enabled = false
		_evidence_m4_tower(1)
		sim.tier_state.current = 5
		model.tier = 5
		sim.tier_state.landmark_count = 2
		_hud.set_tower_report(true)
		print("[evidence] m7 report, rows %s" % [LandmarkUi.rows_for(sim)])
	elif args.has("--evidence-m7-ceremony"):
		# Landmark ceremony card after one settled quarter (fires the sim signal once).
		_camera.edge_scroll_enabled = false
		_evidence_m4_tower(1)
		sim.tier_state.current = 5
		model.tier = 5
		sim.landmark_ceremony.emit(1)
		print("[evidence] m7 ceremony, open %s" % (get_node("LandmarkCeremony") as LandmarkCeremony).is_open())
	elif args.has("--evidence-m7-100floors"):
		# 100-floor scale fixture (slab, condos, lifts, sky lobbies) at far zoom with the minimap expanded.
		_camera.edge_scroll_enabled = false
		# Dev-only: the fixture lives under tests/, which the export excludes, so load it dynamically
		# (a compile-time reference would break parsing of this whole script in exported builds).
		var fixture_path := "res://tests/unit/sim/scale_fixture.gd"
		var bad: int = -1
		if ResourceLoader.exists(fixture_path):
			var fixture = load(fixture_path)
			bad = fixture.build(model, sim)
		else:
			push_error("--evidence-m7-100floors needs %s, which is not in this build" % fixture_path)
		sim.sync_with_model()
		for i in range(_evidence_arg_int(args, "--evidence-minutes=", 0)):
			sim.step_minute()
		sim.set_speed(0)
		_camera.set_zoom_index(0)
		_camera.center_on(Vector2(float(60 * TowerGrid.CELL_W), -50.0 * TowerGrid.FLOOR_H))
		_hud._minimap.set_collapsed(false)
		print("[evidence] m7 100 floors, fixture errors %d, top floor %d, population %d" % [bad, model.top_floor(), sim.population()])
	elif args.has("--evidence-express"):
		# Tier III sky tower: express shaft (lobby + sky lobby stops) with cars and riders.
		_camera.edge_scroll_enabled = false
		_build_evidence_sky_tower(true)
		var xuid := model.placement_at(Vector2i(LIFT_EVIDENCE_X - 8, 0)).uid
		var xrider := _fast_forward_until(_evidence_arg_int(args, "--evidence-minute=", 480), func(v: PersonView) -> bool:
				return v.state == Person.State.LIFT_RIDE and v.shaft_uid == xuid, 3)
		var ex := float((LIFT_EVIDENCE_X - 8) * TowerGrid.CELL_W + 3 * TowerGrid.CELL_W)
		_camera.set_zoom_index(_evidence_arg_int(args, "--evidence-zoom=", 1))
		var efloor := float(_evidence_arg_int(args, "--evidence-floor=", -1))
		if efloor < 0.0:
			efloor = 2.0
			var xsh: LiftShaft = sim.lifts.shaft(xuid)
			if xsh != null:
				for car: LiftCar in xsh.cars:  # frame the fullest car
					if car.riders.size() > 0:
						efloor = sim.lifts.car_floor_pos(car)
						break
		_camera.center_on(Vector2(ex, -(efloor + 0.5) * float(TowerGrid.FLOOR_H)))
		print("[evidence] express, %s, rider %s, floor %.1f, population %d" % [sim.clock.time_text(), xrider != null, efloor, sim.population()])
	elif args.has("--evidence-visitors"):
		# Sky tower at lunch/afternoon: visitor persons walking and seated, camera at 1.0x on one of them.
		_camera.edge_scroll_enabled = false
		_build_evidence_sky_tower()
		var vfound := _fast_forward_until(_evidence_arg_int(args, "--evidence-minute=", 690), func(v: PersonView) -> bool:
				return v.role == "visitor" and v.state != Person.State.LIFT_RIDE and v.state != Person.State.LIFT_WAIT, 3)
		_camera.set_zoom_index(_evidence_arg_int(args, "--evidence-zoom=", 2))
		if vfound != null:
			_camera.center_on(Vector2(vfound.x * TowerGrid.CELL_W, -(float(vfound.floor_index) + 0.5) * float(TowerGrid.FLOOR_H)))
		var vc := 0
		var vstates := {}
		for v in sim.people_views():
			if v.role == "visitor":
				vc += 1
				vstates[v.state] = int(vstates.get(v.state, 0)) + 1
		print("[evidence] visitors, %s, visitor figures %d, states %s, focus %s" % [sim.clock.time_text(), vc, vstates, vfound != null])
	elif args.has("--evidence-escalator"):
		# Escalator at 1.0x; tread clock follows the movie frame counter (run with --fixed-fps 6) so frames N and N+2 differ.
		_camera.edge_scroll_enabled = false
		_build_evidence_m5_rooms_tower()
		sim.set_speed(0)
		_view._anim_clock = func() -> float: return float(Engine.get_frames_drawn()) / 6.0
		var esx := float((catalog.start_lobby_x + catalog.start_lobby_width - 1 - 5 + 3) * TowerGrid.CELL_W)
		_camera.set_zoom_index(2)
		_camera.center_on(Vector2(esx, -1.0 * TowerGrid.FLOOR_H))
		print("[evidence] escalator")
	elif args.has("--evidence-tier-banner"):
		_evidence_m4_tower(1)
		# Force the award the quarter check would make once the tower qualifies.
		sim.tier_state.current = 2
		model.tier = 2
		sim.tier_changed.emit(2, 150000)
		print("[evidence] tier banner, tier %d" % sim.tier())
	elif args.has("--evidence-pause"):
		_build_evidence_tower()
		_pause.open_menu()
		print("[evidence] pause menu, speed %d, prior %d" % [sim.speed(), _prior_speed])
	elif args.has("--evidence-title"):
		print("[evidence] title screen")
	if args.has("--evidence-tutorial"):
		_tutorial.on_help_requested()
		print("[evidence] tutorial open, step %s" % _tutorial.controller.current_step())


func _notification(what: int) -> void:
	if settings == null:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		settings.handle_focus(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		settings.handle_focus(true)


## F5 quick save, F9 quick load, Esc opens the pause menu.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or save_session == null:
		return
	# Esc first cancels the build tool / selection (BuildController.handle_escape, which marks the
	# event handled); only with nothing left to clear does it open the pause menu. While the menu is open it closes itself.
	if key.keycode == KEY_ESCAPE and _pause != null and not _pause.is_open() \
			and not _controller.esc_would_consume():
		_pause.open_menu()
		get_viewport().set_input_as_handled()
		return
	if InputActions.pressed(event, &"quick_save"):
		save_session.quick_save()
		get_viewport().set_input_as_handled()
	elif InputActions.pressed(event, &"quick_load"):
		save_session.quick_load()
		get_viewport().set_input_as_handled()


## Builds the pause menu on its own layer above the HUD. The menu owns no game state: it emits
## choices and this node pauses the simulation, opens Save/Load/Options and quits to the title.
func _setup_pause_menu() -> void:
	_menu_layer = CanvasLayer.new()
	_menu_layer.name = "MenuLayer"
	_menu_layer.layer = 50
	add_child(_menu_layer)
	_pause = PauseMenu.new()
	_pause.name = "PauseMenu"
	_pause.listen_for_escape = false  # opened by _unhandled_key_input; closes on Esc below
	_menu_layer.add_child(_pause)
	_pause.visibility_toggled.connect(_on_pause_toggled)
	_pause.save_requested.connect(_open_save_load.bind(SaveLoadMenu.Mode.SAVE))
	_pause.load_requested.connect(_open_save_load.bind(SaveLoadMenu.Mode.LOAD))
	_pause.options_requested.connect(_open_options)
	_pause.quit_to_menu_requested.connect(_quit_to_menu)


func _on_pause_toggled(open: bool) -> void:
	if open:
		_hud.close_tray()  # no tray under a modal (build bar spec 3.6)
		_prior_speed = sim.speed()
		sim.set_speed(0)
	elif _prior_speed >= 0:
		sim.set_speed(_prior_speed)
		_prior_speed = -1
	_pause.listen_for_escape = open and _sub_menu == null


func _open_save_load(mode: SaveLoadMenu.Mode) -> void:
	if _sub_menu != null:
		return
	var m := SaveLoadMenu.new()
	m.setup(save_session.system, mode)
	m.save_requested.connect(func(slot_id: String, slot_name: String) -> void:
		# Record the speed the player was running at, not the menu's forced pause.
		if _prior_speed >= 0:
			sim.set_speed(_prior_speed)
		save_session.save_slot(slot_id, slot_name)
		sim.set_speed(0)
		m.refresh())
	m.load_requested.connect(func(slot_id: String) -> void:
		var r: int = save_session.load_slot(slot_id)
		if r == SaveSystem.Result.OK:
			_prior_speed = -1  # keep the loaded tower's own speed
			m.close()
			_pause.close_menu())
	_show_sub_menu(m, m.closed)


func _open_options() -> void:
	if _sub_menu != null:
		return
	var m := OptionsMenu.new()
	m.setup(settings)
	_show_sub_menu(m, m.closed)


func _show_sub_menu(m: Control, closed_signal: Signal) -> void:
	_sub_menu = m
	_pause.listen_for_escape = false
	closed_signal.connect(func() -> void:
		_sub_menu = null
		if _pause.is_open():
			_pause.listen_for_escape = true
			(_pause.buttons[&"resume"] as Button).grab_focus())
	_menu_layer.add_child(m)


func _quit_to_menu() -> void:
	save_session.flush()
	_prior_speed = -1
	get_tree().change_scene_to_file("res://src/ui/menu/main_menu.tscn")


func _exit_tree() -> void:
	if save_session != null:
		save_session.flush()


func _on_save_finished(kind: String, result: int) -> void:
	var text: String
	if result == SaveSystem.Result.OK:
		text = {"save": "Game saved.", "autosave": "Autosaved.", "load": "Game loaded."}.get(kind, "")
	else:
		text = SaveSystem.result_text(result as SaveSystem.Result)
	if text != "" and result != SaveSystem.Result.SKIPPED:
		_hud.set_status(text)


## Integer value of a `--evidence-key=N` arg, or `fallback`.
func _evidence_arg_str(args: PackedStringArray, prefix: String, fallback: String) -> String:
	for a in args:
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback


func _evidence_arg_int(args: PackedStringArray, prefix: String, fallback: int) -> int:
	for a in args:
		if a.begins_with(prefix):
			return int(a.substr(prefix.length()))
	return fallback


## Returns the user args that start with `--evidence-`, for captures and tests.
## Query string of the page URL in web builds ("?perf=bigtower&speed=20"); empty elsewhere.
static func _web_query() -> String:
	if not OS.has_feature("web"):
		return ""
	return str(JavaScriptBridge.eval("window.location.search", true))


static func evidence_args(args: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for a in args:
		if a.begins_with("--evidence-"):
			out.append(a)
	return out


func _process(delta: float) -> void:
	if sim == null:
		return
	_camera.set_view_insets(_hud.camera_insets())
	sim.sync_with_model()
	save_session.pump()
	sim.advance(delta)
	# Between minute ticks the clock's fractional time keeps the ambient tint drifting smoothly;
	# while paused the time is constant, so the tint is frozen.
	if _day_night != null and sim.clock.time_minutes() != _ambient_minute:
		_apply_ambient()
		_update_sky(_ambient_minute)  # per frame, not per minute tick: the sky never trails the clock


## Loads the day/night curve and builds the sky backdrop. A bad data file leaves the flat SKY colour.
func _setup_day_night() -> void:
	_day_night = DayNight.load_from_file(DAY_NIGHT_PATH)
	if not _day_night.is_valid():
		_day_night = null
		return
	_sky = SkyBackdrop.new()
	_sky.name = "SkyBackdrop"
	add_child(_sky)
	_sky.setup(_day_night, _camera)
	_glow = GlowLayer.new()
	_glow.name = "GlowLayer"
	_view.get_parent().add_child(_glow)  # sibling after TowerView: not tinted by the structure modulate
	_glow.setup(model, _day_night, _camera, func() -> float: return sim.clock.time_minutes(), _glow_occupied, func(p: TowerModel.Placement) -> PackedInt32Array: return sim.guests_of(p.uid) if p.def_id.begins_with("hotel_") else sim.residents_of(p.uid))
	sim.minute_ticked.connect(_on_minute_ticked)
	_on_minute_ticked(sim.clock.minute)


## Room details (wall clocks, monitors): DetailLayer sibling after TowerView, before GlowLayer so glow still lights it.
func _setup_details() -> void:
	_detail_layer = DetailLayer.new()
	_detail_layer.name = "DetailLayer"
	var parent := _view.get_parent()
	parent.add_child(_detail_layer)
	parent.move_child(_detail_layer, (_glow.get_index() if _glow != null else _view.get_index() + 1))
	_detail_layer.setup(model, RoomDetails.load_file(), _camera, func() -> float: return sim.clock.time_minutes(),
			func(p: TowerModel.Placement) -> int:
				# Evidence only: --evidence-details fills every seat (population is 0 in the capture tower).
				return 99 if OS.get_cmdline_user_args().has("--evidence-details") or OS.get_cmdline_user_args().has("--evidence-details-food") or OS.get_cmdline_user_args().has("--evidence-tv") or OS.get_cmdline_user_args().has("--evidence-homedetails") or OS.get_cmdline_user_args().has("--evidence-shopdetails") else sim.present_count(p.uid),
			# Evidence only: screen content follows game minutes so a 10:10 and a 14:40 capture differ.
			(func() -> float: return sim.clock.time_minutes() * 1.7) if OS.get_cmdline_user_args().has("--evidence-details") or OS.get_cmdline_user_args().has("--evidence-details-food") else Callable(),
			(func() -> float: return _day_night.sample(sim.clock.time_minutes()).darkness) if _day_night != null else Callable(),
			func(p: TowerModel.Placement) -> PackedInt32Array: return sim.guests_of(p.uid) if p.def_id.begins_with("hotel_") else sim.residents_of(p.uid))
	_detail_layer.set_details_enabled(bool(settings.get_value("room_details")))
	settings.changed.connect(func(key: String, _v: Variant) -> void:
		if key == "room_details":
			_detail_layer.set_details_enabled(bool(settings.get_value("room_details"))))


## Live occupancy for the glow gate: Vector2i(people inside now, 1 if leased). People come from the sim's
## per-minute cached present counts; hotel rooms count the checked-in guest (guests are not drawn in the room).
func _glow_occupied(p: TowerModel.Placement) -> Vector2i:
	if OS.get_cmdline_user_args().has("--evidence-lit"):  # evidence only: every room present and leased
		return Vector2i(1, 1)
	var fs: FacilityState = sim.facility_state(p.uid)
	var leased: int = 1 if (fs != null and fs.occupied) else 0
	match p.def_id:
		"hotel_single", "hotel_double", "hotel_penthouse":
			return Vector2i(1 if (fs != null and fs.room == FacilityState.Room.OCCUPIED) else 0, leased)
	return Vector2i(sim.present_count(p.uid), leased)


## Sky and clear colour update on quantised steps (sky_minute_step game minutes, 1 in the data, or a new
## 1/32 darkness step). Driven from _process with the smooth clock time, so the sky trails the clock by at
## most one step at every speed; minute ticks (and loads/jumps) also call it.
func _on_minute_ticked(_minute: int) -> void:
	_update_sky(sim.clock.time_minutes())
	_apply_ambient()


## Redraws the sky only when the quantised minute or the quantised darkness changed.
func _update_sky(t: float) -> void:
	var q := DayNight.quantize_minute(t, _day_night.sky_minute_step)
	var sample := _day_night.sample(q)
	if q != _sky_step_minute or sample.darkness != _sky_step_dark:
		_sky_step_minute = q
		_sky_step_dark = sample.darkness
		RenderingServer.set_default_clear_color(sample.sky_horizon)
		_sky.apply(sample, q)


## Structure tint from the smooth (unquantised) clock time; skipped jumps snap because it is a pure function.
func _apply_ambient() -> void:
	_ambient_minute = sim.clock.time_minutes()
	var amb: Color = _day_night.sample(_ambient_minute).ambient
	var dim: float = sim.power_dim_factor()  # power cut: reuse the ambient tint and glow, no second layer
	_view.set_ambient(Color(amb.r * dim, amb.g * dim, amb.b * dim, amb.a))
	if _glow != null:
		_glow.modulate = Color(dim, dim, dim, dim)


## Steps the sim (no rendering) to a weekday ~08:30 so the morning rush is on screen.
func _fast_forward_to_rush(target_minute_of_day: int = 510) -> void:
	sim.sync_with_model()
	var guard := sim.config.minutes_per_day * sim.config.days_per_quarter * 2
	while guard > 0 and not (sim.clock.minute_of_day() == target_minute_of_day and not sim.clock.is_weekend() and sim.clock.day() >= 1):
		sim.step_minute()
		guard -= 1
	sim.set_speed(0)  # hold the frame still for the capture


## Steps the sim (no rendering) from a weekday `from_minute` until some person view satisfies `pred`
## (true for several visible people when `min_matches` > 1), or `max_days` pass; then pauses. Returns the match or null.
func _fast_forward_until(from_minute: int, pred: Callable, min_matches: int = 1) -> PersonView:
	sim.sync_with_model()
	var guard := sim.config.minutes_per_day * (2 + sim.config.days_per_quarter)
	var found: PersonView = null
	while guard > 0:
		sim.step_minute()
		guard -= 1
		if sim.clock.is_weekend() or sim.clock.day() < 1 or sim.clock.minute_of_day() < from_minute:
			continue
		var matches: Array[PersonView] = []
		for v in sim.people_views():
			if pred.call(v):
				matches.append(v)
		if matches.size() >= min_matches:
			found = matches[matches.size() / 2]
			break
	sim.set_speed(0)
	return found


## Steps the sim (no rendering) on a weekday morning until at least EVIDENCE_QUEUE_MIN_WAITING
## people are QUEUING at once (or 10:00 passes), then holds it paused.
func _fast_forward_to_queue() -> void:
	sim.sync_with_model()
	var guard := sim.config.minutes_per_day * sim.config.days_per_quarter * 2
	while guard > 0:
		sim.step_minute()
		guard -= 1
		if sim.clock.is_weekend() or sim.clock.day() < 1 or sim.clock.minute_of_day() > 600:
			continue
		var waiting := 0
		for v in sim.people_views():
			if v.state == Person.State.QUEUING:
				waiting += 1
		if waiting >= EVIDENCE_QUEUE_MIN_WAITING:
			break
	sim.set_speed(0)


## Lets tenants move in (day 2, 07:00), then bulldozes the ground-floor stairs so every office becomes
## unreachable: failed trips make those offices red (spec m2 section 7, edge case 2).
func _cut_stairs_after_move_in() -> void:
	sim.sync_with_model()
	var guard := sim.config.minutes_per_day * 2
	while guard > 0 and not (sim.clock.day() >= 1 and sim.clock.minute_of_day() >= 420):
		sim.step_minute()
		guard -= 1
	model.bulldoze(Vector2i(56, 0))
	sim.sync_with_model()


## Steps the sim (no rendering) until `quarters` quarters have settled, then holds it paused.
func _advance_through_quarter(quarters: int = 1) -> void:
	sim.sync_with_model()
	var settled := [0]
	sim.quarter_settled.connect(func(_q: int, _l: Ledger) -> void: settled[0] += 1)
	var guard := sim.config.minutes_per_day * sim.config.days_per_quarter * 2 * quarters
	while guard > 0 and settled[0] < quarters:
		sim.step_minute()
		guard -= 1
	sim.set_speed(0)


const EVIDENCE_HOTEL_MINUTE := 1140  ## 19:00


## Steps (from day 2) to the first minute with a dirty room, so guests and cleaners show; pauses.
func _fast_forward_to_hotel_evening() -> void:
	sim.sync_with_model()
	var guard := sim.config.minutes_per_day * 8
	while guard > 0:
		sim.step_minute()
		guard -= 1
		if sim.clock.day() >= 1 and sim.dirty_count() > 0:
			print("[evidence] dirty at ", sim.clock.time_text())
			break
	sim.set_speed(0)


## Event captures (spec m6 section 10/11): forces events on the hotel tower and frames them. Sim is paused.
func _evidence_events(args: PackedStringArray) -> void:
	var cx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
	_camera.set_zoom_index(0)
	_camera.center_on(Vector2(cx + 4.0 * TowerGrid.CELL_W, -1.2 * TowerGrid.FLOOR_H))
	var office := model.placement_at(Vector2i(catalog.start_lobby_x + 14, 1))
	var room := model.placement_at(Vector2i(catalog.start_lobby_x, 3))
	var now: int = sim.clock.minute
	if args.has("--evidence-fire"):
		var fe: EventRecord = sim.events.force(sim, "fire", office.uid, now)
		for i in 40:
			sim.step_minute()
		print("[evidence] fire, burning %d, closed floors %s" % [(fe as FireEvent).burning.size(), sim.closed_floor_list()])
	elif args.has("--evidence-power-cut"):
		var pc: EventRecord = sim.events.force(sim, "power_cut", -1, now)
		for i in 30:
			sim.step_minute()
		print("[evidence] power cut, out %s, dim %.2f, phase %d" % [sim.power_out(), sim.power_dim_factor(), pc.phase])
	elif args.has("--evidence-pests"):
		sim.events.force(sim, "pests", room.uid, now)
		for i in 5:
			sim.step_minute()
		print("[evidence] pests, infested %d" % sim.infested_rooms.size())
	else:
		var f1: EventRecord = sim.events.force(sim, "fire", office.uid, now)
		sim.events.order(sim, f1.uid, FireEvent.ORDER_BRIGADE, sim.clock.minute)
		for i in 90:
			sim.step_minute()
		var p1: EventRecord = sim.events.force(sim, "pests", room.uid, sim.clock.minute)
		sim.events.order(sim, p1.uid, PestEvent.ORDER_EXTERMINATOR, sim.clock.minute)
		var s1: EventRecord = sim.events.force(sim, "security_scare", office.uid, sim.clock.minute)
		for i in 400:
			sim.step_minute()
		print("[evidence] events log, entries %d" % sim.event_log.size())
		if _events_ui != null:
			_events_ui.set_log_open(true)
	if args.has("--evidence-touch"):
		_hud.set_touch_mode(true)  # touch layout on a desktop capture (48 px targets, floating cluster)
	if args.has("--evidence-attention-open") and _events_ui != null:
		_events_ui.set_user_collapsed(false)  # default is folded; this shows the unfolded dock
	sim.set_speed(0)
	if _day_night != null:
		_on_minute_ticked(sim.clock.minute)
	_events_overlay._refresh()


## Milestone 4 captures: the 10-floor offices/apartments tower stepped through `quarters` quarters.
func _evidence_m4_tower(quarters: int) -> void:
	_camera.edge_scroll_enabled = false
	_build_evidence_tower()
	_advance_through_quarter(quarters)
	var cx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
	_camera.set_zoom_index(1)
	_camera.center_on(Vector2(cx, -3.0 * TowerGrid.FLOOR_H))


## Stages the Shortages tab: office lunch Critical, hotel lift trips Short, hotel cleaning Watch (caused by the lift row),
## apartment-free tower so floors overlap. Direct seeding of stored fill (staging only, no sim rule is bypassed in play).
func _evidence_seed_shortages() -> void:
	for p: TowerModel.Placement in model.placements():
		match p.def_id:
			"office":
				sim.supply.seed_state(p.uid, "office", "meals", 0.22, 5, 24, 4, 6, 0.15)
			"hotel_single", "hotel_double":
				sim.supply.seed_state(p.uid, "hotel", "lift", 0.52, 4, 10, 5, 0, 0.6)
				sim.supply.seed_state(p.uid, "hotel", "clean", 0.8, 1, 6, 5, 0, 0.8)


## Tier II tower: floors 1-6, stairs chain, cleaning crew + offices on floor 1, hotel rooms above,
## one service lift shaft. Forces tier 2 so the hotel facilities are placeable.
func _build_evidence_hotel_tower() -> void:
	sim.tier_state.current = 2
	model.tier = 2
	var saved_funds := model.funds
	model.funds = saved_funds * 10
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	for f in range(1, 7):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 6):
		model.place("stairs", Vector2i(56 if f % 2 == 0 else 62, f))
	model.place_shaft("service_lift", Vector2i(70, 0), 7)
	var sp := model.placement_at(Vector2i(70, 0))
	if sp != null:
		model.set_shaft_cars(sp.uid, 2)
	model.place("cleaning_crew", Vector2i(x_lo, 1))
	model.place("office", Vector2i(x_lo + 14, 1))
	model.place("office", Vector2i(x_lo + 23, 1))
	var mix: Array[String] = ["hotel_single", "hotel_double", "hotel_single", "hotel_penthouse"]
	for f in range(2, 7):
		var i := 0
		var x := x_lo
		while x <= x_hi:
			var existing := model.placement_at(Vector2i(x, f))
			if existing != null:
				x = existing.cell.x + existing.width
				continue
			var id := mix[i % mix.size()]
			if model.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def(id).width
				i += 1
			else:
				x += 1
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Evidence tower for the milestone 4 rooms: floors 1-4 with stairs and a service lift; floor 1
## cleaning crew + security post, floor 2 singles/double, floor 3 penthouse + double + single, floor 4 penthouse + single + security post.
func _build_evidence_m4_rooms_tower() -> void:
	sim.tier_state.current = 2
	model.tier = 2
	var saved_funds := model.funds
	model.funds = saved_funds * 10
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	for f in range(1, 5):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 4):
		model.place("stairs", Vector2i(56 if f % 2 == 0 else 62, f))
	model.place_shaft("service_lift", Vector2i(70, 0), 5)
	model.place("cleaning_crew", Vector2i(x_lo, 1))
	model.place("security_post", Vector2i(x_lo + 14, 4))  # clear of the stairs on floors 2-3
	var row2: Array[String] = ["hotel_single", "hotel_double", "hotel_single", "hotel_double"]
	var row3: Array[String] = ["hotel_penthouse", "hotel_double", "hotel_single"]
	var row4: Array[String] = ["hotel_penthouse", "hotel_single"]
	var rows := {2: row2, 3: row3, 4: row4}
	for f in rows:
		var x := x_lo
		for id in rows[f]:
			if model.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def(id).width
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


func _count_structure(id: String) -> int:
	var n := 0
	var all: Dictionary = model.structure_cells()
	for k: Variant in all:
		if all[k] == id:
			n += 1
	return n


## Evidence tower for the milestone 5 rooms (Tier III): slabs on floors 1-5, sky floor every 5 for the capture,
## floor 1 bistro + boutique + car park, floors 2-3 cinema (2 floors) + event hall + clinic, floor 4 recycling plant,
## escalators at the right edge, a 60-cell sky lobby run on floor 5.
func _build_evidence_m5_rooms_tower() -> void:
	sim.tier_state.current = 3
	model.tier = 3
	model.sky_lobby_every = 5
	var saved_funds := model.funds
	model.funds = saved_funds * 100
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	for f in range(1, 6):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	var sky: Array[Vector2i] = []
	for x in range(x_lo, x_hi + 1):
		sky.append(Vector2i(x, 5))
	var results := {}
	results["sky_lobby"] = TowerModel.result_text(model.place_sky_run("sky_lobby", sky))
	var plan: Array = [
		["bistro", Vector2i(x_lo, 1)], ["boutique", Vector2i(x_lo + 20, 1)], ["car_park", Vector2i(x_lo + 32, 1)],
		["cinema", Vector2i(x_lo, 2)], ["event_hall", Vector2i(x_lo + 30, 2)], ["clinic", Vector2i(x_lo + 30, 3)],
		["recycling_plant", Vector2i(x_lo, 4)], ["escalator", Vector2i(x_hi - 5, 0)], ["escalator", Vector2i(x_hi - 5, 2)],
	]
	for e: Array in plan:
		results[e[0]] = TowerModel.result_text(model.place(e[0] as String, e[1] as Vector2i))
	print("[evidence] m5 place results %s" % results)
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Evidence tower for the corporate offices: floors 1-4, six offices per floor.
func _build_evidence_offices_tower() -> void:
	var saved_funds := model.funds
	model.funds = saved_funds * 100
	var x_lo := catalog.start_lobby_x
	for f in range(1, 5):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 54):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
		for i in range(6):
			model.place("office", Vector2i(x_lo + i * 9, f))
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Evidence tower for wave 3 art: floors 1-2 hold the new office variants 8-13 (second floor reversed),
## floors 3-5 hold the three stairs variants then the three escalator variants, each forced by index.
func _build_evidence_wave3_tower() -> void:
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 6):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 54):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(1, 3):
		for i in range(6):
			var cell := Vector2i(x_lo + i * 9, f)
			if model.place("office", cell) == TowerModel.Result.OK:
				model.placement_at(cell).variant = (8 + i) if f == 1 else (13 - i)
	for i in range(3):
		var sc := Vector2i(x_lo + i * 6, 3)
		if model.place("stairs", sc) == TowerModel.Result.OK:
			model.placement_at(sc).variant = i
		var ec := Vector2i(x_lo + 18 + i * 6, 3)
		if model.place("escalator", ec) == TowerModel.Result.OK:
			model.placement_at(ec).variant = i
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Evidence tower for the wave 3 shops (tier 3 forced): the new variants only, forced by index, packed left to right.
func _build_evidence_shops_tower() -> void:
	sim.tier_state.current = 3
	model.tier = 3
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 7):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 56):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 6):
		model.place("stairs", Vector2i(x_lo + (0 if f % 2 == 0 else 6), f))
	var plans: Array = [["boutique", 3, 2], ["boutique", 5, 2], ["snack_bar", 4, 2], ["snack_bar", 6, 2], ["bistro", 3, 2], ["bistro", 5, 2]]
	for f in range(1, 7):
		var plan: Array = plans[f - 1]
		var x := x_lo + 12
		for k in int(plan[2]):
			var cell := Vector2i(x, f)
			if model.place(str(plan[0]), cell) == TowerModel.Result.OK:
				model.placement_at(cell).variant = int(plan[1]) + k
				x += catalog.get_def(str(plan[0])).width
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Evidence tower for the food rooms: floors 1-4, each 3 snack bars, 2 bistros and 2 offices side by side
## (tier forced to 3 so the bistro is placeable), one stairs chain at the left end inside the lobby span.
func _build_evidence_food_tower() -> void:
	sim.tier_state.current = 3
	model.tier = 3
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 5):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 108):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 4):
		model.place("stairs", Vector2i(x_lo + (0 if f % 2 == 0 else 6), f))
	var plan: Array[String] = ["snack_bar", "snack_bar", "snack_bar", "bistro", "bistro", "office", "office"]
	for f in range(1, 5):
		var x := x_lo + 12
		for i in plan.size():
			var id := plan[plan.size() - 1 - i] if f % 2 == 0 else plan[i]
			if model.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def(id).width
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Wave 3 detail evidence tower (tier 3 forced): floor 1 bistros, floor 2 boutiques and singles, floor 3 doubles and singles.
func _build_evidence_rooms_tower() -> void:
	sim.tier_state.current = 3
	model.tier = 3
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 5):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 108):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 4):
		model.place("stairs", Vector2i(x_lo + (0 if f % 2 == 0 else 6), f))
	var plans: Array = [["bistro", "bistro", "bistro", "bistro"], ["boutique", "boutique", "boutique", "boutique", "hotel_single", "hotel_single", "hotel_single", "hotel_single"],
			["hotel_double", "hotel_double", "hotel_double", "hotel_double", "hotel_double", "hotel_single", "hotel_single", "hotel_single"],
			["boutique", "boutique", "boutique", "hotel_double", "hotel_double", "hotel_single", "hotel_single"]]
	for f in range(1, 5):
		var x := x_lo + 12
		for id: String in plans[f - 1]:
			if model.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def(id).width
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Home-life evidence tower (tier 3 forced): floors 1-4 of apartments with a condo at the end, stairs at the left.
## AR-027 evidence tower (tier 3 forced): one new tank or neon room per floor, floors 1-4, stairs at the left.
func _build_evidence_tanks_tower() -> void:
	sim.tier_state.current = 3
	model.tier = 3
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 5):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 48):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 4):
		model.place("stairs", Vector2i(x_lo + (0 if f % 2 == 0 else 6), f))
	var plans: Array = [["office", 14], ["bistro", 7], ["snack_bar", 8], ["apartment", 12]]
	for f in range(1, 5):
		var cell := Vector2i(x_lo + 12, f)
		if model.place(str(plans[f - 1][0]), cell) == TowerModel.Result.OK:
			model.placement_at(cell).variant = int(plans[f - 1][1])
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


func _build_evidence_standrooms_tower() -> void:
	sim.tier_state.current = 3
	model.tier = 3
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 8):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 48):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 7):
		model.place("stairs", Vector2i(x_lo + (0 if f % 2 == 0 else 6), f))
	var plans: Array = ["clinic", "security_post", "plant_room", "recycling_plant", "cinema"]
	for f in range(1, 6):
		model.place(str(plans[f - 1]), Vector2i(x_lo + 12, f if f < 5 else 5))
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Evidence builders: places `def_id` at the first cell in [x_from, x_end) on floor `f` that the model accepts
## (clear of the lift/utility shafts and other obstructions), sets its variant and returns the cell x, or -1 with a warning.
func _evidence_place_clear(def_id: String, x_from: int, x_end: int, f: int, variant: int) -> int:
	var width: int = catalog.get_def(def_id).width
	var last := TowerModel.Result.OK
	var x := x_from
	while x + width <= x_end:
		var cell := Vector2i(x, f)
		last = model.place(def_id, cell)
		if last == TowerModel.Result.OK:
			model.placement_at(cell).variant = variant
			print("[evidence] %s floor %d placed at cell offset %d" % [def_id, f, x - catalog.start_lobby_x])
			return x
		x += 1
	push_warning("evidence builder: %s not placed on floor %d in x %d..%d (last result %d)" % [def_id, f, x_from, x_end, last])
	return -1


func _build_evidence_homes_tower() -> void:
	sim.tier_state.current = 3
	model.tier = 3
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 7):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 60):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 6):
		model.place("stairs", Vector2i(x_lo + (0 if f % 2 == 0 else 6), f))
	for f in range(1, 7):
		var x := x_lo + 12
		var apt_x := _evidence_place_clear("apartment", x, x_lo + 60, f, 5 + f)
		if apt_x >= 0:
			x = apt_x + catalog.get_def("apartment").width
		if f <= 4:
			_evidence_place_clear("condo", x, x_lo + 60, f, 3 + f)
	model.lines.config.enforce = false  # evidence towers are fully supplied: no power/water hatching, residents move in
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Cell (from the lobby start) where `--evidence-shopdetails` anchors its rooms: right of the starter utility shaft
## (x_lo+20..21); the evidence slab ends near x_lo+58, so rooms wider than 24 (cinema) start further left.
func _evidence_shopdetails_x(def_id: String) -> int:
	var def := catalog.get_def(def_id)
	return 34 if def == null or def.width <= 24 else 26


func _build_evidence_shopdetails_tower(def_id: String, page: int) -> void:
	# Tall late-tier rooms need their own unlock tier and site: the Transit Hub (tier IV) sits below ground, the Sky Garden (tier V)
	# on floor 50+. Both default to variant 2, the one with seats, and get a census (offices) so visitors arrive and sit.
	var seat_variant: int = _evidence_arg_int(OS.get_cmdline_user_args(), "--evidence-variant=", 2)
	if def_id == "transit_hub":
		_build_evidence_tower()
		_build_evidence_m7_hub()
		var hub := model.placement_at(Vector2i(catalog.start_lobby_x + 22, -1))
		if hub != null:
			hub.variant = seat_variant
		else:
			print("[evidence] shopdetails: transit_hub did not place at floor -1")
		return
	if def_id == "sky_garden":
		_build_evidence_skygarden_tower(1, seat_variant)
		return
	sim.tier_state.current = maxi(3, catalog.get_def(def_id).tier if catalog.get_def(def_id) != null else 3)
	model.tier = sim.tier_state.current
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	var only_variant: int = _evidence_arg_int(OS.get_cmdline_user_args(), "--evidence-variant=", -1)
	var top: int = 8 if only_variant >= 0 else 4
	for f in range(1, top + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 70):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, top):
		model.place("stairs", Vector2i(x_lo + (0 if f % 2 == 0 else 6), f))  # left of the starter utility shaft (x_lo+20..21), as the home details tower
	for f in range(1, top + 1 if only_variant < 0 else 2):
		var slot := page * 4 + f - 1 if only_variant < 0 else only_variant
		var cell := Vector2i(x_lo + _evidence_shopdetails_x(def_id), f)  # clear of the utility shaft and the stairs
		var place_result := model.place(def_id, cell)
		if place_result == TowerModel.Result.OK:
			model.placement_at(cell).variant = slot
		else:
			print("[evidence] shopdetails: %s did not place at floor %d: %s" % [def_id, f, TowerModel.result_text(place_result)])
	model.lines.config.enforce = false  # evidence towers are fully supplied: no power/water hatching over the rooms
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


func _build_evidence_homedetails_tower(page: int) -> void:
	sim.tier_state.current = 3
	model.tier = 3
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 5):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 60):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 4):
		model.place("stairs", Vector2i(x_lo + (0 if f % 2 == 0 else 6), f))
	for f in range(1, 5):
		var slot := page * 4 + f - 1
		var x := x_lo + 12
		var acell := Vector2i(x, f)
		if slot < 13 and model.place("apartment", acell) == TowerModel.Result.OK:
			model.placement_at(acell).variant = slot
			x += catalog.get_def("apartment").width
		var ccell := Vector2i(x, f)
		if model.place("condo", ccell) == TowerModel.Result.OK:
			model.placement_at(ccell).variant = slot % 8
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


func _build_evidence_home_tower(plan: Array[String] = ["apartment", "apartment", "condo", "condo"]) -> void:
	sim.tier_state.current = 3
	model.tier = 3
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 5):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 60):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 4):
		model.place("stairs", Vector2i(x_lo + (0 if f % 2 == 0 else 6), f))
	for f in range(1, 5):
		var x := x_lo + 12
		for id in plan:
			if model.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def(id).width
	model.lines.config.enforce = false  # evidence towers are fully supplied: no power/water hatching, residents move in
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Tier V evidence tower: two Sky Gardens side by side starting on floor 50.
func _build_evidence_skygarden_tower(garden_count: int = 2, garden_variant: int = -1) -> void:
	sim.tier_state.current = 5
	model.tier = 5
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, 60):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 60):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	var results := {}
	for i in range(garden_count):
		results["garden%d" % i] = TowerModel.result_text(model.place("sky_garden", Vector2i(x_lo, 50 + i * 4)))
		if garden_variant >= 0 and model.placement_at(Vector2i(x_lo, 50 + i * 4)) != null:
			model.placement_at(Vector2i(x_lo, 50 + i * 4)).variant = garden_variant
	# Offices on floors 1-8 give the census (visitors), a lift reaches floor 50 so people can get to the garden.
	model.lines.config.enforce = false  # evidence only: no power/water hatching or line gating
	for of in range(1, 9):
		for ox in [x_lo, x_lo + 9]:
			model.place("office", Vector2i(ox, of))
	for of in range(1, 9):  # a second block right of the lifts' columns doubles the census (40 garden seats need ~25+ evening visitors)
		for ox in [x_lo + 36, x_lo + 45]:
			model.place("office", Vector2i(ox, of))
	for f in range(0, 8):
		model.place("stairs", Vector2i(x_lo + 24 + (0 if f % 2 == 0 else 6), f))
	var lift_x := x_lo + 31  # gardens take x_lo..+29, so the lifts stand in the free columns beside them  # right of the starter utility shaft; two local lifts share a sky lobby at floor 30
	var sky30: Array[Vector2i] = []
	for x in range(x_lo, x_lo + 60):
		sky30.append(Vector2i(x, 29))
	model.place_many("sky_lobby", sky30)
	for seg: Array in [[0, 30], [29, 22]]:
		var lr := TowerModel.Result.OCCUPIED
		var lx := lift_x
		while lr != TowerModel.Result.OK and lx < x_lo + 56:  # first free column (the gardens and the utility shaft take some)
			lr = model.place_shaft("lift", Vector2i(lx, seg[0] as int), seg[1] as int)
			if lr != TowerModel.Result.OK:
				lx += 1
		if lr == TowerModel.Result.OK:
			model.set_shaft_cars(model.placement_at(Vector2i(lx, seg[0] as int)).uid, 4)
		results["lift%d" % (seg[0] as int)] = "%s x=%d" % [TowerModel.result_text(lr), lx]
	print("[evidence] sky garden place results %s" % results)
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Tier V evidence tower: a Transit Hub on floors 1-3 and three Critic Suites on floor 5.
func _build_evidence_critic_transit_tower() -> void:
	_build_evidence_m7_hub()  # the hub is a "below" facility: basement at floors -3..-1, right of the starter utility shaft
	sim.tier_state.current = 5
	model.tier = 5
	var saved_funds := model.funds
	model.funds = saved_funds * 100
	var x_lo := catalog.start_lobby_x
	for f in range(1, 7):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 52):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	var results := {}
	results["transit_hub"] = "hub at floor -1: %s" % ("placed" if model.placement_at(Vector2i(x_lo + 22, -1)) != null else "MISSING")
	for i in range(3):  # x_lo+20..21 is the utility shaft, so the suites skip it
		results["critic%d" % i] = TowerModel.result_text(model.place("penthouse_critic", Vector2i(x_lo + (0 if i == 0 else 22 + (i - 1) * 12), 5)))
	for i in range(2):
		results["plant%d" % i] = TowerModel.result_text(model.place("plant_room", Vector2i(x_lo + 31, 4 - i * 2)))
	# Census for the PR 250 hub windows (10+ commuters): offices on floors 1-4 either side of the shaft/plant rooms, stairs up from the lobby.
	var office_fail := 0
	for f in range(1, 5):
		for ox in [x_lo, x_lo + 9, x_lo + 34, x_lo + 43]:
			if model.place("office", Vector2i(ox, f)) != TowerModel.Result.OK:
				office_fail += 1
	var stair_fail := 0
	for f in range(0, 4):
		if model.place("stairs", Vector2i(x_lo + (46 if f % 2 == 0 else 50), f)) != TowerModel.Result.OK:
			stair_fail += 1
	results["census"] = "office fails %d, stairs fails %d" % [office_fail, stair_fail]
	print("[evidence] critic/transit place results %s" % results)
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## M7 evidence: floors 1-`top` slab (tier V, rich) so tall facilities can be placed or previewed.
func _build_evidence_m7_slab(top: int) -> void:
	sim.tier_state.current = 5
	model.tier = 5
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	var x_lo := catalog.start_lobby_x
	for f in range(1, top + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 60):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## M7 evidence: forces tier IV and places a Transit Hub at floor -1 (spans -3..-1) under the lobby.
func _build_evidence_m7_hub() -> void:
	sim.tier_state.current = 4
	model.tier = 4
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	model.lines.config.enforce = false  # evidence only: removing the starter water plant must not hatch the tower
	# The starter core fills floor -1 (power x_lo..+19 on -1, utility shaft +20..21, water pumphouse x_lo..+15 on -2): the hub goes
	# where the pumphouse stood, right of the shaft, with stairs up to the lobby floor.
	var hub_x := catalog.start_lobby_x + 22
	print("[evidence] m7 starter water plant bulldozed: ", TowerModel.result_text(model.bulldoze(Vector2i(hub_x, -1))))
	for f in [-1, -2, -3]:
		var bcells: Array[Vector2i] = []
		for x in range(hub_x, hub_x + 40):
			bcells.append(Vector2i(x, f))
		print("[evidence] m7 basement slab %d: %d" % [f, model.place_many("floor", bcells)])
	print("[evidence] m7 hub place result ", TowerModel.result_text(model.place("transit_hub", Vector2i(hub_x, -1))))
	print("[evidence] m7 hub stairs ", TowerModel.result_text(model.place("stairs", Vector2i(hub_x + 31, -1))))
	sim.sync_with_model()
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## The placement with the lowest settled score among graded (non-grey) facilities, or null.
func _worst_facility() -> TowerModel.Placement:
	var worst: TowerModel.Placement = null
	var low := INF
	for p in model.placements():
		var fs := sim.facility_state(p.uid)
		if fs != null and fs.grade != FacilityState.Grade.GREY and fs.last_score < low:
			low = fs.last_score
			worst = p
	return worst


## Inspect tool: a selected facility opens the top-right pop-up card (Hud.show_inspect_card); deselecting
## (empty cell, Esc, another tool) closes it.
func _on_selection_changed(p: TowerModel.Placement) -> void:
	_hud.show_inspect_card(p)


## Controller status text goes to the footer, except the per-facility line the pop-up card replaces.
func _on_controller_status(text: String) -> void:
	if _controller.tool == BuildController.Tool.INSPECT and _hud.is_inspect_card_open():
		return
	_hud.set_status(text)


func _frame_start() -> void:
	var cx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
	_camera.set_zoom_index(1)
	_camera.center_on(Vector2(cx, -160.0 * TowerGrid.LEGACY_SCALE))


## Deterministic 10-floor tower: lobby, floors 1..10, a stairs chain, greedy-filled rooms.
## With `crowded`: floors 1-4 only, all offices, one stairs chain, so every worker queues for the single ground-floor stairs.
func _build_evidence_tower(crowded: bool = false) -> void:
	var saved_funds := model.funds
	model.funds = saved_funds * 10  # enough to fill; restored below
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	var top := 4 if crowded else 10
	for f in range(1, top + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, top if not crowded else 4):
		model.place("stairs", Vector2i(56 if f % 2 == 0 else 62, f))
	for f in range(1, top + 1):
		var mix: Array[String] = ["office", "office", "snack_bar"]
		if crowded:
			mix = ["office"]
		elif f > 4:
			mix = ["apartment", "apartment", "snack_bar"]
		var i := 0
		var x := x_lo
		while x <= x_hi:
			var existing := model.placement_at(Vector2i(x, f))
			if existing != null:
				x = existing.cell.x + existing.width
				continue
			var id := mix[i % mix.size()]
			if model.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def(id).width
				i += 1
			else:
				x += 1
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


const SKY_EVIDENCE_FLOORS := 35


## Deterministic 35-floor tower: express shaft, escalator low, sky lobby on floor 15, visitor
## facilities beside it, offices elsewhere. Tier is forced to 5 so every def is placeable.
func _build_evidence_sky_tower(express_only_upper: bool = false) -> void:
	var saved_funds := model.funds
	model.funds = saved_funds * 1000
	model.tier = 5
	model.lines.config.enforce = false  # evidence only: the starter core does not supply this tower, so visitors would stay at 0
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	for f in range(1, SKY_EVIDENCE_FLOORS + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	var sky: Array[Vector2i] = []
	for x in range(x_lo, x_hi + 1):
		sky.append(Vector2i(x, 15))
	model.place_many("sky_lobby", sky)
	var express_h := SKY_EVIDENCE_FLOORS + 1
	if express_only_upper:  # both express ends must be stops (lobby, sky lobby): second sky floor at 30, shaft 0..30
		sim.tier_state.current = 3
		var sky30: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1):
			sky30.append(Vector2i(x, 30))
		model.place_many("sky_lobby", sky30)
		express_h = 31
	var er := model.place_shaft("express_lift", Vector2i(LIFT_EVIDENCE_X - 8, 0), express_h)
	if er == TowerModel.Result.OK:
		model.set_shaft_cars(model.placement_at(Vector2i(LIFT_EVIDENCE_X - 8, 0)).uid, 3)
	if express_only_upper:  # local lifts 0..14 and 15..35, so floors above the sky lobby need the express
		for seg: Array in [[0, 15], [15, SKY_EVIDENCE_FLOORS - 14]]:
			var sc := Vector2i(LIFT_EVIDENCE_X + 4, seg[0] as int)
			if model.place_shaft("lift", sc, seg[1] as int) == TowerModel.Result.OK:
				model.set_shaft_cars(model.placement_at(sc).uid, 3)
	else:
		var lr := model.place_shaft("lift", Vector2i(LIFT_EVIDENCE_X + 4, 0), 30)
		model.set_shaft_cars(model.placement_at(Vector2i(LIFT_EVIDENCE_X + 4, 0)).uid, 4) if lr == TowerModel.Result.OK else null
	model.place("stairs", Vector2i(LIFT_EVIDENCE_X - 20, 0))
	model.place("escalator", Vector2i(x_lo + 2, 13))
	model.place("escalator", Vector2i(x_lo + 2, 1))
	var visit: Array[String] = ["bistro", "boutique", "cinema", "clinic", "event_hall", "car_park", "recycling_plant"]
	var vi := 0
	for f in range(1, SKY_EVIDENCE_FLOORS + 1):
		var x := x_lo
		while x <= x_hi:
			var existing := model.placement_at(Vector2i(x, f))
			if existing != null:
				x = existing.cell.x + existing.width
				continue
			var id := "office"
			if f >= 14 and f <= 16:
				id = visit[vi % visit.size()]
				vi += 1
			if model.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def(id).width
			else:
				x += 1
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


const LIFT_EVIDENCE_X := 58  ## left cell of the evidence shaft
const LIFT_EVIDENCE_FLOORS := 25
const LIFT_EVIDENCE_CARS := 5


## Deterministic 25-floor tower: lobby, floors 1..25, one 2-car shaft (floors 0..25), offices elsewhere.
func _build_evidence_lift_tower() -> void:
	var saved_funds := model.funds
	model.funds = saved_funds * 100
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	for f in range(1, LIFT_EVIDENCE_FLOORS + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	var uid_cell := Vector2i(LIFT_EVIDENCE_X, 0)
	model.place_shaft("lift", uid_cell, LIFT_EVIDENCE_FLOORS + 1)
	var sp := model.placement_at(uid_cell)
	if sp != null:
		model.set_shaft_cars(sp.uid, LIFT_EVIDENCE_CARS)
	for f in range(1, LIFT_EVIDENCE_FLOORS + 1):
		var x := x_lo
		while x <= x_hi:
			var existing := model.placement_at(Vector2i(x, f))
			if existing != null:
				x = existing.cell.x + existing.width
				continue
			if model.place("office", Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def("office").width
			else:
				x += 1
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)


## Steps the sim to a weekday morning until lift queues exist (at least 6 waiting), then pauses.
func _fast_forward_to_lift_rush() -> void:
	sim.sync_with_model()
	var guard := sim.config.minutes_per_day * sim.config.days_per_quarter * 2
	while guard > 0:
		sim.step_minute()
		guard -= 1
		if sim.clock.is_weekend() or sim.clock.day() < 1 or sim.clock.minute_of_day() > 600:
			continue
		var waiting := 0
		for v in sim.people_views():
			if v.state == Person.State.LIFT_WAIT:
				waiting += 1
		if waiting >= 6 and sim.clock.minute_of_day() >= 510:
			break
	sim.set_speed(0)


## Tab id for `--evidence-tab=<Work|Living|Food and Shops|Transport>` (matched by id or name,
## case-insensitive), else "" . `--evidence-tabs` alone opens the first non-structure tab (Work).
## Minute of day from `--evidence-daynight=HH:MM`, or -1 when absent.
func _evidence_daynight_minute(args: PackedStringArray) -> int:
	for a in args:
		if a.begins_with("--evidence-daynight="):
			var parts := a.substr("--evidence-daynight=".length()).split(":")
			if parts.size() == 2:
				return int(parts[0]) * 60 + int(parts[1])
	return -1


func _evidence_tab(args: PackedStringArray) -> String:
	for a in args:
		if a.begins_with("--evidence-tab="):
			var want := a.substr("--evidence-tab=".length()).to_lower()
			for t in catalog.tabs:
				if String(t["id"]).to_lower() == want or String(t["name"]).to_lower() == want:
					return String(t["id"])
	if args.has("--evidence-tabs"):
		return "work"
	return ""


## Evidence only: forces stress on the visible people so every pose and overlay shows. Cycles
## calm / uneasy / angry (0, 40, 80) over the people sorted by uid, seated and queuing alike.
func _force_evidence_stress() -> void:
	var levels: Array[float] = [0.0, 40.0, 80.0]
	var i := 0
	var ids: Array[int] = []
	for v in sim.people_views():
		ids.append(v.uid)
	ids.sort()
	for uid in ids:
		var p := sim.person(uid)
		p.stress = levels[i % levels.size()]
		p.rest_since = sim.clock.time_minutes()
		p.rest_rate_per_hour = 0.0
		i += 1


## Shortage Report Show: enter the utility view for `utility` and pan to its first SHED/NONE room.
func _on_show_in_utility_view(utility: String) -> void:
	_controller.set_utility_view(true)
	_controller.set_lines_utility(utility)
	var cell: Variant = sim.utilities.first_down_room_cell(utility) if sim.utilities != null else null
	if cell != null:
		_camera.focus_cell(cell as Vector2i)
