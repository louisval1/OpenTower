class_name VisitModel
extends RefCounted
## Pure visit demand and upkeep-growth formulas (spec m5 FV1, FU1). No state.


## pull = clamp(size / pop_ref, pull_min, pull_max).
static func pull(size: float, cfg: SimConfig) -> float:
	return clampf(size / cfg.visit_pop_ref, cfg.visit_pull_min, cfg.visit_pull_max)


## park_mult = 1 + park_bonus * min(1, spaces_total / park_ref).
static func park_mult(spaces_total: int, cfg: SimConfig) -> float:
	return 1.0 + cfg.park_bonus * minf(1.0, float(spaces_total) / cfg.park_ref)


## V_day = round(V_base * pull * day_mult * grade_mult * visit_mult_n * park_mult * level_demand).
static func v_day(fsim: FacilitySim, size: float, weekend: bool, grade: int, park: float,
		cfg: SimConfig, visit_mult_n: float = 1.0, level_demand: float = 1.0) -> int:
	var day_mult: float = fsim.weekend_mult if weekend else 1.0
	return roundi(float(fsim.v_day) * pull(size, cfg) * day_mult * cfg.visit_grade_mult[grade]
			* visit_mult_n * park * level_demand)


## cap_w = seats * max(1, floor((to - from) / dwell)).
static func window_cap(fsim: FacilitySim, from: int, to: int) -> int:
	return fsim.visit_seats * maxi(1, (to - from) / maxi(1, fsim.dwell_min))


## V_w = min(cap_w, round(V_day * weight_w)).
static func window_visits(fsim: FacilitySim, day_visits: int, window: Dictionary) -> int:
	var from: int = int(window.get("from", 0))
	var to: int = int(window.get("to", 0))
	return mini(window_cap(fsim, from, to), roundi(float(day_visits) * float(window.get("weight", 0.0))))


## upkeep_mult = 1 + growth_rate * max(0, size - free) / 1000 * (1 - recycling_cut).
static func upkeep_mult(size: float, plants: int, cfg: SimConfig) -> float:
	var cut: float = 0.0
	if size > 0.0:
		cut = cfg.recycling_cut_max * minf(1.0, float(plants) * cfg.plant_pop / size)
	return 1.0 + cfg.growth_rate * maxf(0.0, size - cfg.growth_free_pop) / 1000.0 * (1.0 - cut)
