class_name TouchCluster
extends VBoxContainer
## Floating touch controls: Confirm bar (Cancel, Undo, Confirm) plus Zoom +/-, Hand and Quick build toggles.
##
## Implements: design/ui/touch-controls-spec.md sections 3, 5 and 6 (batch 2 tasks 6 and 8). Presentation only:
## it emits signals and the owner (Main) routes them to BuildController / CameraRig. Every button is at least
## MIN_TARGET px square (Confirm bar buttons 56 px high), gaps are 16 px in the Confirm bar and 8 px elsewhere.
## Validity is shown by text as well as colour (Confirm is disabled and labelled with the reason).

signal cancel_pressed
signal undo_pressed
signal confirm_pressed
## +1 zoom in, -1 zoom out.
signal zoom_pressed(step: int)
signal hand_toggled(on: bool)
signal quick_build_toggled(on: bool)
## The cluster moved or its buttons were re-sorted (zoom_rects() changed); listeners relayout around them.
signal layout_changed

const MIN_TARGET: float = 48.0
const PRIMARY_HEIGHT: float = 56.0
const BAR_GAP: int = 16
const NAV_GAP: int = 8

var _info_label: Label
var _info_plate: PanelContainer
var _confirm_row: HBoxContainer
var _confirm: Button
var _hand: Button
var _quick: Button
var _buttons: Array[Button] = []
var _zoom_buttons: Array[Button] = []
var _target_px: float = MIN_TARGET


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", BAR_GAP)  # clear gap between plate, Confirm bar and nav row
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Backing plate keeps the cost / reason text readable over the world.
	_info_plate = PanelContainer.new()
	_info_plate.theme_type_variation = ThemeBuilder.HUD_PLATE
	_info_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_plate.size_flags_horizontal = Control.SIZE_SHRINK_END
	_info_plate.visible = false
	add_child(_info_plate)
	_info_label = Label.new()
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_info_label.add_theme_font_size_override("font_size", 18)
	_info_plate.add_child(_info_label)
	_confirm_row = HBoxContainer.new()
	_confirm_row.add_theme_constant_override("separation", BAR_GAP)
	_confirm_row.alignment = BoxContainer.ALIGNMENT_END
	_confirm_row.visible = false
	add_child(_confirm_row)
	_add_button(_confirm_row, "Cancel", cancel_pressed.emit, PRIMARY_HEIGHT)
	_add_button(_confirm_row, "Undo", undo_pressed.emit, PRIMARY_HEIGHT)
	_confirm = _add_button(_confirm_row, "Confirm", confirm_pressed.emit, PRIMARY_HEIGHT)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", NAV_GAP)
	nav.alignment = BoxContainer.ALIGNMENT_END
	add_child(nav)
	nav.sort_children.connect(layout_changed.emit)
	item_rect_changed.connect(layout_changed.emit)
	visibility_changed.connect(layout_changed.emit)
	_zoom_buttons.append(_add_button(nav, "Zoom +", zoom_pressed.emit.bind(1), MIN_TARGET))
	_zoom_buttons.append(_add_button(nav, "Zoom -", zoom_pressed.emit.bind(-1), MIN_TARGET))
	_hand = _add_button(nav, "Hand", func() -> void: hand_toggled.emit(_hand.button_pressed), MIN_TARGET, true)
	_quick = _add_button(nav, "Quick build", func() -> void: quick_build_toggled.emit(_quick.button_pressed), MIN_TARGET, true)


## Global rects of the Zoom +/- buttons (for layouts that must stay clear of them).
func zoom_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for b: Button in _zoom_buttons:
		out.append(b.get_global_rect())
	return out


## Shows or hides the Confirm bar. `info` is BuildController.pending_info(); `active` false hides it.
func set_pending(active: bool, info: Dictionary) -> void:
	_confirm_row.visible = active
	_info_plate.visible = active
	if not active:
		return
	var valid: bool = bool(info.get("valid", false))
	var cost: int = int(info.get("cost", 0))
	var count: int = int(info.get("count", 0))
	_confirm.disabled = not valid
	if valid:
		_confirm.text = tr("Confirm")
		var money := HudFormat.money(absi(cost))
		_info_label.text = (tr("Refund %s") if cost < 0 else tr("Cost %s")) % money
		if count > 1:
			_info_label.text += " (%d)" % count
	else:
		_confirm.text = tr("Confirm")
		_info_label.text = tr(String(info.get("reason", "")))


## Syncs the toggle buttons with the controller state (Hand resets on tool change).
func set_toggles(hand_on: bool, quick_on: bool) -> void:
	_hand.set_pressed_no_signal(hand_on)
	_quick.set_pressed_no_signal(quick_on)


## True when the Confirm bar is showing.
func is_pending_visible() -> bool:
	return _confirm_row.visible


## Confirm button enabled state (for tests and the HUD).
func is_confirm_enabled() -> bool:
	return not _confirm.disabled


func _add_button(parent: Control, label: String, on_pressed: Callable, height: float, toggle: bool = false) -> Button:
	var b := Button.new()
	b.text = tr(label)
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(_target_px, maxf(height, _target_px))
	b.set_meta(&"base_h", height)
	_buttons.append(b)
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b


## Sets the minimum virtual size of every button so it is at least `px` on screen after stretch scaling
## (LayoutMetrics.min_touch_size). Confirm-bar buttons stay at least PRIMARY_HEIGHT high.
func set_target_px(px: float) -> void:
	_target_px = maxf(px, 1.0)
	for b in _buttons:
		b.custom_minimum_size = Vector2(_target_px, maxf(float(b.get_meta(&"base_h", MIN_TARGET)), _target_px))


## Minimum button size currently applied (tests).
func target_px() -> float:
	return _target_px
