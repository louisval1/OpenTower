class_name TutorialHost
extends Node
## Owns the tutorial objects (config, probe, capabilities, controller, target registry, layer) and
## starts the guide only when the player asks for Help, unless `tutorial/auto_start` is true.
##
## Implements: design/quick-specs/tutorial-onboarding-design.md 6.1 (probe feeds) and 9 (gates).
## Presentation and event plumbing only: it never writes to the model or the sim. The HUD, model, sim
## and build controller are passed in as plain objects so tests inject fakes.
##
## Staging (seed funds and clock, pause policy, funds floor, `needs`) lives in TutorialStager, created on
## the first Help so that flag-off stays inert. The host only calls it; it never stages anything itself.

## Project setting that starts the guide on launch. Default false: Help starts it.
const AUTO_START_SETTING: String = "tutorial/auto_start"
const LAYER_SCENE: String = "res://src/tutorial/ui/tutorial_layer.tscn"

var config: TutorialConfig
var probe: TutorialProbe
var capabilities: TutorialCapabilities
var controller: TutorialController
var registry: TutorialTargetRegistry
var stager: TutorialStager
var layer: TutorialLayer

var _hud: Object
var _sim: Simulation
var _model: TowerModel
var _sources_bound: bool = false
var _build_controller: Object


## Registry whose lookups and reveal paths come from the HUD (Hud.get_ui_target / get_reveal_path).
class HudRegistry extends TutorialTargetRegistry:
	var hud: Object

	func _init(h: Object) -> void:
		hud = h
		set_resolver(func(id: StringName) -> Variant:
			return hud.call("get_ui_target", id) if is_instance_valid(hud) and hud.has_method("get_ui_target") else null)

	func get_reveal_path(id: StringName) -> Array[StringName]:
		var out: Array[StringName] = []
		if is_instance_valid(hud) and hud.has_method("get_reveal_path"):
			for p: Variant in hud.call("get_reveal_path", id):
				out.append(StringName(p))
		return out


## True when the project setting asks for the guide to start on launch (default false).
static func auto_start_enabled() -> bool:
	return bool(ProjectSettings.get_setting(AUTO_START_SETTING, false))


## Builds everything and wires the probe. Does not start the guide.
## `cfg`, `caps` and `p` default to the real data and a fresh probe; tests pass fakes.
func setup(hud: Object, model: TowerModel, sim: Simulation, build_controller: Object = null,
		cfg: TutorialConfig = null, caps: TutorialCapabilities = null, p: TutorialProbe = null) -> void:
	_hud = hud
	_sim = sim
	_model = model
	config = cfg if cfg != null else TutorialConfig.load_from_file()
	probe = p if p != null else TutorialProbe.new()
	capabilities = caps if caps != null else TutorialCapabilities.from_config(config)
	controller = TutorialController.new(config, probe, capabilities)
	registry = HudRegistry.new(hud)
	_build_controller = build_controller
	layer = (load(LAYER_SCENE) as PackedScene).instantiate() as TutorialLayer
	layer.tick_controller = true
	add_child(layer)
	layer.bind(controller, config, registry)
	_follow_input_mode()
	set_process(true)


## Mirrors the game's InputModeService (build_controller.camera.input_mode) into the copy lookup.
func _follow_input_mode() -> void:
	var cam: Variant = _build_controller.get("camera") if _build_controller != null else null
	var svc: Variant = cam.get("input_mode") if cam is Object else null
	if not (svc is InputModeService):
		return
	var ims: InputModeService = svc as InputModeService
	ims.input_mode_changed.connect(func(m: int) -> void: layer.set_touch_mode(m == InputModeService.Mode.TOUCH))
	layer.set_touch_mode(ims.is_touch())


## Starts the guide on launch when the setting is on. Call after setup().
func start_if_auto() -> void:
	if auto_start_enabled():
		on_help_requested()


## Help pressed: start the guide, or replay it when it already ended. No-op while it is running.
func on_help_requested() -> void:
	if controller == null:
		return
	_bind_sources()
	if stager == null:
		stager = TutorialStager.new(config, controller, _model, _sim)
		stager.probe = probe
	match controller.state.status:
		TutorialState.ACTIVE:
			return
		TutorialState.COMPLETED, TutorialState.LEFT, TutorialState.SKIPPED:
			stager.forget_seed()
			stager.seed_start()
			controller.replay()
		_:
			stager.seed_start()
			controller.start()


## True while a step is being played.
func is_running() -> bool:
	return controller != null and controller.current_step() != ""


func _process(delta: float) -> void:
	# Unpaused real seconds with no relevant input drive the hint ladder (the layer ticks the controller).
	# A `paused` step holds the sim at speed 0 while the player builds, so its idle time counts too (TP-8).
	if not is_running():
		return
	var paused_step: bool = str(config.step(controller.current_step()).get("pause", "")) == "paused"
	if paused_step or (_sim != null and _sim.speed() > 0):
		layer.note_idle(delta)


func _on_selection_changed(p: TowerModel.Placement) -> void:
	if p != null:
		probe.emit_event("facility_panel_opened", {"uid": p.uid, "def_id": p.def_id})


## Connects the probe to the model, sim, HUD and build controller, once. Deferred to the first Help so
## that with the guide never opened nothing of the tutorial listens to gameplay (flag-off is inert).
func _bind_sources() -> void:
	if _sources_bound:
		return
	_sources_bound = true
	if _model != null:
		probe.bind_tower(_model)
	if _sim != null:
		probe.bind_simulation(_sim)
	probe.bind_hud(_hud)
	if _hud.has_signal("camera_moved"):
		_hud.connect("camera_moved", func(_rect: Rect2) -> void: probe.emit_event("camera_moved"))
	if _build_controller != null and _build_controller.has_signal("selection_changed"):
		_build_controller.connect("selection_changed", _on_selection_changed)
