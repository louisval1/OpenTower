class_name BigTower
extends RefCounted
## Deterministic large-tower builder shared by tests/perf/sim_bench.gd and the
## `--evidence-bigtower` debug launch flag (src/main.gd). Measurement/debug only: the sim is untouched.
##
## 100 floors, offices on floors not divisible by 4 and apartments on those that are, stacked 30-floor
## lift shafts (two columns, 8 cars each), and occupants-per-room scaled in memory so the population
## reaches `target` (the shipped catalogue tops out near 7,800 on the 120x100 lot).

const CATALOG_PATH := "res://assets/data/facilities.json"
const LIFT_FLOORS := 29  ## each shaft covers 30 floors (y .. y+29); next shaft starts where this ends
const CARS := 8
const DEFAULT_FLOORS := 100
const DEFAULT_POPULATION := 11000
const BASE_OFFICE_OCC := 6
const BASE_APT_OCC := 2
const DEFAULT_SPEED := 240  ## heaviest ladder step: 4 game minutes per real second


## Parses launch options. `args` are user args (`--evidence-bigtower`, `--evidence-speed=N`); `query` is a
## web query string such as `?perf=bigtower&speed=3` (may be empty). Returns {enabled: bool, speed: int}.
static func parse_options(args: PackedStringArray, query: String) -> Dictionary:
	var enabled := false
	var speed := DEFAULT_SPEED
	for a in args:
		if a == "--evidence-bigtower":
			enabled = true
		elif a.begins_with("--evidence-speed="):
			speed = _speed_from(a.substr(len("--evidence-speed=")), speed)
	var q := query.trim_prefix("?")
	for pair in q.split("&", false):
		var kv := pair.split("=", false, 1)
		if kv.size() != 2:
			continue
		if kv[0] == "perf" and kv[1] == "bigtower":
			enabled = true
		elif kv[0] == "speed":
			speed = _speed_from(kv[1], speed)
	return {"enabled": enabled, "speed": speed}


static func _speed_from(text: String, fallback: int) -> int:
	return int(text) if text.is_valid_int() and int(text) >= 0 else fallback


## Catalogue dictionary with huge start funds and the given occupants per office and apartment.
static func catalog_dict(occ_office: int, occ_apt: int) -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	d["rules"]["start_funds"] = 2000000000
	for fdef in d["facilities"]:
		if fdef["id"] == "office":
			fdef["sim"]["occupants"] = occ_office
		elif fdef["id"] == "apartment":
			fdef["sim"]["occupants"] = occ_apt
		elif fdef["id"] == "stairs":
			fdef["stackable"] = false  # the zigzag chain stays 2-floor pieces so benchmark and recorded hash are stable
	return d


## Occupants per office and per apartment that reach `target` given the base room counts.
## Returns Vector2i(office, apartment); each at least 1.
static func scaled_occupants(offices: int, apts: int, target: int) -> Vector2i:
	var base := BASE_OFFICE_OCC * offices + BASE_APT_OCC * apts
	var factor := maxf(float(target) / float(maxi(base, 1)), 0.05)
	return Vector2i(maxi(1, roundi(BASE_OFFICE_OCC * factor)), maxi(1, roundi(BASE_APT_OCC * factor)))


## Builds the tower for the catalogue dictionary; returns {model, catalog, offices, apts, shafts}.
static func build(floors: int, cat_dict: Dictionary) -> Dictionary:
	var cat := FacilityCatalog.from_dict(cat_dict)
	var m := TowerModel.new(cat)
	m.variants = RoomVariants.load_from_file("res://assets/data/room_variants.json")
	for f in range(1, floors + 1):
		var cells: Array[Vector2i] = []
		for x in TowerGrid.LOT_CELLS:
			cells.append(Vector2i(x, f))
		m.place_many("floor", cells)
	var shafts := 0
	var k := 0
	while k * LIFT_FLOORS < floors:
		var y0 := k * LIFT_FLOORS
		var n := mini(LIFT_FLOORS + 1, floors - y0 + 1)
		for col in 2:
			var x := 40 + k * 8 + col * 4
			if m.place_shaft("lift", Vector2i(x, y0), n) == TowerModel.Result.OK:
				var p := m.placement_at(Vector2i(x, y0))
				m.set_shaft_cars(p.uid, CARS)
				shafts += 1
		k += 1
	for y in range(0, mini(floors, 3)):
		m.place("stairs", Vector2i(30 if y % 2 == 0 else 34, y))
	var offices := 0
	var apts := 0
	for f in range(1, floors + 1):
		var id := "apartment" if f % 4 == 0 else "office"
		var x := 0
		while x < TowerGrid.LOT_CELLS:
			if m.placement_at(Vector2i(x, f)) != null:
				x = m.placement_at(Vector2i(x, f)).cell.x + m.placement_at(Vector2i(x, f)).width
				continue
			var w := cat.get_def(id).width
			if m.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += w
				if id == "office":
					offices += 1
				else:
					apts += 1
			else:
				x += 1
	return {"model": m, "catalog": cat, "offices": offices, "apts": apts, "shafts": shafts}


## Two-pass build: a probe with base occupants counts rooms, then the real tower is scaled to `target`.
static func build_scaled(floors: int, target: int) -> Dictionary:
	var probe := build(floors, catalog_dict(BASE_OFFICE_OCC, BASE_APT_OCC))
	var occ := scaled_occupants(int(probe["offices"]), int(probe["apts"]), target)
	return build(floors, catalog_dict(occ.x, occ.y))
