class_name BuildCard
extends Button
## One card of the HUD build bar (design/ui/ux-spec.md 4.3, ui-glossy3d-alignment.md 4 and 6).
## A Button (so Hud targets, toggle state and signals keep working) that draws itself: number
## badge, art thumbnail, name, price chip. Every state carries a non-colour cue:
##   selected     raised, thick brass rim, amber ring, "PLACING" tag
##   locked       padlock disc, diagonal hatch, "Tier N" reason chip (card is disabled for placing)
##   unaffordable striped red chip with a warning triangle and "SHORT $X", struck price; selectable
## The state mapping and the tooltip text are pure statics so they test without a scene.

## Minimum touch/click target in px for every build-bar control (Tsuda: tablet and PC).
const MIN_HIT := 48.0
const CARD_W := 140.0
const CARD_H := 126.0
const INFO_HIT := Vector2(48.0, 48.0)  ## The (i) button hit rect; the drawn disc is smaller.
const HOVER_DELAY_S := 0.3  ## Mouse hover time before the detail popup opens.
const LONG_PRESS_MOVE_PX := 12.0  ## Finger drift that cancels a long-press (a scroll drag).
const HOLD_MAX_STEP_S := 0.05  ## Per-frame cap on the long-press clock (stall tolerance).
const TAG_ROOM := 12.0
const TILE_H := 60.0
const LIP := 3.0
const BRONZE := Color("#6E5A3A")
const PLATE_LOCKED := Color("#343746")
const CHIP_DARK := Color("#2B303B")
const SHORT_FILL := Color("#B03A36")
const SHORT_STRIPE := Color("#8E2D2A")

## Emitted when the card wants the detail popup: mode is a CardDetailPopup.Mode value.
signal detail_requested(card: BuildCard, mode: int)
## Emitted when a hover popup for this card should close (pointer left, or the card was pressed).
signal detail_hide_requested(card: BuildCard)

var def: FacilityDef
var number: int = 0  ## 1-based position in the tab; shown on the badge.
## False hides the number badge (touch mode: there is no number-key shortcut to hint at).
var touch_mode: bool = false  ## Touch has no hover: emulated-mouse hover must never open the popup.
var show_number: bool = true:
	set(v):
		if show_number != v:
			show_number = v
			queue_redraw()
## True for a `below` facility offered while the pointer floor is above ground: the card is disabled and its chip reads
## BASEMENT_ONLY_TEXT instead of vanishing (QA round 6).
var basement_only: bool = false
const BASEMENT_ONLY_TEXT := "Basement only"
const BASEMENT_ONLY_TIP := "Plants must be built below ground. Select a basement floor."
var state: Dictionary = {"locked": false, "unaffordable": false, "short_amount": 0, "reason": "", "is_new": false}
var tab_name: String = ""
var refund: int = 0
var hud_theme: Theme  ## Theme for the custom tooltip (a tooltip window does not inherit the card's).
var _icon_normal: Texture2D
var _icon_hover: Texture2D
var _icon_disabled: Texture2D
var _hold_s: float = 0.0  ## Stall-clamped seconds the pointer has been held; < 0 when not holding.
var _hover_timer: Timer
var _info: Button
var _press_pos: Vector2 = Vector2.ZERO
var _suppress_press: bool = false


## Resolves what a card must show for the current funds and tower tier. Pure.
## Returns {locked, unaffordable, short_amount, reason, is_new}. A locked card is
## never "unaffordable" (the tier reason is the one to show); an unaffordable card stays selectable.
static func resolve_state(funds: int, tier: int, item: FacilityDef) -> Dictionary:
	var locked := item.tier > tier
	var short := 0
	if not locked and funds < item.cost:
		short = item.cost - funds
	return {
		"locked": locked,
		"unaffordable": short > 0,
		"short_amount": short,
		"reason": HudFormat.tier_badge(item.tier) if locked else "",
		"is_new": not locked and is_new(item, tier),
	}


