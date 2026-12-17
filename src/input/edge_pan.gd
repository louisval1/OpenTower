class_name EdgePan
extends RefCounted
## Pure helper: camera pan velocity while a finger paints near the viewport edge.
##
## Implements: design/ui/touch-controls-spec.md (edge pan during paint drag). Band and speed
## come from assets/data/touch_input.json. Speed ramps linearly from 0 at the band's inner
## edge to `speed` at the viewport edge (and beyond).

## Screen-space velocity (px/s, direction the view should move) for `pointer` inside `viewport_rect`.
static func velocity(pointer: Vector2, viewport_rect: Rect2, band: float, speed: float) -> Vector2:
	if band <= 0.0 or speed <= 0.0:
		return Vector2.ZERO
	var v := Vector2.ZERO
	v.x = _axis(pointer.x - viewport_rect.position.x, viewport_rect.size.x, band)
	v.y = _axis(pointer.y - viewport_rect.position.y, viewport_rect.size.y, band)
	return v * speed


static func _axis(p: float, extent: float, band: float) -> float:
	var b := minf(band, extent * 0.5)
	if p < b:
		return -clampf((b - p) / b, 0.0, 1.0)
	if p > extent - b:
		return clampf((p - (extent - b)) / b, 0.0, 1.0)
	return 0.0
