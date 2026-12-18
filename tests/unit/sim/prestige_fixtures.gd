class_name PrestigeFixtures
extends RefCounted
## Fixtures for the M4 tier tests: small gates so a few fixture offices reach them.


static func small_dict() -> Dictionary:
	return {
		"tier_hold_quarters": 2, "census_minute": 1320,
		"amber_band": {"size_frac": 0.85, "content_pts": 0.10, "wait_mult": 1.25, "mix_pts": 0.05},
		"peak_windows": [{"from": 420, "to": 570}, {"from": 990, "to": 1110}],
		"finance_history_quarters": 12, "flat_band": 0.02,
		"content_types": ["office", "apartment", "snack_bar"],
		"tiers": [
			{"tier": 2, "size": 10, "content": 0.50, "wait": null, "mix": null, "build": [], "grant": 150000},
			{"tier": 3, "size": 20, "content": 0.60, "wait": 60, "mix": null, "build": ["security_post"], "grant": 400000},
			{"tier": 4, "size": 40, "content": 0.70, "wait": 50, "mix": 0.60, "build": ["nonexistent_thing"], "grant": 1200000},
		]}


static func make_sim(m: TowerModel, prestige: Dictionary = {}) -> Simulation:
	var p: PrestigeConfig = PrestigeConfig.from_dict(prestige if not prestige.is_empty() else small_dict())
	return UtilityOff.apply(Simulation.new(m, SimFixtures.make_config(), p))


## Stores a quarter's figures and runs the tier check as the settlement would.
static func check(sim: Simulation, quarter: int, size: int, green: int, rated: int) -> void:
	sim._census_days.clear()
	sim._census_days.append({"total": size, "worker": size, "resident": 0, "guest": 0, "visitor": 0})
	sim._last_content = Vector2i(green, rated)
	sim._tier_check(quarter)
