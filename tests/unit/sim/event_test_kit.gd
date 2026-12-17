class_name EventTestKit
extends RefCounted
## Fixtures for the M6 event framework tests: a registrable stub kind and a sim with certain rolls.


## Stub event kind: ends itself `life_min` minutes after the start with `end_outcome` (0 = never ends).
class StubEvent extends EventRecord:
	var life_min: int = 0
	var end_outcome: String = EventRecord.HANDLED
	var started_calls: int = 0

	func on_start(_sim: Simulation, _dir: EventDirector) -> void:
		started_calls += 1
		deadline_min = start_min + 180

	func on_minute(sim: Simulation, dir: EventDirector, now: int) -> void:
		if life_min > 0 and now - start_min >= life_min:
			dir.end_event(sim, self, end_outcome, now)

	func on_order(_sim: Simulation, _dir: EventDirector, order_id: String, _now: int) -> bool:
		return order_id == "ok"

	func extra_to_dict() -> Dictionary:
		return {"life": life_min}

	func extra_from_dict(d: Dictionary) -> bool:
		life_min = int(d.get("life", 0))
		return true


static func make_sim(funds: int = SimFixtures.START_FUNDS) -> Simulation:
	var m: TowerModel = SimFixtures.make_tower(2, funds)
	var sim: Simulation = PrestigeFixtures.make_sim(m)
	sim.tier_state.current = 3
	return sim


## Registers stub kinds for every type of the config; `targets` is shared (empty callable = no target).
static func register_all(sim: Simulation, life_min: int = 0, targets: Callable = Callable()) -> void:
	for t: String in sim.event_config.events:
		sim.events.register_kind(t, func() -> EventRecord:
			var r := StubEvent.new()
			r.life_min = life_min
			return r, targets)


## Makes every rolled type fire every day (p = 1).
static func certain_rolls(sim: Simulation) -> void:
	sim.event_config.p_day_max = 1.0
	for t: String in sim.event_config.rolled:
		(sim.event_config.events[t] as Dictionary)["rate_q"] = 4.0
