class_name LiftFixtures
extends RefCounted
## Builds a tower with one lift shaft (floors 0..floors-1 at x = SHAFT_X) and a LiftSystem.

const SHAFT_X: int = 12


## Returns {model, sys, uid, shaft}. `lift_override` merges into the "lifts" config section.
static func world(floors: int = 10, cars: int = 1, lift_override: Dictionary = {}) -> Dictionary:
	var m: TowerModel = SimFixtures.make_tower(maxi(floors - 1, 1))
	var d: Dictionary = SimFixtures.config_dict()
	(d["lifts"] as Dictionary).merge(lift_override, true)
	var uid: int = place(m, SHAFT_X, floors)
	if cars > 1:
		assert(m.set_shaft_cars(uid, cars) == TowerModel.Result.OK)
	var sys := LiftSystem.new(m, SimConfig.from_dict(d))
	return {"model": m, "sys": sys, "uid": uid, "shaft": sys.shaft(uid)}


## Places a shaft and returns its placement uid.
static func place(m: TowerModel, x: int, floors: int) -> int:
	assert(m.place_shaft("lift", Vector2i(x, 0), floors) == TowerModel.Result.OK)
	return m.placement_at(Vector2i(x, 0)).uid


static func run(sys: LiftSystem, steps: int) -> void:
	for i: int in range(steps):
		sys.step_once()


## Events of one kind, from an array of LiftEvents.
static func of_kind(events: Array[LiftEvent], kind: LiftEvent.Kind) -> Array[LiftEvent]:
	var out: Array[LiftEvent] = []
	for e: LiftEvent in events:
		if e.kind == kind:
			out.append(e)
	return out
