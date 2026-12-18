class_name FacilityInspector
extends PanelContainer
## Facility panel (ux-spec screen 5): header with icon, name and location, evaluation badge (colour plus
## shape plus word), stat tiles, rent control (embedded RentPanel), quarter money, problem row and the
## people count. Display only: Hud builds the info Dictionary from the model and sim.
##
## Rows without data are omitted, never invented (rows_for). Move, Rename and the problem action
## buttons are not built: the game has no such commands yet. Bulldoze stays a tool.
##
## Layout: docked right below the top bar on desktop, a bottom sheet on narrow or portrait screens, a
## full-height right panel on wide touch screens (panel_rect). Close button and buttons are >= 48 px.

signal closed

enum Mode { DOCKED, SHEET, SIDE }

const DOCK_W: float = 360.0
const NARROW_W: float = 720.0
const SHEET_MAX_FRACTION: float = 0.6
const GAP: float = 8.0
const MIN_TARGET: float = 48.0

## Info keys (all optional): name, location, grade (green|amber|red|grey), detail, occupancy_now,
## occupancy_max, visits_served, visits_total, stress (0..100), service (0..1), upkeep, income, util_power, util_water, plant_load (utility rows, text), problem, people.
const ROW_ORDER: Array[String] = ["occupancy", "visits", "stress", "service", "upkeep", "income", "power", "water", "plant_load", "problem", "people"]
const GRADE_WORDS := {"green": "Healthy", "amber": "Warning", "red": "Failing", "grey": "Not evaluated yet"}

var _icon: TextureRect
var _title: Label
var _where: Label
var _close: Button
var _shape: GradeShape
var _grade_label: Label
var _detail: Label
var _rows: Dictionary = {}  ## row id -> {box, value, bar}
var _stats_box: VBoxContainer
var _money_box: VBoxContainer
var _problem_box: PanelContainer
var _people_box: PanelContainer
var _rent_slot: VBoxContainer
var _util_box: VBoxContainer  ## Power/Water/plant-load rows (utilities)
var _scroll: ScrollContainer
var _body: VBoxContainer
var _target_px: float = MIN_TARGET
var _opened_ms: int = 0  ## Ticks when the panel last became visible (or restart_view_timer was called).
var _was_shown: bool = false
var _last_view_s: float = 0.0  ## Seconds the panel was visible the last time it was hidden.

## Test seam: returns the current time in milliseconds. Defaults to Time.get_ticks_msec.
var time_source: Callable = Callable()


