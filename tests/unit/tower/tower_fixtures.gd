class_name TowerFixtures
extends RefCounted
## Factory helpers for tower tests. Small, self-contained catalog so tests do not depend on
## the shipping balance in assets/data/facilities.json.

const START_FUNDS: int = 1000000
const LOBBY_X: int = 10
const LOBBY_WIDTH: int = 20
const LOBBY_COST: int = 300
const FLOOR_COST: int = 150
const OFFICE_W: int = 4
const OFFICE_COST: int = 1001  ## odd on purpose: refund must floor
const STAIRS_W: int = 3
const STAIRS_COST: int = 500
const LOCKED_COST: int = 700


## Catalog dictionary in the same shape as facilities.json.
static func catalog_dict(funds: int = START_FUNDS) -> Dictionary:
	return {
		"rules": {"start_funds": funds, "refund_ratio": 0.5,
				"start_lobby_x": LOBBY_X, "start_lobby_width": LOBBY_WIDTH},
		"tabs": [{"id": "structure", "name": "Structure"}, {"id": "work", "name": "Work"}],
		"facilities": [
			{"id": "lobby", "name": "Lobby", "kind": "structure", "tab": "structure", "tier": 1,
					"width": 1, "floors_tall": 1, "cost": LOBBY_COST, "floors": "ground", "color": "#E9E1D3"},
			{"id": "floor", "name": "Floor", "kind": "structure", "tab": "structure", "tier": 1,
					"width": 1, "floors_tall": 1, "cost": FLOOR_COST, "floors": "above", "color": "#3B4250"},
			{"id": "office", "name": "Office", "kind": "facility", "tab": "work", "tier": 1,
					"width": OFFICE_W, "floors_tall": 1, "cost": OFFICE_COST, "floors": "above", "color": "#9CC9E8"},
			{"id": "kiosk", "name": "Kiosk", "kind": "facility", "tab": "work", "tier": 1,
					"width": 2, "floors_tall": 1, "cost": 100, "floors": "any", "color": "#F2B33D"},
			{"id": "stairs", "name": "Stairs", "kind": "facility", "tab": "work", "tier": 1,
					"width": STAIRS_W, "floors_tall": 2, "cost": STAIRS_COST, "floors": "any", "color": "#5FA36A"},
			{"id": "vault", "name": "Vault", "kind": "facility", "tab": "work", "tier": 2,
					"width": 2, "floors_tall": 1, "cost": LOCKED_COST, "floors": "above", "color": "#000000"},
		],
	}


static func make_catalog(funds: int = START_FUNDS) -> FacilityCatalog:
	return FacilityCatalog.from_dict(catalog_dict(funds))


static func make_model(funds: int = START_FUNDS) -> TowerModel:
	return TowerModel.new(make_catalog(funds))


## Cells for a horizontal run of `count` cells starting at (x, floor).
static func row(x: int, floor_index: int, count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in range(count):
		out.append(Vector2i(x + i, floor_index))
	return out


## Model with floor `f` built across the whole start lobby width, for f in 1..top.
static func make_tower(top: int, funds: int = START_FUNDS) -> TowerModel:
	var m: TowerModel = make_model(funds)
	for f: int in range(1, top + 1):
		m.place_many("floor", row(LOBBY_X, f, LOBBY_WIDTH))
	return m
