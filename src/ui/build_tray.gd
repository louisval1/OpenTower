class_name BuildTray
extends Control
## The build bar's card tray: a panel that slides up out of the category strip and back down.
##
## Implements: design/ui/topbar-buildbar-redesign.md section 3 (3.3 motion, 3.5 tab switch, 3.6 dismiss rules).
## This node is a clip window sitting directly above the strip; only `panel.position.y` is tweened (never
## size), so the panel appears to rise from the strip's top edge. The window is hidden when fully closed, so
## it neither draws nor blocks the world. Hud owns placement (`place`) and the card row (`body`).

## Open and close are 'true' target states; `settled` fires when the motion has finished.
signal open_changed(open: bool)
signal settled(open: bool)
signal hover_changed(over: bool)

const OPEN_S := 0.22  ## Slide up, ease-out cubic.
const CLOSE_S := 0.18  ## Slide down, ease-in cubic.
const MIN_REVERSE_S := 0.08  ## A reversed tween never runs shorter than this.
const FADE_S := 0.07  ## Each half of the tab-switch crossfade (70 ms out, 70 ms in).
const RESIZE_S := 0.12  ## Height ease when a tab switch changes the shelf height.
const INTERACTIVE_AT := 0.5  ## The panel takes input once it is more than half open.

## What pressing a tab does (see `tab_action`).
enum TabAction { OPEN, CLOSE, SWITCH }

## Reduce motion setting: every state change becomes instant, no tween and no crossfade.
var reduce_motion: bool = false
## The sliding panel (HUD_BAR look). Its only moving property is `position.y`.
var panel: PanelContainer
## Content host inside the panel; Hud puts the card scroll here. The crossfade fades this node.
var body: VBoxContainer

var _open: bool = false
var _height: float = 0.0
var _tween: Tween
var _fade: Tween
var _hovered: bool = false
var _last_duration: float = 0.0
var _bottom: float = 0.0  ## Parent-space y of the window's bottom edge (the strip's top).
var _panel_w: float = 0.0
var _resize: Tween


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_entered.connect(_on_enter)
	panel.mouse_exited.connect(_on_exit)
	add_child(panel)
	body = VBoxContainer.new()
	panel.add_child(body)
	set_process(false)


# --- Pure rules (unit tested) ----------------------------------------------------------------------

## Duration of a (possibly reversed) slide: the base time scaled by the distance still to travel
## (`remaining` 0..1), never under MIN_REVERSE_S. A fresh full slide (remaining 1) is exactly `base`.
static func reverse_duration(base: float, remaining: float) -> float:
	return maxf(MIN_REVERSE_S, base * clampf(remaining, 0.0, 1.0))


## Spec 3.6 tab rule. Closed: open. Open on that tab: close. Open on another tab: crossfade switch.
static func tab_action(is_open: bool, active_tab: String, pressed_tab: String) -> int:
	if not is_open:
		return TabAction.OPEN
	return TabAction.CLOSE if pressed_tab == active_tab else TabAction.SWITCH


## Spec 3.6 world rule: a tap (not a drag) on the world closes an open tray. While a facility is armed on
## desktop the click places it instead and the tray stays open (repeat building is the dominant task).
static func world_tap_closes(is_open: bool, was_drag: bool, placing: bool) -> bool:
	return is_open and not was_drag and not placing


## Spec 3.6 card rule: picking a card slides the tray down on touch (the ghost must be visible), and keeps it
## open on desktop.
static func card_pick_closes(touch: bool) -> bool:
	return touch


# --- State -----------------------------------------------------------------------------------------

## True when the tray is open or sliding open (the target state, not the current position).
func is_open() -> bool:
	return _open


## 0 (closed) to 1 (open): where the panel is right now.
func openness() -> float:
	if _height <= 0.0:
		return 1.0 if _open else 0.0
	return clampf(1.0 - panel.position.y / _height, 0.0, 1.0)


## True while the slide tween is running.
func is_animating() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


