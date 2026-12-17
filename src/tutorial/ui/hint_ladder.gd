class_name TutorialHintLadder
extends RefCounted
## Hint escalation when the player is stuck (design/ui/tutorial-ux-spec.md section 8), pure logic.
##
## Levels: 0 none, 1 pulse and hint text 1, 2 hint text 2, 3 hint text 3. Times come from the data:
## TutorialConfig.hint_time_s(step, level) = the step's stuck_s times hint_ladder_multipliers (these
## supersede the spec's 20/45/90 s). Idle time is whatever the owner feeds note_idle(), so the owner
## decides what "paused" means. The level is latched for the step: only reset() lowers it.

signal level_changed(level: int)

const MAX_LEVEL: int = 3
const OFF_TARGET_FOR_LEVEL_2: int = 3  ## Spec section 8: 3 off-target clicks reach level 2.

var level: int = 0
var idle_s: float = 0.0
var off_target_clicks: int = 0
var _cfg: TutorialConfig
var _step_id: String = ""


## Injects the config that supplies stuck_s and the multipliers.
func _init(cfg: TutorialConfig) -> void:
	_cfg = cfg


## Starts counting for a step from zero (also called on correct progress).
func reset(step_id: String) -> void:
	_step_id = step_id
	idle_s = 0.0
	off_target_clicks = 0
	level = 0


## Adds unpaused idle seconds; may raise the level.
func note_idle(delta_s: float) -> void:
	if _step_id.is_empty():
		return
	idle_s += maxf(delta_s, 0.0)
	_update()


## Records player input. A relevant one restarts the idle timer; an off-target click is counted
## and may raise the level, and does not restart the timer.
func note_input(relevant: bool = true) -> void:
	if relevant:
		idle_s = 0.0
	else:
		off_target_clicks += 1
		_update()


func _update() -> void:
	var target: int = level
	if float(_cfg.step(_step_id).get("stuck_s", 0)) > 0.0:
		for l: int in range(1, MAX_LEVEL + 1):
			if idle_s >= _cfg.hint_time_s(_step_id, l):
				target = maxi(target, l)
	if off_target_clicks >= OFF_TARGET_FOR_LEVEL_2:
		target = maxi(target, 2)
	if target != level:
		level = target
		level_changed.emit(level)
