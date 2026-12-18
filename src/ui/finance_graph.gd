class_name FinanceGraph
extends Control
## Bar graph of net per quarter, drawn in code. Colour-blind safe: blue above zero, orange
## below zero (also told apart by sign and position against the zero line), value labels on
## the left axis, "Q#" labels below. The open quarter is an outlined bar.

const POS := ThemeTokens.JEWEL_NAVY  ## jewel navy; sign and position carry the meaning too
const NEG := ThemeTokens.GRAPH_NEG
const INK := ThemeTokens.INK  ## dark ink: the graph sits on the cream report paper
const GRID := Color(0.18, 0.16, 0.14, 0.18)
const LEFT := 56.0
const BOTTOM := 18.0
const TOP := 6.0

var _nets: Array[int] = []
var _labels: PackedStringArray = PackedStringArray()
var _open_net: int = 0
var _has_open: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(0, 96)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sets the closed quarters' nets with their labels, and the quarter-to-date net (shown when `has_open`).
func set_data(nets: Array[int], labels: PackedStringArray, open_net: int, has_open: bool) -> void:
	_nets = nets
	_labels = labels
	_open_net = open_net
	_has_open = has_open
	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeBuilder.ui_font()
	var fs: int = 12
	var values: Array[int] = _nets.duplicate()
	if _has_open:
		values.append(_open_net)
	var lo: int = 0
	var hi: int = 0
	for v: int in values:
		lo = mini(lo, v)
		hi = maxi(hi, v)
	var ax: Dictionary = HudFormat.nice_axis(lo, hi)
	var a_lo: int = int(ax["lo"])
	var a_hi: int = int(ax["hi"])
	var plot := Rect2(LEFT, TOP, size.x - LEFT - 4.0, size.y - TOP - BOTTOM)
	var span: float = float(maxi(a_hi - a_lo, 1))
	var y_of := func(v: float) -> float: return plot.end.y - (v - float(a_lo)) / span * plot.size.y
	var t: int = a_lo
	while t <= a_hi:
		var y: float = y_of.call(float(t))
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), INK if t == 0 else GRID, 2.0 if t == 0 else 1.0)
		var txt: String = HudFormat.money_short(t)
		var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_RIGHT, -1, fs).x
		draw_string(font, Vector2(LEFT - 4.0 - w, y + 4.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
		t += int(ax["step"])
	var n: int = values.size()
	if n == 0:
		return
	var slot: float = plot.size.x / float(n)
	var bw: float = minf(slot * 0.7, 36.0)
	var zero_y: float = y_of.call(0.0)
	for i in range(n):
		var v: int = values[i]
		var x: float = plot.position.x + slot * (float(i) + 0.5) - bw / 2.0
		var y: float = y_of.call(float(v))
		var r := Rect2(x, minf(y, zero_y), bw, maxf(absf(zero_y - y), 1.0))
		var c: Color = POS if v >= 0 else NEG
		if _has_open and i == n - 1:
			draw_rect(r, c, false, 2.0)
		else:
			draw_rect(r, c)
		var lab: String = _labels[i] if i < _labels.size() else ("now" if _has_open and i == n - 1 else "")
		if _has_open and i == n - 1:
			lab = "now"
		var lw: float = font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(x + bw / 2.0 - lw / 2.0, size.y - 4.0), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
