class_name InputModeService
extends RefCounted
## Detects Touch vs Mouse input mode from the last real input event.
##
## Implements: design/ui/touch-controls-spec.md section 1 (principle 4) and section 8 task 1.
## Emulated mouse events (device == DEVICE_ID_EMULATION, produced by emulate_mouse_from_touch)
## never select Mouse mode. A settings override can force either mode.

enum Mode { MOUSE, TOUCH }
enum Override { AUTO, MOUSE, TOUCH }

## Emitted when the effective mode changes. `mode` is a Mode value.
signal input_mode_changed(mode: int)

var _detected: int = Mode.MOUSE
var _override: int = Override.AUTO


## True when the device is touch-first at boot: a touchscreen, or a web browser reporting touch
## (`ontouchstart` in window or `navigator.maxTouchPoints > 0`). Starting in Touch mode avoids the HUD
## re-laying out under the very first tap.
static func platform_prefers_touch() -> bool:
	if DisplayServer.is_touchscreen_available():
		return true
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var r: Variant = JavaScriptBridge.eval("('ontouchstart' in window) || (navigator.maxTouchPoints > 0)", true)
		return r == true
	return false


## Starts in Touch (true) or Mouse (false) before any event arrives. Does not emit.
func set_initial_touch(touch: bool) -> void:
	_detected = Mode.TOUCH if touch else Mode.MOUSE


## True for mouse events synthesised from touch (the world must ignore them).
static func is_emulated_mouse(event: InputEvent) -> bool:
	return (event is InputEventMouse) and event.device == InputEvent.DEVICE_ID_EMULATION


## Effective mode (override wins over detection).
func get_mode() -> int:
	match _override:
		Override.MOUSE:
			return Mode.MOUSE
		Override.TOUCH:
			return Mode.TOUCH
	return _detected


## True when the effective mode is Touch.
func is_touch() -> bool:
	return get_mode() == Mode.TOUCH


## Forces a mode or returns to auto-detection (`o` is an Override value).
func set_override(o: int) -> void:
	var before := get_mode()
	_override = o
	if get_mode() != before:
		input_mode_changed.emit(get_mode())


## Feeds a raw event; touch events select Touch, real mouse motion or keys select Mouse.
func notify_event(event: InputEvent) -> void:
	var detected := -1
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		detected = Mode.TOUCH
	elif event is InputEventKey:
		detected = Mode.MOUSE
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		if not is_emulated_mouse(event):
			detected = Mode.MOUSE
	if detected < 0 or detected == _detected:
		return
	var before := get_mode()
	_detected = detected
	if get_mode() != before:
		input_mode_changed.emit(get_mode())
