extends Control
## Standalone capture harness for TutorialLayer: a stub Control stands in for the build-bar Office card
## and is registered under step t03's target_id. Not shipped; used for production/qa/evidence/tutorial-coach.png.
## User arg `-- --touch` switches to touch copy (tutorial-coach-touch.png).

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.11, 0.13)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var cfg: TutorialConfig = TutorialConfig.load_from_file()
	var target_id: StringName = StringName(str(cfg.step("t03").get("target_id", "")))
	var stub := Button.new()
	stub.text = "Office (stub)"
	stub.position = Vector2(520, 600)
	stub.size = Vector2(160, 70)
	add_child(stub)
	var reg := TutorialTargetRegistry.new()
	reg.register(target_id, stub)
	var state := TutorialState.new()
	state.status = TutorialState.ACTIVE
	state.data_version = cfg.data_version
	state.step_id = "t03"
	var caps: Array[String] = ["problem_feed", "stress_overlay", "tenant_wishes"]
	var ctrl := TutorialController.new(cfg, TutorialProbe.new(), TutorialCapabilities.fixed(caps, caps), state)
	var layer: TutorialLayer = (load("res://src/tutorial/ui/tutorial_layer.tscn") as PackedScene).instantiate()
	add_child(layer)
	layer.bind(ctrl, cfg, reg)
	ctrl.resume()
	if OS.get_cmdline_user_args().has("--touch"):
		layer.set_touch_mode(true)