## Pure: which rows to show for an info Dictionary, in ROW_ORDER. Each row is {id, label, value, fraction}
## where fraction is 0..1 for a bar or -1 for none. A key that is absent (or zero where zero means
## "nothing to show") omits its row.
static func rows_for(info: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cap: int = int(info.get("occupancy_max", 0))
	if info.has("occupancy_now") and cap > 0:
		var now: int = int(info["occupancy_now"])
		out.append({"id": "occupancy", "label": "Occupancy", "value": "%d / %d" % [now, cap],
				"fraction": clampf(float(now) / float(cap), 0.0, 1.0)})
	var total: int = int(info.get("visits_total", 0))
	if info.has("visits_served") and total > 0:
		var served: int = int(info["visits_served"])
		out.append({"id": "visits", "label": "Visits served", "value": "%d / %d" % [served, total],
				"fraction": clampf(float(served) / float(total), 0.0, 1.0)})
	if info.has("stress"):
		var s: float = clampf(float(info["stress"]), 0.0, 100.0)
		out.append({"id": "stress", "label": "Avg. stress", "value": "%d" % roundi(s), "fraction": s / 100.0})
	if info.has("service"):
		var v: float = clampf(float(info["service"]), 0.0, 1.0)
		out.append({"id": "service", "label": "Service", "value": "%d%%" % roundi(v * 100.0), "fraction": v})
	if int(info.get("upkeep", 0)) > 0:
		out.append({"id": "upkeep", "label": "Upkeep", "value": "-%s / q" % HudFormat.money(int(info["upkeep"])),
				"fraction": -1.0})
	if int(info.get("income", 0)) > 0:
		out.append({"id": "income", "label": "Rent income", "value": "+%s / q" % HudFormat.money(int(info["income"])),
				"fraction": -1.0})
	for u: String in ["power", "water"]:
		if str(info.get("util_" + u, "")) != "":
			out.append({"id": u, "label": "util.row." + u, "value": str(info["util_" + u]), "fraction": -1.0})
	if str(info.get("plant_load", "")) != "":
		out.append({"id": "plant_load", "label": "util.row.load", "value": str(info["plant_load"]), "fraction": -1.0})
	if str(info.get("problem", "")) != "":
		out.append({"id": "problem", "label": "Problems and advice", "value": str(info["problem"]), "fraction": -1.0})
	if int(info.get("people", 0)) > 0:
		out.append({"id": "people", "label": "People inside", "value": "%d" % int(info["people"]), "fraction": -1.0})
	return out


## Pure: layout mode for a viewport. Narrow (< 720 px wide) or portrait screens get a bottom sheet;
## wide touch screens a full-height right panel; everything else the desktop dock.
static func layout_mode(viewport: Vector2, touch: bool) -> Mode:
	if viewport.x < NARROW_W or viewport.y > viewport.x:
		return Mode.SHEET
	return Mode.SIDE if touch else Mode.DOCKED


## Pure: panel rect. `insets` is LayoutMetrics.compute's insets dictionary, `top_y` the bottom edge of the
## top bar, `bottom_reserve` the height of whatever sits at the bottom (build bar, touch cluster) that the
## panel must not cover, `want_h` the content height. DOCKED hugs the content, SHEET is at most 60% of the
## free height, SIDE fills the free height. Always inside the safe area.
static func panel_rect(viewport: Vector2, insets: Dictionary, top_y: float, bottom_reserve: float,
		want_h: float, touch: bool, left_reserve: float = 0.0, right_reserve: float = 0.0) -> Rect2:
	var left: float = float(insets["left"]) + left_reserve
	var right: float = viewport.x - float(insets["right"]) - right_reserve
	var free_top: float = top_y + GAP
	var free_bottom: float = viewport.y - float(insets["bottom"]) - bottom_reserve
	var free_h: float = maxf(0.0, free_bottom - free_top)
	match layout_mode(viewport, touch):
		Mode.SHEET:
			var h := minf(want_h, free_h * SHEET_MAX_FRACTION)
			return Rect2(left, free_bottom - h, right - left, h)
		Mode.SIDE:
			var w := minf(DOCK_W, right - left)
			return Rect2(right - w, free_top, w, free_h)
	var dw := minf(DOCK_W, right - left)
	return Rect2(right - dw, free_top, dw, minf(want_h, free_h))


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	visibility_changed.connect(_on_visibility_changed)
	theme_type_variation = ThemeBuilder.HUD_WINDOW
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	col.add_child(_build_header())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	_scroll.add_child(_body)
	_build_badge()
	_stats_box = _paper_section(null)
	for id: String in ["occupancy", "visits", "stress", "service"]:
		_add_stat_row(id)
	_rent_slot = VBoxContainer.new()
	_body.add_child(_rent_slot)
	_money_box = _paper_section(null)
	for id: String in ["upkeep", "income"]:
		_add_stat_row(id, _money_box)
	_util_box = _paper_section(null)
	for id: String in ["power", "water", "plant_load"]:
		_add_stat_row(id, _util_box)
	_problem_box = PanelContainer.new()
	_problem_box.theme_type_variation = ThemeBuilder.HUD_PAPER
	_body.add_child(_problem_box)
	var pv := VBoxContainer.new()
	_problem_box.add_child(pv)
	var ph := _paper_label(tr("Problems and advice"), true)
	pv.add_child(ph)
	var pt := _paper_label("", false)
	pt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(pt)
	_rows["problem"] = {"box": _problem_box, "value": pt}
	_body.move_child(_problem_box, 1)  # right under the badge: the actionable row must not scroll away
	_people_box = PanelContainer.new()
	_people_box.theme_type_variation = ThemeBuilder.HUD_PAPER
	_body.add_child(_people_box)
	var pr := HBoxContainer.new()
	_people_box.add_child(pr)
	var pl := _paper_label(tr("People inside"), true)
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr.add_child(pl)
	var pv2 := _paper_label("", false)
	pr.add_child(pv2)
	_rows["people"] = {"box": _people_box, "value": pv2}


## Close and action buttons render at least `px` on screen (Hud passes its stretch-corrected size).
func set_target_px(px: float) -> void:
	_target_px = maxf(px, MIN_TARGET)
	_close.custom_minimum_size = Vector2(_target_px, _target_px)


## Moves the embedded RentPanel into the inspector's rent slot (it keeps its own show/hide logic).
func embed_rent_panel(panel: Control) -> void:
	if panel.get_parent() != null:
		panel.get_parent().remove_child(panel)
	_rent_slot.add_child(panel)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Content height the panel wants (header plus body plus margins), for panel_rect().
func desired_height() -> float:
	return get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y + _body.get_combined_minimum_size().y


## Updates every widget from an info Dictionary and shows the panel.
func show_info(info: Dictionary, icon: Texture2D = null) -> void:
	_title.text = str(info.get("name", ""))
	_where.text = str(info.get("location", ""))
	_icon.texture = icon
	_icon.visible = icon != null
	var grade: String = str(info.get("grade", "grey"))
	_shape.grade = grade
	_shape.queue_redraw()
	_grade_label.text = tr(GRADE_WORDS.get(grade, "Not evaluated yet"))
	_detail.text = str(info.get("detail", ""))
	_detail.visible = _detail.text != ""
	for k: String in _rows:
		(_rows[k]["box"] as Control).visible = false
	for r: Dictionary in rows_for(info):
		var w: Dictionary = _rows[r["id"]]
		(w["box"] as Control).visible = true
		(w["value"] as Label).text = str(r["value"]) if r["id"] != "problem" else tr(str(r["value"]))
		if w.has("bar"):
			(w["bar"] as ProgressBar).value = float(r["fraction"]) * 100.0
	_stats_box.get_parent().visible = _any_visible(["occupancy", "visits", "stress", "service"])
	_money_box.get_parent().visible = _any_visible(["upkeep", "income"])
	_util_box.get_parent().visible = _any_visible(["power", "water", "plant_load"])
	visible = true


## Seconds the panel has been visible (real time, not game time): running while visible, the final
## value of the last viewing once hidden. Read by Hud to report `facility_panel_viewed`.
func visible_seconds() -> float:
	if visible:
		return maxf(float(_now_ms() - _opened_ms) / 1000.0, 0.0)
	return _last_view_s


## Restarts the visible-time stopwatch (the panel switched to another facility without hiding).
func restart_view_timer() -> void:
	_opened_ms = _now_ms()


func _now_ms() -> int:
	return int(time_source.call()) if time_source.is_valid() else Time.get_ticks_msec()


func _on_visibility_changed() -> void:
	if visible == _was_shown:
		return  # an ancestor toggled; the panel's own flag did not change
	_was_shown = visible
	if visible:
		_opened_ms = _now_ms()
	else:
		_last_view_s = maxf(float(_now_ms() - _opened_ms) / 1000.0, 0.0)


## Hides the panel and reports it through `closed`.
func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _any_visible(ids: Array) -> bool:
	for id: String in ids:
		if (_rows[id]["box"] as Control).visible:
			return true
	return false


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(48.0, 48.0)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.visible = false
	row.add_child(_icon)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names)
	_title = Label.new()
	_title.theme_type_variation = ThemeBuilder.HUD_PANEL_TITLE
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(_title)
	_where = Label.new()
	_where.theme_type_variation = ThemeBuilder.HUD_CAPTION
	names.add_child(_where)
	_close = Button.new()
	_close.text = "X"
	_close.tooltip_text = tr("Close")
	_close.theme_type_variation = ThemeBuilder.HUD_ICON_BUTTON
	_close.custom_minimum_size = Vector2(MIN_TARGET, MIN_TARGET)
	_close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_close.focus_mode = Control.FOCUS_ALL
	_close.pressed.connect(close)
	row.add_child(_close)
	return row


