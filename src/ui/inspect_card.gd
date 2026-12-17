class_name InspectCard
extends PanelContainer
## Detail card opened by long-press on the world (replaces tooltip-only info on touch).
##
## Implements: design/ui/touch-controls-spec.md section 5 (detail cards) and section 8 task 7.
## Holds a title and body lines; closes with a visible 48 px button.

signal closed

var _title: Label
var _body: Label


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
	head.add_child(x)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_body)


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
