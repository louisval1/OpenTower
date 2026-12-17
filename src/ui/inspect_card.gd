class_name InspectCard
extends PanelContainer
## Detail card opened by long-press on the world (replaces tooltip-only info on touch).
##
## Implements: design/ui/touch-controls-spec.md section 5 (detail cards) and section 8 task 7.
## Holds a title and body lines; closes with a visible 48 px button.

signal closed

var _title: Label
var _body: Label
var _close_button: Button


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	custom_minimum_size = Vector2(280.0, 0.0)
	var col := VBoxContainer.new()
	add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var x := Button.new()
	x.text = "X"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(48.0, 48.0)
	x.pressed.connect(close)
	_close_button = x
	head.add_child(x)
	_body = Label.new()
	_body.custom_minimum_size.x = 200.0
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_body)


## Close button minimum size so it renders at least 48 px on screen after stretch scaling.
func set_target_px(px: float) -> void:
	_close_button.custom_minimum_size = Vector2(px, px)


## Fits the card to its content inside `max_size` (width fixed to `width`); returns the final size.
func fit(width: float, max_height: float) -> Vector2:
	size = Vector2(width, 0.0)  # container grows to the minimum height of the wrapped text
	var h := minf(get_combined_minimum_size().y, max_height)
	size = Vector2(width, h)
	return size


## Shows the card with a title and body lines.
func show_card(title: String, lines: PackedStringArray) -> void:
	_title.text = title
	_body.text = "\n".join(lines)
	visible = true


## Hides the card.
func close() -> void:
	if visible:
		visible = false
		closed.emit()


## Current body text (tests).
func body_text() -> String:
	return _body.text