## Pure: text inside the SHORT chip. Exact below $1,000; above that rounded UP to whole thousands
## ("SHORT $21K") so the chip fits a 140 px card without understating the gap. Full amount is in
## the footer and the popup.
static func short_chip_text(amount: int) -> String:
	var shown := HudFormat.money(amount) if amount < 1000 else "$%dK" % int(ceil(float(amount) / 1000.0))
	return "%s %s" % [TranslationServer.translate("SHORT"), shown]


## Pure: whether a card carries the NEW tag. Stub rule (no per-player "seen" data exists yet): an
## item is NEW while the tower sits at the tier that unlocked it, and only past the starting tier
## (tier 1 is the opening set, nothing there is "new"). Driven by catalog `tier`, no extra flag.
## When a seen-items save field lands, replace the body; callers and tests keep this signature.
static func is_new(item: FacilityDef, tier: int) -> bool:
	return item.tier > 1 and item.tier == tier


## Pure: every control the build bar sizes, as {name: Vector2} minimum sizes, for the hit-target
## test. Cards and tabs must be at least MIN_HIT high (and the (i) hit rect MIN_HIT square).
static func bar_min_sizes() -> Dictionary:
	return {
		"card": Vector2(CARD_W, CARD_H),
		"tab": Vector2(BuildTab.MIN_TAB_W, BuildTab.TAB_H),
		"info": INFO_HIT,
	}


## Price chip text: "$18,000", with "/cell" for structures and "/floor" for shafts.
static func price_text(item: FacilityDef) -> String:
	var t := HudFormat.money(item.cost)
	if item.is_structure():
		t += TranslationServer.translate("/cell")
	elif item.is_shaft():
		t += TranslationServer.translate("/floor")
	return t


