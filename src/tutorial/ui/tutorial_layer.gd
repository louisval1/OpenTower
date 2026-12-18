class_name TutorialLayer
extends CanvasLayer
## The guide's presentation layer: coach panel plus highlight, driven by a TutorialController
## (design/ui/tutorial-ux-spec.md sections 3, 4, 8, 11, 12 and 13 E).
##
## Pure presentation. It reads controller signals and TutorialConfig copy, draws on its own layer and
## never edits the HUD. The only controller calls are the player's own buttons: skip_step(), end_guide(),
## and (optionally) tick(). Back is UI-only history and never calls the controller.
## Layer 80 sits above the Hud and below a pause menu or modal dialogs (the Hud has no explicit layer).
##
## Out of scope here: hard locks, world callouts, Show me, completion plaque, Help flyout.
## Data placeholders other than the step's own parameters (for example {cost}) stay literal unless the
## owner supplies them through set_text_vars().

## Real seconds the "Done" state is held before the next step shows (data key coach_done_hold_s).
const DEFAULT_DONE_HOLD_S: float = 1.2

## Registered HUD regions the coach panel keeps clear of (the build bar itself is found separately).
const BLOCKING_IDS: Array[StringName] = [
	&"hud.minimap", &"hud.floor_nav", &"hud.dock.left", &"hud.dock.right", &"hud.status", &"hud.toast",
	&"hud.tools.inspect", &"hud.tools.bulldoze", &"hud.tools.pan", &"hud.tools.move", &"hud.tools.undo", &"hud.tools.redo",
	&"hud.tools.overlays", &"hud.window.tower_report", &"hud.window.finance", &"hud.window.lift_editor",
]

## When true the layer calls controller.tick(delta) each frame. Off by default: the owner of the
## controller (main) normally ticks it, and a double tick would count real seconds twice.
@export var tick_controller: bool = false
## Pixels kept free at the bottom for the build bar; the panel's default spot sits above it.
@export var bottom_inset: float = 0.0

var reduce_motion: bool = false:
	set(v):
		reduce_motion = v
		if _highlight != null:
			_highlight.reduce_motion = v
var text_scale: float = 1.0

var _cfg: TutorialConfig
var _ctrl: TutorialController
var _registry: TutorialTargetRegistry
var _ladder: TutorialHintLadder
var _panel: TutorialCoachPanel
var _highlight: TutorialHighlight
var _history: Array[String] = []  ## Steps shown so far, for Back.
var _review: int = -1  ## Index into _history being reviewed, -1 when showing the live step.
var _live_id: String = ""
var _done_id: String = ""
var _done_left: float = 0.0
var _pending_start: String = ""
var _pending_finish: bool = false
var _target_id: StringName = &""
var _a11y_node: Control
var _a11y_prev_desc: String = ""
var _vars: Dictionary = {}
var _last_vp: Vector2 = Vector2.ZERO
var _last_rect: Rect2 = Rect2()
var _last_blocked: Array[Rect2] = []


func _init() -> void:
	layer = 80
	_highlight = TutorialHighlight.new()
	add_child(_highlight)
	_panel = TutorialCoachPanel.new()
	_panel.visible = false
	add_child(_panel)


func _ready() -> void:
	_panel.back_pressed.connect(_on_back)
	_panel.next_pressed.connect(_on_next)
	_panel.skip_step_pressed.connect(_on_skip_step)
	_panel.end_guide_pressed.connect(_on_end_guide)
	_panel.collapsed_changed.connect(_on_collapsed_changed)
	set_process(true)


## Wires the layer to a controller, its config and a target registry, then shows the current step if any.
func bind(controller: TutorialController, cfg: TutorialConfig, registry: TutorialTargetRegistry) -> void:
	_unbind()
	_ctrl = controller
	_cfg = cfg
	_registry = registry
	_ladder = TutorialHintLadder.new(cfg)
	_ladder.level_changed.connect(_on_hint_level)
	_panel.set_labels(_ui_labels())
	_highlight.look_here_text = _cfg.text("tutorial.ui.look_here")
	_highlight.reduce_motion = reduce_motion
	controller.step_started.connect(_on_step_started)
	controller.step_completed.connect(_on_step_completed)
	controller.step_skipped.connect(_on_step_skipped)
	controller.finished.connect(_on_finished)
	if controller.current_step() != "":
		_begin_step(controller.current_step())