## Duration given to the most recent slide (0 when it was instant); for tests and tuning.
func last_duration() -> float:
	return _last_duration


## Smallest height the panel can have (its content's minimum).
func natural_height() -> float:
	return panel.get_combined_minimum_size().y


## Y (in the tray's own space) of the panel's visible top edge, or the window bottom when closed.
func visible_top_local() -> float:
	return panel.position.y if visible else size.y


## Positions the clip window over `rect` (parent space). The panel is `panel_w` wide (the shelf hugs few
## cards, anchored left) or the full window when `panel_w` is not positive. When the tray is open and shown,
## a height change eases over RESIZE_S (instant under Reduce motion); the bottom edge stays on the strip.
func place(rect: Rect2, panel_w: float = -1.0) -> void:
	_panel_w = minf(panel_w, rect.size.x) if panel_w > 0.0 else rect.size.x
	_bottom = rect.end.y
	position.x = rect.position.x
	size.x = rect.size.x
	if _resize != null and _resize.is_valid():
		_resize.kill()
		_resize = null
	var smooth := _open and visible and not reduce_motion and is_inside_tree() and _height > 0.0 \
			and not is_animating() and absf(rect.size.y - _height) > 0.5
	if smooth:
		_resize = create_tween()
		_resize.tween_method(_set_height, _height, rect.size.y, RESIZE_S) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_set_height(rect.size.y)
	_apply_visibility()


## Width the panel currently has (for tests and layout).
func panel_width() -> float:
	return _panel_w


func _set_height(h: float) -> void:
	_height = h
	position.y = _bottom - h
	size.y = h
	panel.size = Vector2(_panel_w, h)
	if not is_animating():
		panel.position = Vector2(0.0, 0.0 if _open else h)


## Slides the tray open (no-op when it already is, or is opening).
func open() -> void:
	set_open(true)


## Slides the tray closed (no-op when it already is, or is closing).
func close() -> void:
	set_open(false)


## Sets the target state. A change while a slide is in flight reverses it from the current position.
func set_open(on: bool) -> void:
	if on == _open:
		return
	_open = on
	var target := 0.0 if on else _height
	_kill_tween()
	if on:
		visible = true
	if reduce_motion or not is_inside_tree() or _height <= 0.0:
		_last_duration = 0.0
		panel.position.y = target
		_finish()
	else:
		var remaining := absf(target - panel.position.y) / _height
		_last_duration = reverse_duration(OPEN_S if on else CLOSE_S, remaining)
		_tween = create_tween()
		_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
		_tween.tween_property(panel, "position:y", target, _last_duration)
		_tween.finished.connect(_finish)
		set_process(true)
	open_changed.emit(on)


## Tab switch while open: fade the card row out (70 ms), run `swap` (rebuild the cards, reset scroll), fade in
## (70 ms). Instant under Reduce motion or when the tray is not open.
func crossfade(swap: Callable) -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	if reduce_motion or not _open or not is_inside_tree():
		body.modulate.a = 1.0
		swap.call()
		return
	_fade = create_tween()
	_fade.tween_property(body, "modulate:a", 0.0, FADE_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_callback(swap)
	_fade.tween_property(body, "modulate:a", 1.0, FADE_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _process(_delta: float) -> void:
	panel.mouse_filter = Control.MOUSE_FILTER_STOP if openness() > INTERACTIVE_AT else Control.MOUSE_FILTER_IGNORE
	if not is_animating():
		set_process(false)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _finish() -> void:
	_tween = null
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_visibility()
	settled.emit(_open)


func _apply_visibility() -> void:
	var shown := _open or openness() > 0.0 and is_animating()
	visible = shown
	if not shown and _hovered:  # a hidden panel never fires mouse_exited
		_hovered = false
		hover_changed.emit(false)


func _on_enter() -> void:
	if not _hovered:
		_hovered = true
		hover_changed.emit(true)


func _on_exit() -> void:
	if _hovered:
		_hovered = false
		hover_changed.emit(false)