## Tooltip rows [{key, label, value}] from catalog data only (nothing hard-coded). Rows whose data
## is absent are omitted: Likes, Dislikes and Needs appear when the def's `sim` dictionary has
## "likes", "dislikes" or "needs" arrays. `refund_amount` is the bulldoze refund (catalog rule).
static func tooltip_rows(item: FacilityDef, refund_amount: int, tier: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var s: Dictionary = item.sim
	rows.append({"key": "cost", "label": _t("COST"),
		"value": "%s %s %s %s" % [price_text(item), "\u00B7", _t("refund"), HudFormat.money(refund_amount)]})
	if item.is_shaft():
		rows.append({"key": "size", "label": _t("SIZE"),
			"value": "%d m wide, %d to %d floors" % [item.width, item.floors_min, item.floors_max]})
	else:
		rows.append({"key": "size", "label": _t("SIZE"), "value": HudFormat.size_text(item.width, item.floors_tall)})
	if s.has("cars_min") and s.has("cars_max"):
		rows.append({"key": "cars", "label": _t("CARS"), "value": "%d to %d" % [int(s["cars_min"]), int(s["cars_max"])]})
	var upkeep := _upkeep_text(s)
	if upkeep != "":
		rows.append({"key": "upkeep", "label": _t("UPKEEP"), "value": upkeep})
	var income := _income_text(s)
	if income != "":
		rows.append({"key": "income", "label": _t("INCOME"), "value": income})
	var capacity := _capacity_text(s)
	if capacity != "":
		rows.append({"key": "capacity", "label": _t("CAPACITY"), "value": capacity})
	for k: String in ["likes", "dislikes"]:
		var list := _string_list(s.get(k, []))
		if list != "":
			rows.append({"key": k, "label": _t(k.to_upper()), "value": list})
	var needs: Array[String] = []
	var needs_list := _string_list(s.get("needs", []))
	if needs_list != "":
		needs.append(needs_list)
	if item.floors == "ground":
		needs.append(_t("Ground floor only"))
	elif item.floors == "above":
		needs.append(_t("Above the ground floor"))
	if not needs.is_empty():
		rows.append({"key": "needs", "label": _t("NEEDS"), "value": ", ".join(needs)})
	rows.append({"key": "tier", "label": _t("TIER"), "value": HudFormat.tier_badge(item.tier)})
	if item.tier > tier:
		rows.append({"key": "requires", "label": _t("REQUIRES"),
			"value": "%s (%s)" % [HudFormat.tier_badge(item.tier), _t("not reached")]})
	return rows


## Plain-text tooltip: name line then "LABEL: value" lines. Used as `tooltip_text` and in tests.
static func tooltip_plain(item: FacilityDef, display_name: String, refund_amount: int, tier: int) -> String:
	var lines: PackedStringArray = [display_name]
	for r in tooltip_rows(item, refund_amount, tier):
		lines.append("%s: %s" % [r["label"], r["value"]])
	return "\n".join(lines)


## One-line footer description built from catalog numbers, e.g. "Snack Bar - seats 24 - $30 per visit".
static func description_text(item: FacilityDef, display_name: String) -> String:
	var parts: PackedStringArray = [display_name]
	var cap := _capacity_text(item.sim).to_lower()
	if cap != "":
		parts.append(cap)
	var inc := _income_text(item.sim)
	if inc != "":
		parts.append(inc.to_lower() if inc.begins_with("Rent") or inc.begins_with("Sale") else inc)
	var up := _upkeep_text(item.sim)
	if up != "":
		parts.append("%s %s" % [TranslationServer.translate("upkeep"), up])
	return " \u00B7 ".join(parts)


## Funds preview for the footer: "Funds $24,300 -> $2,300", or "Short $X" when unaffordable and
## the tier reason when locked. Pure.
static func funds_preview(funds: int, item: FacilityDef, st: Dictionary) -> String:
	if bool(st["locked"]):
		return "%s: %s" % [_t("Locked"), String(st["reason"])]
	if bool(st["unaffordable"]):
		return "%s %s" % [_t("Short"), HudFormat.money(int(st["short_amount"]))]
	return "%s %s -> %s" % [_t("Funds after purchase"), HudFormat.money(funds), HudFormat.money(funds - item.cost)]


static func _t(msg: String) -> String:
	return TranslationServer.translate(msg)


static func _upkeep_text(s: Dictionary) -> String:
	var q := TranslationServer.translate("/ quarter")
	if s.has("upkeep_per_quarter"):
		return "%s %s" % [HudFormat.money(int(s["upkeep_per_quarter"])), q]
	if s.has("upkeep_per_floor_per_quarter"):
		var t := "%s %s %s" % [HudFormat.money(int(s["upkeep_per_floor_per_quarter"])), TranslationServer.translate("per floor"), q]
		if s.has("upkeep_per_car_per_quarter"):
			t += ", %s %s %s" % [HudFormat.money(int(s["upkeep_per_car_per_quarter"])), TranslationServer.translate("per car"), q]
		return t
	return ""


static func _income_text(s: Dictionary) -> String:
	if s.has("rent_per_quarter"):
		return "%s %s %s" % [_t("Rent"), HudFormat.money(int(s["rent_per_quarter"])), _t("/ quarter")]
	if s.has("sale_price"):
		return "%s %s" % [_t("Sale"), HudFormat.money(int(s["sale_price"]))]
	if s.has("price_per_visit"):
		return "%s %s" % [HudFormat.money(int(s["price_per_visit"])), _t("per visit")]
	if s.has("price_per_night"):
		return "%s %s" % [HudFormat.money(int(s["price_per_night"])), _t("per night")]
	return ""


static func _capacity_text(s: Dictionary) -> String:
	if s.has("seats"):
		return "%s %d" % [_t("seats"), int(s["seats"])]
	if s.has("occupants"):
		return "%d %s" % [int(s["occupants"]), _t("people")]
	return ""


static func _string_list(v: Variant) -> String:
	if not (v is Array):
		return ""
	var out: PackedStringArray = []
	for e in (v as Array):
		out.append(TranslationServer.translate(str(e)))
	return ", ".join(out)


## Binds the card to a def. `icons` is [normal, hover, disabled] textures (entries may be null).
func setup(item: FacilityDef, index: int, icons: Array, theme_ref: Theme, tab_label: String, refund_amount: int) -> void:
	def = item
	number = index
	hud_theme = theme_ref
	tab_name = tab_label
	refund = refund_amount
	_icon_normal = icons[0]
	_icon_hover = icons[1]
	_icon_disabled = icons[2]
	toggle_mode = true
	custom_minimum_size = Vector2(CARD_W, CARD_H)
	focus_mode = Control.FOCUS_ALL
	var empty := StyleBoxEmpty.new()
	for n: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(n, empty)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_hold_s = -1.0
	_hover_timer = Timer.new()
	_hover_timer.one_shot = true
	_hover_timer.wait_time = HOVER_DELAY_S
	_hover_timer.timeout.connect(func() -> void:
		if is_inside_tree() and not touch_mode and _pointer_inside():
			detail_requested.emit(self, CardDetailPopup.Mode.HOVER))
	add_child(_hover_timer)
	_info = Button.new()
	_info.focus_mode = Control.FOCUS_NONE
	_info.size = INFO_HIT
	_info.tooltip_text = ""
	_info.accessibility_name = TranslationServer.translate("Details")
	var empty_sb := StyleBoxEmpty.new()
	for n: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		_info.add_theme_stylebox_override(n, empty_sb)
	_info.draw.connect(_draw_info)
	_info.pressed.connect(func() -> void: detail_requested.emit(self, CardDetailPopup.Mode.PINNED))
	add_child(_info)
	resized.connect(_layout_info)
	_layout_info()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	gui_input.connect(_on_gui_input)


## Re-resolves the state for the current funds and tier and redraws.
func refresh(funds: int, tier: int) -> void:
	state = resolve_state(funds, tier, def)
	if basement_only and not bool(state["locked"]):
		state["locked"] = true
		state["unaffordable"] = false
		state["short_amount"] = 0
		state["reason"] = tr(BASEMENT_ONLY_TEXT)
	disabled = bool(state["locked"])
	tooltip_text = tr(BASEMENT_ONLY_TIP) if basement_only else tooltip_text
	accessibility_name = tooltip_text_for(tier).replace("\n", ". ")
	queue_redraw()


## Plain tooltip for the current tier (kept for tests and screen readers).
func tooltip_text_for(tier: int) -> String:
	return tooltip_plain(def, tr(def.name), refund, tier)


## The normal-state art, for the detail popup header.
## Pure: procedural glyph name for a def with no delivered art: "power", "water", "shaft" or
## "generic" (never ""), so a card is never blank. Missing art is listed in production/qa/missing-icons.md.
static func fallback_glyph(def: FacilityDef) -> String:
	var util := str(def.sim.get("utility", ""))
	if util == "power" or util == "water":
		return util
	if def.kind == "utility_shaft" or def.kind == "shaft":
		return "shaft"
	return "generic"


## True when the card has real art; false means the procedural glyph is drawn instead.
func has_art() -> bool:
	return _icon_normal != null


## Draws the fallback glyph centred in `r` (flat vector shapes, no art).
func _draw_fallback_glyph(r: Rect2, col: Color) -> void:
	var c := r.get_center()
	var u := minf(r.size.x, r.size.y) * 0.5
	match fallback_glyph(def):
		"power":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.15, -1.0) * u, c + Vector2(-0.55, 0.1) * u, c + Vector2(-0.05, 0.1) * u,
				c + Vector2(-0.2, 1.0) * u, c + Vector2(0.55, -0.15) * u, c + Vector2(0.05, -0.15) * u]), col)
		"water":
			var pts := PackedVector2Array([c + Vector2(0, -1.0) * u])
			for i in range(0, 21):
				var a := PI * 0.2 + (TAU - PI * 0.4) * float(i) / 20.0 - PI * 0.5 + PI
				pts.append(c + Vector2(0, 0.25) * u + Vector2(cos(a), -sin(a)) * 0.7 * u)
			draw_colored_polygon(pts, col)
		"shaft":
			draw_rect(Rect2(c + Vector2(-0.45, -1.0) * u, Vector2(0.9, 2.0) * u), col, false, 3.0)
			for k in 3:
				draw_line(c + Vector2(-0.45, -0.5 + 0.5 * k) * u, c + Vector2(0.45, -0.5 + 0.5 * k) * u, col, 2.0)
		_:
			draw_rect(Rect2(c - Vector2(0.7, 0.7) * u, Vector2(1.4, 1.4) * u), col, false, 3.0)


