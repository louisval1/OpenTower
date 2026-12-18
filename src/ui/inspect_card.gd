class_name InspectCard
extends PanelContainer
## Inspect pop-up card (owner request: clicking a room with the Inspect tool says who is there, for how
## long, how happy they are and what they complain about). A small window docked at the top right,
## below the top bar. Display only: Hud builds the sim info (Simulation.inspect_info) and the facility
## facts and hands them to show_info(); the pure formatting lives in view_model() so it can be tested.
##
## States: vacant (name only), unrated (no happiness yet), rated with complaints, rated without
## complaints ("No complaints"). Close button and Details button are >= 48 px on screen.

signal closed
## The player wants the full facility panel (rent control and more) for the shown room.
signal details_requested

const CARD_W: float = 320.0
const MIN_W: float = 260.0
const GAP: float = 8.0
const MIN_TARGET: float = 48.0
const FACT_IDS: Array[String] = ["occupancy", "stress", "upkeep", "income", "power", "water", "plant_load", "problem"]

var _title: Label
var _where: Label
var _close: Button
var _details: Button
var _vacant: Label
var _vacant_box: PanelContainer
var _people_box: VBoxContainer
var _occupant: Label
var _count: Label
var _since: Label
var _happy_box: PanelContainer
var _shape: FacilityInspector.GradeShape
var _happy_label: Label
var _happy_bar: ProgressBar
var _complaints_head: Label
var _complaints_box: VBoxContainer
var _facts_box: VBoxContainer
var _scroll: ScrollContainer
var _body: VBoxContainer
var _last_complaints: Array = []
var _last_facts: Array = []
var _target_px: float = MIN_TARGET