func _unbind() -> void:
	if _ctrl == null:
		return
	_ctrl.step_started.disconnect(_on_step_started)
	_ctrl.step_completed.disconnect(_on_step_completed)
	_ctrl.step_skipped.disconnect(_on_step_skipped)
	_ctrl.finished.disconnect(_on_finished)
	_ctrl = null


## Switches touch/mouse copy and re-resolves the text of the step on screen (mode can change mid-step).
func set_touch_mode(touch: bool) -> void:
	if _cfg == null or _cfg.touch_mode == touch:
		return
	_cfg.touch_mode = touch
	_refresh()


## Adds `{name}` substitutions for copy placeholders the step data does not carry (cost, clock).
func set_text_vars(vars: Dictionary) -> void:
	_vars = vars
	_refresh()


## Owner feeds unpaused real seconds with no relevant input (the owner decides what "paused" means).
func note_idle(delta_s: float) -> void:
	if _ladder != null and _done_left <= 0.0 and _review < 0:
		_ladder.note_idle(delta_s)


## Owner reports player input. relevant=false means an off-target click (3 reach hint level 2).
func note_input(relevant: bool = true) -> void:
	if _ladder != null:
		_ladder.note_input(relevant)


## The coach panel (for tests and the harness).
func panel() -> TutorialCoachPanel:
	return _panel


## The highlight overlay (for tests and the harness).
func highlight() -> TutorialHighlight:
	return _highlight


## Current hint ladder level (0 to 3).
func hint_level() -> int:
	return _ladder.level if _ladder != null else 0


## Id of the step shown in the panel ("" when none), whether live, done-held or reviewed.
func shown_step() -> String:
	if _review >= 0:
		return _history[_review]
	return _done_id if _done_left > 0.0 else _live_id


## True while the Done state is being held before the next step.
func is_holding_done() -> bool:
	return _done_left > 0.0


func _process(delta: float) -> void:
	if _ctrl == null:
		return
	if tick_controller:
		_ctrl.tick(delta)
	if _done_left > 0.0:
		_done_left -= delta
		if _done_left <= 0.0:
			_end_done_hold()
	if _panel.visible:
		_panel.set_buttons(_can_back(), _ctrl.can_skip())
		_place()


func _input(event: InputEvent) -> void:
	if _ctrl == null or not _panel.visible:
		return
	if event is InputEventMouseButton and event.pressed:
		var pos: Vector2 = (event as InputEventMouseButton).position
		if _panel.get_global_rect().has_point(pos):
			return
		if _highlight.has_target() and _last_rect.grow(RING_PAD).has_point(pos):
			note_input(true)
		elif _live_id != "" and _done_left <= 0.0 and _review < 0:
			note_input(false)
	elif event is InputEventKey and event.pressed and event.alt_pressed \
			and (event as InputEventKey).keycode == KEY_G:
		_panel.focus_panel()


const RING_PAD: float = 8.0


func _ui_labels() -> Dictionary:
	var out: Dictionary = {}
	for k: String in _cfg.copy:
		if k.begins_with("tutorial.ui."):
			out[k.trim_prefix("tutorial.ui.")] = str(_cfg.copy[k])
	return out


func _on_step_started(id: String) -> void:
	if _done_left > 0.0:
		_pending_start = id
		return
	_begin_step(id)


func _on_step_completed(id: String) -> void:
	_done_id = id
	_done_left = float(_cfg.globals.get("coach_done_hold_s", DEFAULT_DONE_HOLD_S))
	_review = -1
	_clear_highlight()
	_refresh()


func _on_step_skipped(_id: String, _reason: String) -> void:
	pass  # The next step_started (or finished) follows and redraws.


func _on_finished(_status: String) -> void:
	if _done_left > 0.0:
		_pending_finish = true
		return
	_close()