func icon_normal() -> Texture2D:
	return _icon_normal


## True once if a long-press already showed the popup for the press that is now releasing; the HUD
## then ignores the button's `pressed` so the card is not also selected.
func take_press_suppressed() -> bool:
	var was := _suppress_press
	_suppress_press = false
	return was


func _pointer_inside() -> bool:
	return get_global_rect().has_point(get_global_mouse_position())


func _layout_info() -> void:
	if _info != null:
		_info.position = Vector2(size.x - INFO_HIT.x - 2.0, TAG_ROOM + 8.0)


func _on_mouse_entered() -> void:
	if touch_mode:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_hover_timer.start()


func _on_mouse_exited() -> void:
	if _pointer_inside():
		return  # Moved onto the (i) child; still over the card.
	_hover_timer.stop()
	detail_hide_requested.emit(self)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_suppress_press = false
				_press_pos = mb.position
				_hover_timer.stop()
				detail_hide_requested.emit(self)
				_hold_s = 0.0
			else:
				_hold_s = -1.0
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_hover_timer.stop()
			detail_requested.emit(self, CardDetailPopup.Mode.PINNED)
			accept_event()
	elif event is InputEventMouseMotion and _hold_s >= 0.0:
		if (event as InputEventMouseMotion).position.distance_to(_press_pos) > LONG_PRESS_MOVE_PX:
			_hold_s = -1.0


