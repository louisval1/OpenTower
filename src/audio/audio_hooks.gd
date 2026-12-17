class_name AudioHooks
extends RefCounted
## Wires gameplay signals to the audio runtime. One call from Main: AudioHooks.bind(...).
## Listens only; it never changes sim or tower state (audio-direction section 3.2 triggers).

const ROMAN: Array[String] = ["I", "II", "III", "IV", "V"]

var audio: AudioManager
var model: TowerModel
var sim: Simulation
var _last_hour: int = -1
var _last_funds: int = 0


## Connects the build controller, tower model, simulation and HUD to `p_audio`.
## Any argument may be null (its hooks are skipped).
static func bind(p_audio: AudioManager, controller: BuildController, p_model: TowerModel, p_sim: Simulation, hud: Hud) -> AudioHooks:
	var h := AudioHooks.new()
	h.audio = p_audio
	h.model = p_model
	h.sim = p_sim
	if controller != null:
		controller.placed.connect(h._on_placed)
		controller.bulldozed.connect(h._on_bulldozed)
		controller.build_denied.connect(h._on_build_denied)
	if p_model != null:
		h._last_funds = p_model.funds
		p_model.funds_changed.connect(h._on_funds_changed)
	if p_sim != null:
		p_sim.lift_event.connect(h._on_lift_event)
		p_sim.tier_changed.connect(h._on_tier_changed)
		p_sim.quarter_settled.connect(h._on_quarter_settled)
		p_sim.minute_ticked.connect(h._on_minute_ticked)
		p_sim.speed_changed.connect(h._on_speed_changed)
		h._on_speed_changed(p_sim.speed())
		h._on_minute_ticked(p_sim.clock.minute)
	if hud != null:
		hud.tower_report_toggled.connect(h._on_panel_toggled)
		hud.finance_report_toggled.connect(h._on_panel_toggled)
		h._connect_buttons(hud)
		hud.get_tree().node_added.connect(h._on_node_added)
	return h


func _on_placed(def_id: String, _count: int, kind: String) -> void:
	match kind:
		"structure":
			audio.play_sfx("sfx_build_place_structure")
		"shaft":
			audio.play_sfx("sfx_build_lift_shaft")
		_:
			audio.play_sfx("sfx_build_place")


func _on_bulldozed(_count: int) -> void:
	audio.play_sfx("sfx_build_bulldoze")


func _on_build_denied(_result: int) -> void:
	audio.play_sfx("sfx_build_error")


func _on_funds_changed(funds: int) -> void:
	var amount: int = funds - _last_funds
	_last_funds = funds
	if amount > 0:
		audio.play_sfx("sfx_money_in")
	elif amount < 0:
		audio.play_sfx("sfx_money_out")


## Lift arrival: ALIGHTED rings the ding and opens the doors; BOARDED closes them. Events are person
## events, so this approximates the car's door cycle; per-id cooldowns thin the repeats.
func _on_lift_event(e: LiftEvent) -> void:
	if sim == null or sim.speed() == 0 or sim.speed() > 3:
		return
	match e.kind:
		LiftEvent.Kind.ALIGHTED:
			audio.play_sfx(_ding_for(e.shaft_uid))
			audio.play_sfx("sfx_lift_door_open")
		LiftEvent.Kind.BOARDED:
			audio.play_sfx("sfx_lift_door_close")


func _ding_for(shaft_uid: int) -> String:
	if model != null:
		for p: TowerModel.Placement in model.placements():
			if p.uid == shaft_uid:
				return "sfx_lift_ding_service" if p.def_id == "service_lift" else "sfx_lift_ding_std"
	return "sfx_lift_ding_std"


func _on_tier_changed(new_tier: int, _grant: int) -> void:
	audio.play_stinger("stg_tier_motif_" + ROMAN[clampi(new_tier - 1, 0, ROMAN.size() - 1)])


func _on_quarter_settled(_quarter: int, ledger: Ledger) -> void:
	var id: String = "stg_eval_close_pos" if ledger.net() >= 0 else "stg_eval_close_neg"
	audio.play_stinger(id, -4.0 if sim != null and sim.speed() >= 10 else 0.0)


## Re-picks the ambience and music beds when the game hour changes.
func _on_minute_ticked(minute: int) -> void:
	var hour: int = (minute % 1440) / 60
	if hour == _last_hour:
		return
	_last_hour = hour
	var weekend: bool = sim.clock.is_weekend() if sim != null else false
	audio.set_ambience_for_time(float(hour), weekend)
	audio.play_music_for_time(float(hour), weekend)


func _on_speed_changed(speed: int) -> void:
	audio.set_sim_speed(speed)


func _on_panel_toggled(on: bool) -> void:
	audio.play_ui("sfx_ui_panel_open" if on else "sfx_ui_panel_close")


## Every button in the HUD clicks (also buttons created later, via the tree's node_added).
func _connect_buttons(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node as BaseButton)
	for c: Node in node.get_children():
		_connect_buttons(c)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node as BaseButton)


func _hook_button(b: BaseButton) -> void:
	if b.has_meta(&"audio_hooked"):
		return
	b.set_meta(&"audio_hooked", true)
	b.pressed.connect(_on_button_pressed)


func _on_button_pressed() -> void:
	audio.play_ui("sfx_ui_button_click")