func _end_done_hold() -> void:
	_done_left = 0.0
	_done_id = ""
	var next_id: String = _pending_start
	_pending_start = ""
	if next_id != "":
		_begin_step(next_id)
	elif _pending_finish:
		_pending_finish = false
		_close()
	else:
		_refresh()


func _close() -> void:
	_live_id = ""
	_review = -1
	_clear_highlight()
	_panel.visible = false


func _begin_step(id: String) -> void:
	_live_id = id
	_review = -1
	if _history.is_empty() or _history[_history.size() - 1] != id:
		_history.append(id)
	_ladder.reset(id)
	_panel.visible = true
	_panel.set_hidden(_ctrl.state.hidden)
	_refresh()


func _on_hint_level(level: int) -> void:
	if level >= 1:
		_highlight.pulse()
	_refresh()


## Rebuilds panel content and the highlight for what is currently shown.
func _refresh() -> void:
	if _cfg == null or not is_inside_tree():
		return
	var id: String = shown_step()
	if id == "":
		return
	var vp: Vector2 = _view_size()
	_panel.apply_layout(vp, text_scale)
	_highlight.pointer_size = 32.0 if vp.x < 1600.0 else 40.0
	var step: Dictionary = _cfg.step(id)
	var mode: TutorialCoachPanel.Mode = TutorialCoachPanel.Mode.LIVE
	if _done_left > 0.0:
		mode = TutorialCoachPanel.Mode.DONE
	elif _review >= 0:
		mode = TutorialCoachPanel.Mode.REVIEW
	var action: String = _t(str(step.get("action_key", "")), id)
	var hint: String = ""
	if mode == TutorialCoachPanel.Mode.DONE:
		action = _t("tutorial.%s.done" % id, id)
	elif mode == TutorialCoachPanel.Mode.REVIEW:
		hint = _cfg.text("tutorial.ui.review")
	elif _ladder.level >= 1:
		var keys: Array = step.get("hint_keys", []) as Array
		var idx: int = clampi(_ladder.level - 1, 0, keys.size() - 1)
		hint = _t(str(keys[idx]), id) if not keys.is_empty() else ""
	var n: int = _cfg.order.find(id) + 1
	_panel.show_content(n, _cfg.order.size(), _t(str(step.get("goal_key", "")), id),
			_t("tutorial.%s.body" % id, id), action, hint, mode, _pip_states(id))
	_panel.set_buttons(_can_back(), _ctrl.can_skip())
	if mode == TutorialCoachPanel.Mode.LIVE:
		_set_target(StringName(str(step.get("target_id", ""))))
	else:
		_clear_highlight()
	_place()


func _place() -> void:
	var vp: Vector2 = _view_size()
	var rect: Rect2 = _target_rect()
	var blocked: Array[Rect2] = _blocked_rects()
	if vp == _last_vp and rect == _last_rect and blocked == _last_blocked and _panel.size == _panel.current_size() and _highlight.has_target() == rect.has_area():
		return
	_last_vp = vp
	_last_rect = rect
	_last_blocked = blocked
	var psize: Vector2 = _panel.current_size()
	var spot: Rect2 = TutorialCoachPanel.choose_rect_avoiding(vp, psize, rect, blocked, _top_inset())
	_panel.position = spot.position
	if vp.x < TutorialCoachPanel.COMPACT_BELOW_W:
		_panel.size = Vector2(vp.x, psize.y)
	else:
		_panel.size = psize
	if rect.has_area():
		_highlight.set_target(rect)
	_highlight.set_panel_rect(Rect2(_panel.position, _panel.size))


## HUD regions the panel must not cover, resolved through the target registry (Hud.get_ui_target):
## the build bar, tools, minimap, docks, floor navigator and open windows. Unbuilt ids are skipped.
func _blocked_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _registry == null:
		return out
	if bottom_inset > 0.0:
		var vp: Vector2 = _view_size()
		out.append(Rect2(0.0, vp.y - bottom_inset, vp.x, bottom_inset))
	for id: StringName in BLOCKING_IDS:
		if _registry.is_target_visible(id):
			out.append(_registry.get_target_rect(id))
		# The build bar and the tool rail have no id of their own: block the panel container around
		# the registered control, so padding and gaps between buttons are kept clear too.
		var box: Control = _enclosing_panel(id)
		if box != null:
			out.append(box.get_global_rect())
	return out