func _process(delta: float) -> void:
	_hold_s = advance_hold(_hold_s, delta)
	if _hold_s >= CardDetailPopup.LONG_PRESS_S:
		_hold_s = -1.0
		_on_long_press()


## Pure: advances the hold clock. A single frame never counts for more than HOLD_MAX_STEP_S, so a
## slow web frame between a quick tap's press and release cannot read as a long-press (which
## would show the info popup and swallow the select). `hold < 0` means not holding.
static func advance_hold(hold: float, delta: float) -> float:
	if hold < 0.0:
		return hold
	return hold + minf(delta, HOLD_MAX_STEP_S)


func _on_long_press() -> void:
	_suppress_press = true
	detail_requested.emit(self, CardDetailPopup.Mode.HELD)


## Draws the (i) disc inside the 48 px hit rect (bottom right of it, clear of the lock and tag).
func _draw_info() -> void:
	var c := Vector2(INFO_HIT.x - 16.0, INFO_HIT.y - 14.0)
	_info.draw_circle(c, 10.0, ThemeBuilder.CHARCOAL_LO)
	_info.draw_arc(c, 10.0, 0.0, TAU, 20, ThemeBuilder.BRASS_HI, 1.5)
	var f := ThemeBuilder.ui_font()
	_info.draw_string(f, c + Vector2(-2.5, 4.5), "i", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeBuilder.CREAM)


