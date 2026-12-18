class_name FocusRing
extends StyleBox
## Keyboard/gamepad focus style: cream inner ring plus brass outer ring, both 2 px, drawn outside the
## control's rect so it never shifts layout (design/ui/ux-spec.md, button hover/focus).

const INNER_W: int = 2
const OUTER_W: int = 2
var corner_radius: int = 9


## Transparent-filled style with a brass underline, used by flat link buttons for hover and pressed.
static func hover_underline() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = ThemeTokens.BRASS_HI
	s.border_width_bottom = 2
	s.content_margin_left = 4.0
	s.content_margin_right = 4.0
	return s


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	_ring(to_canvas_item, rect, ThemeTokens.CREAM, INNER_W, corner_radius)
	_ring(to_canvas_item, rect.grow(OUTER_W), ThemeTokens.BRASS, OUTER_W, corner_radius + OUTER_W)


func _ring(ci: RID, r: Rect2, c: Color, w: int, radius: int) -> void:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = c
	s.set_border_width_all(w)
	s.set_corner_radius_all(radius)
	s.draw(ci, r)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(INNER_W + OUTER_W)