## The nearest visible PanelContainer above the control registered under `id`, or null.
func _enclosing_panel(id: StringName) -> Control:
	var c: Control = _registry.get_target(id)
	if c == null or not c.is_visible_in_tree():
		return null
	var n: Node = c.get_parent() if c != null else null
	while n != null:
		if n is PanelContainer and (n as Control).is_visible_in_tree():
			return n as Control
		n = n.get_parent()
	return null


## Height of the top bar: the lowest bottom edge among the top-bar ids, else the spec default.
func _top_inset() -> float:
	var h: float = 0.0
	if _registry != null:
		for id: StringName in [&"hud.top.menu", &"hud.top.funds", &"hud.top.speed"]:
			if _registry.is_target_visible(id):
				h = maxf(h, _registry.get_target_rect(id).end.y)
	return h + 8.0 if h > 0.0 else TutorialCoachPanel.TOP_INSET


func _target_rect() -> Rect2:
	if _registry == null or _target_id == &"":
		return Rect2()
	return _registry.get_target_rect(_target_id)


func _set_target(id: StringName) -> void:
	var shown: StringName = _registry.resolve_visible(id) if _registry != null else &""
	if shown == _target_id and _highlight.has_target() == (shown != &""):
		return
	_release_a11y()
	_target_id = shown
	_last_rect = Rect2()
	if shown == &"":
		_highlight.clear()
		return
	var c: Control = _registry.get_target(shown)
	if c != null:
		_a11y_node = c
		_a11y_prev_desc = c.accessibility_description
		c.accessibility_description = _cfg.text("tutorial.ui.a11y_highlight")  # unverified with a reader


func _clear_highlight() -> void:
	_release_a11y()
	_target_id = &""
	_last_rect = Rect2()
	_highlight.clear()


func _release_a11y() -> void:
	if is_instance_valid(_a11y_node):
		_a11y_node.accessibility_description = _a11y_prev_desc
	_a11y_node = null
	_a11y_prev_desc = ""


func _pip_states(current: String) -> Array[int]:
	var out: Array[int] = []
	for id: String in _cfg.order:
		if id == current:
			out.append(2)
		elif _ctrl.state.is_done(id) or id == _done_id:
			out.append(1)
		else:
			out.append(0)
	return out


func _can_back() -> bool:
	if _done_left > 0.0:
		return false
	return _review > 0 or (_review < 0 and _history.size() >= 2)


## Resolves a copy key, then fills {name} from the step's data, then from set_text_vars().
func _t(key: String, step_id: String) -> String:
	var text: String = _cfg.text(key)
	if text.find("{") < 0:
		return text
	var out: String = text
	for ph: String in _placeholder_names(text):
		var v: Variant = _cfg.param(step_id, ph)
		if v == null:
			v = _vars.get(ph, null)
		if v is float and is_equal_approx(v, roundf(v)):
			v = int(v)  # JSON numbers load as float; show 30, not 30.0.
		if v != null:
			out = out.replace("{%s}" % ph, str(v))
	return out


static func _placeholder_names(text: String) -> Array[String]:
	var out: Array[String] = []
	var rx := RegEx.new()
	rx.compile("\\{([a-z0-9_]+)\\}")
	for m: RegExMatch in rx.search_all(text):
		out.append(m.get_string(1))
	return out


func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)


func _on_back() -> void:
	if _done_left > 0.0:
		return
	if _review < 0:
		if _history.size() >= 2:
			_review = _history.size() - 2
	elif _review > 0:
		_review -= 1
	_refresh()


func _on_next() -> void:
	if _done_left > 0.0:
		_end_done_hold()
		return
	if _review >= 0:
		_review += 1
		if _review >= _history.size() - 1:
			_review = -1
		_refresh()


func _on_skip_step() -> void:
	_ctrl.skip_step()


func _on_end_guide() -> void:
	_ctrl.end_guide()


func _on_collapsed_changed(collapsed: bool) -> void:
	if _ctrl != null:
		_ctrl.state.hidden = collapsed
	_last_vp = Vector2.ZERO