## Pure: everything the card shows, from the sim's inspect info and the facility facts.
## `extra` keys (optional): location (String), rows (Array of {id, label, value} from FacilityInspector.rows_for).
## Result keys: title, location, vacant (bool), vacant_text, occupant_line, count_line, tenancy_line,
## grade (green|amber|red|grey), rated (bool), happiness (0..100 or -1), happiness_line,
## complaints (Array of {headline, want_line}), complaints_heading, complaints_empty (String, "" when the
## list is not empty or the room is not rated), facts (Array of {label, value}).
static func view_model(info: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var grade: String = str(info.get("grade", "grey"))
	var happiness: int = int(info.get("happiness", -1))
	var rated: bool = grade != "grey" and happiness >= 0
	var occupied: bool = bool(info.get("occupied", true))
	var name_text: String = str(info.get("occupant_name", ""))
	var label_text: String = str(info.get("occupant_label", ""))
	var occupant_line: String = ""
	if occupied and name_text != "":
		occupant_line = _fmt("%s: %s", [label_text if label_text != "" else _t("Tenant"), name_text])
	var count_line: String = ""
	if occupied and name_text != "" and str(info.get("count_noun", "")) != "":
		count_line = "%d %s" % [int(info.get("count", 0)), str(info["count_noun"])]
	var tenancy_text: String = str(info.get("tenancy_text", ""))
	var tenancy_line: String = ""
	if occupied and name_text != "" and tenancy_text != "":
		tenancy_line = tenancy_text if int(info.get("tenancy_days", -1)) == 0 else _fmt("Here for %s", [tenancy_text])
	var happiness_word: String = str(info.get("happiness_label", ""))
	var happiness_line: String = _t("Not rated yet")
	if rated:
		happiness_line = "%s (%d/100)" % [happiness_word, happiness]
	var complaints: Array[Dictionary] = []
	for c: Variant in info.get("complaints", []) as Array:
		var cd: Dictionary = c as Dictionary
		complaints.append({"headline": str(cd.get("headline", "")),
				"want_line": _fmt("Wants: %s", [str(cd.get("want", ""))])})
	var facts: Array[Dictionary] = []
	for r: Variant in extra.get("rows", []) as Array:
		var rd: Dictionary = r as Dictionary
		if str(rd.get("id", "")) in FACT_IDS:
			facts.append({"label": _t(str(rd.get("label", ""))), "value": str(rd.get("value", ""))})
	return {
		"title": str(info.get("facility_name", "")), "location": str(extra.get("location", "")),
		"vacant": not occupied, "vacant_text": _t("Vacant - nobody lives or works here right now"),
		"occupant_line": occupant_line, "count_line": count_line, "tenancy_line": tenancy_line,
		"grade": grade, "rated": rated, "happiness": happiness if rated else -1, "happiness_line": happiness_line,
		"complaints": complaints, "complaints_heading": _t("Complaints"),
		"complaints_empty": _t("No complaints") if rated and complaints.is_empty() else "",
		"facts": facts,
	}


## Pure: card rect at the top right. `top_y` is the bottom edge of the top bar, `right_reserve` the width
## the floor ruler takes from the right safe edge, `bottom_reserve` what sits at the bottom (build bar).
## The card never leaves the safe area and hugs its content up to the free height.
static func card_rect(viewport: Vector2, insets: Dictionary, top_y: float, bottom_reserve: float,
		want_h: float, right_reserve: float = 0.0, blocked: Array[Rect2] = []) -> Rect2:
	var left: float = float(insets["left"])
	var right: float = viewport.x - float(insets["right"]) - right_reserve
	var avail_w: float = maxf(0.0, right - left)
	var w: float = minf(avail_w, clampf(viewport.x * 0.3, MIN_W, CARD_W))
	var y: float = top_y + GAP
	var free_h: float = maxf(0.0, viewport.y - float(insets["bottom"]) - bottom_reserve - y)
	# Floating controls (touch zoom buttons) below the card's top edge cap its height so they never overlap;
	# the card body scrolls. `blocked` holds real rects in the same coordinate space as `viewport`.
	var x := right - w
	for b: Rect2 in blocked:
		if b.size.x > 0.0 and b.end.x > x and b.position.x < x + w and b.end.y > y and b.position.y > y:
			free_h = minf(free_h, maxf(0.0, b.position.y - GAP - y))
	return Rect2(x, y, w, minf(want_h, free_h))


## Pure: colour (on the charcoal or paper card) for a grade word.
static func grade_color(grade: String) -> Color:
	match grade:
		"green":
			return ThemeTokens.JEWEL_GREEN
		"amber":
			return ThemeTokens.SIGNAL_AMBER
		"red":
			return ThemeTokens.ALERT_RED
	return Color("#8A8478")


static func _t(s: String) -> String:
	return TranslationServer.translate(s)


static func _fmt(template: String, args: Array) -> String:
	return TranslationServer.translate(template) % args


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	_build_body()
	_details = Button.new()
	_details.text = tr("Details")
	_details.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_details.custom_minimum_size = Vector2(0.0, MIN_TARGET)
	_details.tooltip_text = tr("Open the full room panel (rent and more)")
	_details.pressed.connect(func() -> void: details_requested.emit())
	col.add_child(_details)


## Close and Details render at least `px` on screen (Hud passes its stretch-corrected size).
func set_target_px(px: float) -> void:
	_target_px = maxf(px, MIN_TARGET)
	_close.custom_minimum_size = Vector2(_target_px, _target_px)
	_details.custom_minimum_size.y = _target_px


## Content height the card wants (header plus body plus Details), for card_rect().
func desired_height() -> float:
	return get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y + _body.get_combined_minimum_size().y


## Updates every widget from view_model() output and shows the card.
func show_info(vm: Dictionary) -> void:
	_title.text = str(vm["title"])
	_where.text = str(vm["location"])
	_where.visible = _where.text != ""
	var vacant: bool = bool(vm["vacant"])
	_vacant.text = str(vm["vacant_text"])
	_vacant.visible = vacant
	_vacant_box.visible = vacant
	# Hide the paper PanelContainer (the VBox's parent) too, or an empty slim card remains.
	_people_box.get_parent().visible = not vacant and (str(vm["occupant_line"]) != "" or str(vm["count_line"]) != "")
	_people_box.visible = _people_box.get_parent().visible
	_occupant.text = str(vm["occupant_line"])
	_occupant.visible = _occupant.text != ""
	_count.text = str(vm["count_line"])
	_count.visible = _count.text != ""
	_since.text = str(vm["tenancy_line"])
	_since.visible = _since.text != ""
	var grade: String = str(vm["grade"])
	_happy_box.visible = not vacant
	_shape.grade = grade
	_shape.queue_redraw()
	_happy_label.text = str(vm["happiness_line"])
	var happiness: int = int(vm["happiness"])
	_happy_bar.visible = happiness >= 0
	_happy_bar.value = float(maxi(happiness, 0))
	(_happy_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = grade_color(grade)
	var complaints: Array = vm["complaints"] as Array
	var empty_text: String = str(vm["complaints_empty"])
	_complaints_head.visible = not vacant and (not complaints.is_empty() or empty_text != "")
	_complaints_head.text = str(vm["complaints_heading"])
	var signature: Array = [complaints.duplicate(true), empty_text]
	if signature != _last_complaints:
		_last_complaints = signature
		_rebuild_complaints(complaints, empty_text)
	_complaints_box.visible = _complaints_head.visible
	_complaints_head.get_parent().get_parent().visible = _complaints_head.visible
	var facts: Array = vm["facts"] as Array
	if facts != _last_facts:
		_last_facts = facts.duplicate(true)
		_rebuild_facts(facts)
	_facts_box.get_parent().visible = not facts.is_empty()
	visible = true


## Hides the card and reports it through `closed`.
func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _rebuild_complaints(complaints: Array, empty_text: String) -> void:
	for ch: Node in _complaints_box.get_children():
		_complaints_box.remove_child(ch)
		ch.queue_free()
	if complaints.is_empty() and empty_text != "":
		var ok := _label(empty_text, HUD_GOOD)
		_complaints_box.add_child(ok)
		return
	for c: Variant in complaints:
		var cd: Dictionary = c as Dictionary
		var head := _label(str(cd["headline"]), HUD_HEAD)
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_complaints_box.add_child(head)
		var want := _label(str(cd["want_line"]), HUD_BODY)
		want.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_complaints_box.add_child(want)


func _rebuild_facts(facts: Array) -> void:
	for ch: Node in _facts_box.get_children():
		_facts_box.remove_child(ch)
		ch.queue_free()
	for f: Variant in facts:
		var fd: Dictionary = f as Dictionary
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var k := _label(str(fd["label"]), HUD_HEAD)
		k.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		row.add_child(k)
		var v := _label(str(fd["value"]), HUD_BODY)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(v)
		_facts_box.add_child(row)


const HUD_HEAD := 0
const HUD_BODY := 1
const HUD_GOOD := 2


func _label(text: String, kind: int) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = ThemeBuilder.HUD_PAPER_HEAD_SMALL if kind != HUD_BODY else ThemeBuilder.HUD_PAPER_LABEL
	if kind == HUD_GOOD:
		l.add_theme_color_override("font_color", Color("#2A7448"))
	return l


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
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


func _paper_section() -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = ThemeBuilder.HUD_PAPER
	_body.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return v


func _build_body() -> void:
	var vac_box := _paper_section()
	_vacant_box = vac_box.get_parent() as PanelContainer
	_vacant = _label("", HUD_BODY)
	_vacant.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vac_box.add_child(_vacant)
	_people_box = _paper_section()
	_occupant = _label("", HUD_HEAD)
	_occupant.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_people_box.add_child(_occupant)
	_count = _label("", HUD_BODY)
	_people_box.add_child(_count)
	_since = _label("", HUD_BODY)
	_people_box.add_child(_since)
	# Happiness: shape plus word plus bar, so it never relies on colour alone.
	var hv := _paper_section()
	_happy_box = hv.get_parent() as PanelContainer
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	hv.add_child(hrow)
	_shape = FacilityInspector.GradeShape.new()
	_shape.custom_minimum_size = Vector2(32.0, 32.0)
	_shape.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hrow.add_child(_shape)
	var hcol := VBoxContainer.new()
	hcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(hcol)
	var hcap := _label(tr("Happiness"), HUD_BODY)
	hcol.add_child(hcap)
	_happy_label = _label("", HUD_HEAD)
	hcol.add_child(_happy_label)
	_happy_bar = ProgressBar.new()
	_happy_bar.show_percentage = false
	_happy_bar.min_value = 0.0
	_happy_bar.max_value = 100.0
	_happy_bar.custom_minimum_size = Vector2(60.0, 12.0)
	_happy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_happy_bar.add_theme_stylebox_override("background", FacilityInspector._bar_box(ThemeTokens.CHARCOAL_LO))
	_happy_bar.add_theme_stylebox_override("fill", FacilityInspector._bar_box(ThemeTokens.JEWEL_GREEN))
	hv.add_child(_happy_bar)
	var cbox := _paper_section()
	_complaints_head = _label("", HUD_HEAD)
	cbox.add_child(_complaints_head)
	_complaints_box = VBoxContainer.new()
	_complaints_box.add_theme_constant_override("separation", 2)
	cbox.add_child(_complaints_box)
	var fv := _paper_section()
	_facts_box = fv
