class_name TowerGrid
extends RefCounted
## Grid constants and cell/world conversions. Floor 0 is ground; floor f occupies
## y in [-(f+1)*FLOOR_H, -f*FLOOR_H). Column x occupies [x*CELL_W, (x+1)*CELL_W).

const CELL_W: int = 32
const FLOOR_H: int = 128
const SLAB_H: int = 16
const LOT_CELLS: int = 120
const MAX_FLOOR: int = 100
const MIN_FLOOR: int = -10


## Top-left world position of a cell.
static func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * CELL_W, -(cell.y + 1) * FLOOR_H)


## Cell containing a world position.
static func world_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL_W), ceili(-p.y / FLOOR_H) - 1)


## Player-facing floor label: "G", "1", "B1".
static func floor_label(f: int) -> String:
	if f == 0:
		return "G"
	if f < 0:
		return "B%d" % -f
	return str(f)


## True when the cell lies inside the lot columns and floor range.
static func in_lot(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < LOT_CELLS and cell.y >= MIN_FLOOR and cell.y <= MAX_FLOOR