func _build_badge() -> void:
	var box := PanelContainer.new()
	box.theme_type_variation = ThemeBuilder.HUD_PAPER
	_body.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var left := HBoxContainer.new()  # shape beside its word, so the badge reads as one line
	left.add_theme_constant_override("separation", 10)
	left.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_child(left)
	_shape = GradeShape.new()
	_shape.custom_minimum_size = Vector2(40.0, 40.0)
	_shape.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.add_child(_shape)
	_grade_label = _paper_label("", true)
	_grade_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.add_child(_grade_label)
	_detail = _paper_label("", false)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size.x = 120.0
	row.add_child(_detail)


func _paper_section(_unused: Variant) -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = ThemeBuilder.HUD_PAPER
	_body.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return v


func _add_stat_row(id: String, parent: VBoxContainer = null) -> void:
	var host: VBoxContainer = parent if parent != null else _stats_box
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	host.add_child(row)
	var name_l := _paper_label(tr(str(_label_of(id))), true)
	name_l.custom_minimum_size.x = 96.0
	row.add_child(name_l)
	var w := {"box": row}
	if id in ["occupancy", "visits", "stress", "service"]:
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.custom_minimum_size = Vector2(60.0, 14.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background", _bar_box(ThemeTokens.CHARCOAL_LO))
		bar.add_theme_stylebox_override("fill", _bar_box(ThemeTokens.JEWEL_TEAL))
		row.add_child(bar)
		w["bar"] = bar
	else:
		row.add_child(Control.new())
		(row.get_child(row.get_child_count() - 1) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val := _paper_label("", true)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.custom_minimum_size.x = 72.0
	row.add_child(val)
	w["value"] = val
	_rows[id] = w


static func _label_of(id: String) -> String:
	return {"occupancy": "Occupancy", "visits": "Visits served", "stress": "Avg. stress", "service": "Service",
			"upkeep": "Upkeep", "income": "Rent income", "power": "util.row.power", "water": "util.row.water",
			"plant_load": "util.row.load"}.get(id, id) as String


static func _bar_box(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(4)
	return s


func _paper_label(text: String, strong: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = ThemeBuilder.HUD_PAPER_HEAD_SMALL if strong else ThemeBuilder.HUD_PAPER_LABEL
	return l


## Evaluation badge glyph: colour plus shape so it never relies on colour alone
## (green circle, amber triangle, red square, grey ring).
class GradeShape extends Control:
	var grade: String = "grey"

	func _draw() -> void:
		var c := size / 2.0
		var r: float = minf(size.x, size.y) * 0.42
		var col: Color = {"green": ThemeTokens.JEWEL_GREEN, "amber": ThemeTokens.SIGNAL_AMBER,
				"red": ThemeTokens.ALERT_RED}.get(grade, Color("#8A8478")) as Color
		match grade:
			"green":
				draw_circle(c, r, col)
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.5, 0), c + Vector2(-r * 0.1, r * 0.4),
						c + Vector2(r * 0.5, -r * 0.35)]), Color.WHITE, 3.0)
			"amber":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.8),
						c + Vector2(-r, r * 0.8)]), col)
				draw_line(c + Vector2(0, -r * 0.3), c + Vector2(0, r * 0.25), ThemeTokens.INK, 3.0)
			"red":
				draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), col)
				draw_line(c + Vector2(-r * 0.4, -r * 0.4), c + Vector2(r * 0.4, r * 0.4), Color.WHITE, 3.0)
				draw_line(c + Vector2(r * 0.4, -r * 0.4), c + Vector2(-r * 0.4, r * 0.4), Color.WHITE, 3.0)
			_:
				draw_arc(c, r, 0.0, TAU, 24, col, 3.0)
