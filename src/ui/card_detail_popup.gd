class_name CardDetailPopup
extends PanelContainer
## Stat panel for a build card (mockup v8 build.png, Coffee Bar). Shown three ways so tablet and PC
## both reach it: mouse hover (HOVER), long-press or held touch (HELD, hides on release), and
## right-click or the card's (i) button (PINNED, hides on an outside press or Escape).
## Rows come from BuildCard.tooltip_rows (catalog data only). Placement is a pure function.

enum Mode { HOVER, HELD, PINNED }

const MARGIN := 8.0  ## Minimum gap to the viewport edge.
const GAP := 8.0  ## Gap between the card and the popup.
const WIDTH := 400.0
const LONG_PRESS_S := 0.4  ## Long-press time on a card (tablet), seconds.

var mode: int = Mode.HOVER
var _anchor: Control
var right_limit: float = INF  ## The popup stays left of this x (the floor ruler's left edge).
var _bar_top: float = INF  ## Top of the build bar (tab row); the popup sits above it, not over the tabs.


## Pure: the rows the popup shows for a def. Same builder as the plain tooltip.
static func content_rows(item: FacilityDef, refund_amount: int, tier: int) -> Array[Dictionary]:
	return BuildCard.tooltip_rows(item, refund_amount, tier)


## Pure: top-left position for a popup of `popup_size` next to `anchor` (global rect) inside
## `viewport`. Prefers above the anchor, else below, then clamps fully inside the viewport
## (with MARGIN). If the popup is larger than the viewport it pins to the margin.
static func clamp_position(anchor: Rect2, popup_size: Vector2, viewport: Vector2) -> Vector2:
	var y := anchor.position.y - popup_size.y - GAP
	if y < MARGIN:
		var below := anchor.end.y + GAP
		y = below if below + popup_size.y <= viewport.y - MARGIN else y
	var x := anchor.position.x
	var max_x := viewport.x - popup_size.x - MARGIN
	var max_y := viewport.y - popup_size.y - MARGIN
	return Vector2(maxf(MARGIN, minf(x, max_x)), maxf(MARGIN, minf(y, max_y)))


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100


## Opens the popup for `card` in `popup_mode`. `tier` is the tower tier (for the REQUIRES row).
func show_for(card: BuildCard, popup_mode: int, tier: int, theme_ref: Theme, bar_top: float = INF) -> void:
	_anchor = card
	_bar_top = bar_top
	mode = popup_mode
	theme = theme_ref
	theme_type_variation = ThemeBuilder.HUD_BAR
	for c in get_children():
		c.queue_free()
		remove_child(c)
	custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_build_content(card, tier))
	size = Vector2(WIDTH, 0)
	visible = true
	reset_size()
	reposition()


## Re-places the popup next to its card (call after layout changes).
func reposition() -> void:
	if _anchor == null or not is_instance_valid(_anchor):
		return
	var vp := get_viewport_rect().size
	size = get_combined_minimum_size().max(Vector2(WIDTH, 0))
	var r := _anchor.get_global_rect()
	if _bar_top < r.position.y:
		r = Rect2(r.position.x, _bar_top, r.size.x, r.end.y - _bar_top)
	position = clamp_position(r, size, Vector2(minf(vp.x, right_limit), vp.y))


## Hides the popup and forgets the card.
func close() -> void:
	visible = false
	_anchor = null


## The card currently shown, or null.
func shown_card() -> BuildCard:
	return _anchor as BuildCard if visible else null


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if mode == Mode.HELD and event is InputEventMouseButton and not (event as InputEventMouseButton).pressed:
		close()
	elif mode == Mode.HELD and event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
		close()
	elif mode == Mode.PINNED:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
				and not get_global_rect().has_point((event as InputEventMouseButton).global_position):
			close()
		elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed \
				and not get_global_rect().has_point((event as InputEventScreenTouch).position):
			close()
		elif event.is_action_pressed(&"ui_cancel"):
			close()
			get_viewport().set_input_as_handled()


func _build_content(card: BuildCard, tier: int) -> Control:
	var def := card.def
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	var tex := TextureRect.new()
	tex.texture = card.icon_normal()
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.custom_minimum_size = Vector2(48, 48)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(tex)
	var titles := VBoxContainer.new()
	titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(titles)
	var title := Label.new()
	title.text = tr(def.name)
	title.theme_type_variation = ThemeBuilder.HUD_BRAND
	titles.add_child(title)
	var sub := Label.new()
	sub.text = card.tab_name
	sub.theme_type_variation = ThemeBuilder.HUD_CAPTION
	titles.add_child(sub)
	var paper := PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.theme_type_variation = ThemeBuilder.HUD_PAPER
	col.add_child(paper)
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	paper.add_child(grid)
	for r in content_rows(def, card.refund, tier):
		var k := Label.new()
		k.text = String(r["label"])
		k.theme_type_variation = ThemeBuilder.VARIATION_CAPTION
		k.custom_minimum_size = Vector2(84, 0)
		grid.add_child(k)
		var v := Label.new()
		v.text = String(r["value"])
		v.theme_type_variation = ThemeBuilder.VARIATION_INK
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.custom_minimum_size = Vector2(240, 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(v)
	return col