func _draw() -> void:
	if def == null:
		return
	var locked: bool = bool(state["locked"])
	var short: bool = bool(state["unaffordable"])
	var selected := button_pressed and not locked
	var hover := is_hovered() and not locked
	var lift := 4.0 if selected else (2.0 if hover else 0.0)
	var base := Rect2(2.0, TAG_ROOM, size.x - 4.0, size.y - TAG_ROOM - LIP - 1.0)
	var body := Rect2(base.position - Vector2(0, lift), base.size)
	var rim_w := 3 if selected else 2
	var rim: Color = BRONZE if locked else (ThemeBuilder.BRASS_HI if selected else (ThemeBuilder.BRASS if hover else ThemeBuilder.BRASS_LO))
	# Lip (hard shadow under the raised card).
	_box(Rect2(body.position + Vector2(0, LIP + lift), body.size), Color("#1A1D28"), Color(0, 0, 0, 0), 0, 9)
	if selected:
		draw_rect(body.grow(3.0), SELECT_RING, false, 2.0)
	_box(body, ThemeBuilder.CHARCOAL_LO if locked else ThemeBuilder.CHARCOAL, rim, rim_w, 9)
	var inner := body.grow(-float(rim_w))
	# Tile with the art thumbnail.
	var tile := Rect2(inner.position, Vector2(inner.size.x, TILE_H))
	var hsv_s := minf(def.color.s, 0.45)
	var tile_col := Color.from_hsv(def.color.h, hsv_s * (0.5 if locked else 1.0), 0.40 if locked else 0.52)
	_box_top(tile, tile_col, 7)
	var art: Texture2D = _icon_disabled if locked else (_icon_hover if hover and _icon_hover != null else _icon_normal)
	if art != null:
		var isz := tile.size.y - 6.0
		draw_texture_rect(art, Rect2(tile.get_center() - Vector2(isz, isz) * 0.5, Vector2(isz, isz)), false,
			Color(1, 1, 1, 0.75) if locked else Color.WHITE)
	else:
		var gs := tile.size.y - 18.0
		_draw_fallback_glyph(Rect2(tile.get_center() - Vector2(gs, gs) * 0.5, Vector2(gs, gs)),
			Color(1, 1, 1, 0.55) if locked else Color(0.97, 0.95, 0.88))
	if locked:
		_hatch(tile, Color(0, 0, 0, 0.28), 9.0)
	# Number badge (hidden in touch mode).
	var f := ThemeBuilder.ui_font()
	if show_number:
		var bc := tile.position + Vector2(14, 14)
		draw_circle(bc, 10.0, ThemeBuilder.CHARCOAL_LO)
		draw_arc(bc, 10.0, 0.0, TAU, 20, ThemeBuilder.BRASS, 1.5)
		var ds := str(number)
		var dw := f.get_string_size(ds, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(f, bc + Vector2(-dw * 0.5, 4.5), ds, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeBuilder.CREAM)
	if locked:
		var pc := Vector2(tile.end.x - 15.0, tile.position.y + 15.0)
		draw_circle(pc, 12.0, ThemeBuilder.BRASS_HI)
		ThemeBuilder.draw_padlock(self, Rect2(pc - Vector2(6.0, 7.0), Vector2(12.0, 14.0)), ThemeBuilder.INK)
	if bool(state.get("is_new", false)):
		var nt := TranslationServer.translate("NEW")
		var nw2 := f.get_string_size(nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var ntag := Rect2(tile.end.x - nw2 - 18.0, tile.position.y + 5.0, nw2 + 12.0, 16.0)
		_box(ntag, ThemeBuilder.BRASS_HI, ThemeBuilder.BRASS_LO, 1, 8)
		draw_string(f, Vector2(ntag.position.x + 6.0, ntag.position.y + 12.0), nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeBuilder.INK)
	# Nameplate.
	var plate := Rect2(inner.position.x, tile.end.y, inner.size.x, inner.end.y - tile.end.y)
	var plate_col: Color = PLATE_LOCKED if locked else ThemeBuilder.CREAM
	_box_bottom(plate, plate_col, 7)
	var name_col: Color = ThemeBuilder.CREAM if locked else ThemeBuilder.INK
	var nm := tr(def.name)
	var nsize := _fit(nm, f, 14, plate.size.x - 10.0)
	var nw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nsize).x
	draw_string(f, Vector2(plate.get_center().x - nw * 0.5, plate.position.y + 15.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nsize, name_col)
	var chip := Rect2(plate.position.x + 8.0, plate.position.y + 22.0, plate.size.x - 16.0, 19.0)
	if locked:
		_chip_text(chip, BRONZE, String(state["reason"]), ThemeBuilder.CREAM, f, true)
	elif short:
		var price := price_text(def)
		var pw := f.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var struck := Rect2(chip.position, Vector2(pw + 2.0, chip.size.y))
		var py := chip.position.y + 14.0
		draw_string(f, Vector2(struck.position.x + 2.0, py), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#5A5A66"))
		draw_line(Vector2(struck.position.x, py - 4.0), Vector2(struck.end.x - 2.0, py - 4.0), Color("#5A5A66"), 1.5)
		var sc := Rect2(struck.end.x + 1.0, chip.position.y, chip.end.x - struck.end.x - 1.0, chip.size.y)
		_box(sc, SHORT_FILL, ThemeBuilder.CREAM, 1, 9)
		_hatch(sc.grow(-2.0), SHORT_STRIPE, 6.0)
		var stext := short_chip_text(int(state["short_amount"]))
		var sz := _fit(stext, f, 11, sc.size.x - 18.0)
		var tw := f.get_string_size(stext, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var tx := sc.get_center().x - (tw + 12.0) * 0.5
		_triangle(Vector2(tx + 5.0, sc.get_center().y + 0.5), 6.0, ThemeBuilder.CREAM, SHORT_FILL)
		_outlined(f, Vector2(tx + 12.0, sc.get_center().y + 4.0), stext, sz, ThemeBuilder.CREAM, SHORT_FILL)
	else:
		_chip_text(chip, CHIP_DARK, price_text(def), ThemeBuilder.BRASS_HI, f, false)
	# Tags.
	if selected:
		var tag_text := TranslationServer.translate("PLACING")
		var tw2 := f.get_string_size(tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var tag := Rect2(body.get_center().x - (tw2 + 16.0) * 0.5, body.position.y - 8.0, tw2 + 16.0, 16.0)
		_box(tag, ThemeBuilder.BRASS_HI, ThemeBuilder.BRASS_LO, 1, 8)
		draw_string(f, Vector2(tag.position.x + 8.0, tag.position.y + 12.0), tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeBuilder.INK)
	if has_focus():
		draw_rect(body.grow(4.0), ThemeBuilder.CREAM, false, 2.0)


const SELECT_RING := Color("#F2B33D")


func _box(r: Rect2, fill: Color, border: Color, bw: int, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(bw)
	sb.border_color = border
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _box_top(r: Rect2, fill: Color, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	draw_style_box(sb, r)


func _box_bottom(r: Rect2, fill: Color, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	draw_style_box(sb, r)


func _chip_text(r: Rect2, fill: Color, text: String, col: Color, f: Font, with_lock: bool) -> void:
	_box(r, fill, Color(0, 0, 0, 0), 0, 9)
	var extra := 14.0 if with_lock else 0.0
	var sz := _fit(text, f, 12, r.size.x - 10.0 - extra)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var x := r.get_center().x - (w + extra) * 0.5
	if with_lock:
		ThemeBuilder.draw_padlock(self, Rect2(x, r.position.y + 4.0, 9.0, 11.0), col)
		x += extra
	draw_string(f, Vector2(x, r.position.y + 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _outlined(f: Font, pos: Vector2, text: String, sz: int, col: Color, outline: Color) -> void:
	draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 3, outline)
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _triangle(c: Vector2, r: float, col: Color, mark: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)]), col)
	draw_line(c + Vector2(0, -r * 0.3), c + Vector2(0, r * 0.3), mark, 1.5)
	draw_circle(c + Vector2(0, r * 0.55), 0.9, mark)


func _fit(text: String, f: Font, size_px: int, max_w: float) -> int:
	var s := size_px
	while s > 9 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > max_w:
		s -= 1
	return s


## Diagonal hatch lines clipped to `r`.
func _hatch(r: Rect2, col: Color, step: float) -> void:
	var h := r.size.y
	var c := -h
	while c < r.size.x:
		var t0 := maxf(0.0, -c / h)
		var t1 := minf(1.0, (r.size.x - c) / h)
		if t1 > t0:
			var a := Vector2(c + t0 * h, h - t0 * h) + r.position
			var b := Vector2(c + t1 * h, h - t1 * h) + r.position
			draw_line(a, b, col, 2.0)
		c += step
