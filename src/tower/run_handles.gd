class_name RunHandles
extends RefCounted
## Pure logic for the touch paint-run end handles (a pending structure / bulldoze run gets a 48 px
## handle at each end; a one-finger drag from a handle extends or shrinks the run along its row).
## Screen-space geometry only; no engine singletons, so it tests without a scene.

enum Handle { NONE, LEFT, RIGHT }

## Handle square, screen px (matches the 48 px touch target floor).
const HANDLE_PX := 48.0


## Screen centre of the handle for a run end: just outside the end, so it never covers the run.
## `limit_x` is the screen x the handle square may not cross (left edge of the floor ruler / minimap minus a gap);
## the centre is clamped so the square stays left of it (INF = unclamped).
static func center_for(edge_screen: Vector2, handle: int, limit_x: float = INF) -> Vector2:
	var off := HANDLE_PX * 0.5
	var c := edge_screen + Vector2(-off if handle == Handle.LEFT else off, 0.0)
	c.x = minf(c.x, limit_x - off)
	return c


## Which handle (if any) a touch at `p` lands on. `left_edge` / `right_edge` are the screen points of
## the run's outer edges. When both squares contain `p` (a very short run) the nearer centre wins.
static func hit_test(p: Vector2, left_edge: Vector2, right_edge: Vector2, limit_x: float = INF) -> int:
	var lc := center_for(left_edge, Handle.LEFT, limit_x)
	var rc := center_for(right_edge, Handle.RIGHT, limit_x)
	var half := Vector2(HANDLE_PX, HANDLE_PX) * 0.5
	var in_l := Rect2(lc - half, Vector2(HANDLE_PX, HANDLE_PX)).has_point(p)
	var in_r := Rect2(rc - half, Vector2(HANDLE_PX, HANDLE_PX)).has_point(p)
	if in_l and in_r:
		return Handle.LEFT if p.distance_to(lc) <= p.distance_to(rc) else Handle.RIGHT
	if in_l:
		return Handle.LEFT
	if in_r:
		return Handle.RIGHT
	return Handle.NONE


## New run bounds (x_min, x_max) after dragging `handle` to column `cell_x`. The run keeps at least
## one cell (the dragged end stops at the other end) and stays inside [lo, hi].
static func resize(x_min: int, x_max: int, handle: int, cell_x: int, lo: int, hi: int) -> Vector2i:
	if handle == Handle.LEFT:
		return Vector2i(clampi(cell_x, lo, x_max), x_max)
	if handle == Handle.RIGHT:
		return Vector2i(x_min, clampi(cell_x, x_min, hi))
	return Vector2i(x_min, x_max)


## Cells of a run on one row, left to right.
static func cells(x_min: int, x_max: int, y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(x_min, x_max + 1):
		out.append(Vector2i(x, y))
	return out
