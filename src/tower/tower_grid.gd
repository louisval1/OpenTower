class_name TowerGrid
extends RefCounted
## Grid constants and cell/world conversions. Floor 0 is ground; floor f occupies
## y in [-(f+1)*FLOOR_H, -f*FLOOR_H). Column x occupies [x*CELL_W, (x+1)*CELL_W).

## Scale: 64 px per metre (design/art-bible.md section 2). A cell is 1 m wide, a floor module is 4 m
## (256 px) with a 32 px slab at the bottom; a person is about 112 px (1.75 m).
const PX_PER_M: int = 64
const CELL_W: int = 64
const FLOOR_H: int = 256
const SLAB_H: int = 32
## Pixel size of a person (1.75 m).
const PERSON_H: int = 112
## Factor from the old 32 px cell prototype to the current scale; placeholder drawing and legacy
## sprites are multiplied by it instead of hardcoding new pixel literals.
const LEGACY_SCALE: float = float(CELL_W) / 32.0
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
