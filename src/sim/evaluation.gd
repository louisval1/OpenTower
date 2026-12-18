class_name Evaluation
extends RefCounted
## Spec F4: quarterly facility grading and the red streak.


## score = w_stress * (100 - A) + w_service * 100 * (completed / scheduled).
## `svc_pen` (utilities stage B) is subtracted from the service points (100 * service) before the blend, floor 0.
static func score(stress_avg: float, completed: int, scheduled: int, cfg: SimConfig, svc_pen: float = 0.0) -> float:
	var service: float = float(completed) / float(scheduled) if scheduled > 0 else 0.0
	if svc_pen > 0.0:
		return cfg.w_stress * (100.0 - stress_avg) + cfg.w_service * maxf(100.0 * service - svc_pen, 0.0)
	return cfg.w_stress * (100.0 - stress_avg) + cfg.w_service * 100.0 * service


## Grade for a score (green >= green_min, amber >= amber_min, else red).
static func grade_for_score(value: float, cfg: SimConfig) -> FacilityState.Grade:
	if value >= cfg.green_min:
		return FacilityState.Grade.GREEN
	if value >= cfg.amber_min:
		return FacilityState.Grade.AMBER
	return FacilityState.Grade.RED


## Grades one facility from its quarter counters and stores the result in last_*.
## Does not touch the streak. Returns the grade (GREY below min_samples).
static func evaluate(fs: FacilityState, is_snack_bar: bool, cfg: SimConfig, stress_add: float = 0.0,
		svc_pen: float = 0.0) -> FacilityState.Grade:
	var n: int = fs.served + fs.turned_away if is_snack_bar else fs.samples
	if n < cfg.min_samples:
		fs.last_score = 0.0
		fs.last_stress_avg = 0.0
		fs.last_service = 0.0
		return FacilityState.Grade.GREY
	var avg: float
	var completed: int
	var scheduled: int
	if is_snack_bar:
		avg = fs.visit_stress_sum / fs.served if fs.served > 0 else 0.0
		completed = fs.served
		scheduled = n
	else:
		avg = fs.peak_sum / fs.samples
		completed = fs.completed
		scheduled = fs.scheduled
	avg += stress_add
	fs.last_stress_avg = avg
	fs.last_service = float(completed) / float(scheduled) if scheduled > 0 else 0.0
	fs.last_score = score(avg, completed, scheduled, cfg, svc_pen)
	return grade_for_score(fs.last_score, cfg)


## Hotel room grade (FH3): A = mean daily peak stress of its guests, service = completed stays /
## (booked + lost nights); grey below hotel_min_samples successful rolls this quarter.
static func evaluate_hotel(fs: FacilityState, cfg: SimConfig, stress_add: float = 0.0, svc_pen: float = 0.0) -> FacilityState.Grade:
	if fs.rolls_ok < cfg.hotel_min_samples:
		fs.last_score = 0.0
		fs.last_stress_avg = 0.0
		fs.last_service = 0.0
		return FacilityState.Grade.GREY
	var avg: float = fs.peak_sum / fs.samples if fs.samples > 0 else 0.0
	var scheduled: int = fs.booked_nights + fs.lost_nights
	avg += stress_add
	fs.last_stress_avg = avg
	fs.last_service = float(fs.completed_stays) / float(scheduled) if scheduled > 0 else 0.0
	fs.last_score = score(avg, fs.completed_stays, scheduled, cfg, svc_pen)
	return grade_for_score(fs.last_score, cfg)


## Visit facility grade (spec m5 3.5): A = mean daily peak stress of its visitors, service = served /
## wanted visits; grey below min_samples_visits wanted visits this quarter.
static func evaluate_visit(fs: FacilityState, cfg: SimConfig, stress_add: float = 0.0, svc_pen: float = 0.0) -> FacilityState.Grade:
	if fs.wanted < cfg.min_samples_visits:
		fs.last_score = 0.0
		fs.last_stress_avg = 0.0
		fs.last_service = 0.0
		return FacilityState.Grade.GREY
	var avg: float = fs.peak_sum / fs.samples if fs.samples > 0 else 0.0
	avg += stress_add
	fs.last_stress_avg = avg
	fs.last_service = float(fs.visits_served) / float(fs.wanted)
	fs.last_score = score(avg, fs.visits_served, fs.wanted, cfg, svc_pen)
	return grade_for_score(fs.last_score, cfg)


## Updates the red streak for a grade (+1 red, reset on green/amber, unchanged on grey).
## Returns true when the streak reached red_quarters_to_leave.
static func apply_streak(fs: FacilityState, grade: FacilityState.Grade, cfg: SimConfig) -> bool:
	match grade:
		FacilityState.Grade.RED:
			fs.red_streak += 1
		FacilityState.Grade.GREEN, FacilityState.Grade.AMBER:
			fs.red_streak = 0
	return fs.red_streak >= cfg.red_quarters_to_leave
