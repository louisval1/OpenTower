class_name PowerCutEvent
extends EventRecord
## Power cut (spec m6 3.4, FD1). A brownout warning, then an outage: lift cars freeze, escalators drop to stairs
## speed and the lights dim (`Simulation.power_out()` / `power_dim_factor()`). A reachable Plant Room removes the
## outage (fuel cost), a generator order ends it `generator_arrival_min` after the order (ordering during the warning
## gives zero outage). Handled = outage minutes <= `handled_max_min`; otherwise the tenants' rebate is booked as a loss.

const TYPE: String = "power_cut"
const ORDER_GENERATOR: String = "hire_generator"

var outage_start: int = 0  ## Minute the outage begins (end of the warning).
var outage_end: int = 0  ## Minute the outage ends without a generator.
var generator_min: int = -1  ## Minute the generator is ready (-1 not hired).
var outage_on: bool = false
var outage_minutes: int = 0


static func register(dir: EventDirector) -> void:
	dir.register_kind(TYPE, func() -> EventRecord: return PowerCutEvent.new())


## FD1: rebate for an unmitigated outage = fraction x one day of income (last quarter income / 4).
static func outage_loss(cfg: EventConfig, quarter_income: int, days_per_quarter: int = -1) -> int:
	if days_per_quarter < 0:
		days_per_quarter = EventDirector.configured_days_per_quarter()
	return roundi(cfg.ev_float(TYPE, "unmitigated_loss_day_frac") * float(quarter_income) / float(maxi(days_per_quarter, 1)))


func on_start(_sim: Simulation, dir: EventDirector) -> void:
	floor_index = 0
	outage_start = start_min + dir.config.ev_int(TYPE, "warning_min")
	outage_end = outage_start + dir.config.ev_int(TYPE, "outage_min")
	deadline_min = outage_start


func on_minute(sim: Simulation, dir: EventDirector, now: int) -> void:
	if not outage_on:
		if now < outage_start:
			return
		if sim.has_plant_room():  # a Plant Room finished before the outage counts (edge 11)
			dir.charge(sim, self, dir.config.ev_int(TYPE, "plant_fuel_cost"), false)
			dir.end_event(sim, self, HANDLED, now, "backup_holds")
			return
		if generator_min >= 0 and generator_min <= outage_start:
			dir.end_event(sim, self, HANDLED, now, "generator_in_time")
			return
		outage_on = true
		sim.set_power_out(true)
		deadline_min = outage_end
		dir.set_phase(self, Phase.ACTIVE, now)
		return
	sim.set_power_out(true)  # idempotent; re-applies after a load
	var end_at: int = outage_end
	if generator_min >= 0:
		end_at = mini(end_at, generator_min)
	if now >= end_at:
		outage_minutes = now - outage_start
		if outage_minutes <= dir.config.ev_int(TYPE, "handled_max_min"):
			dir.end_event(sim, self, HANDLED, now, "generator" if generator_min >= 0 else "outage_short")
			return
		var income: int = 0
		for v: Variant in sim.income_last_q.values():
			income += int(v)
		dir.charge(sim, self, outage_loss(dir.config, income, sim.config.days_per_quarter), true)
		dir.end_event(sim, self, LOST, now, "outage_rebates")


func on_order(sim: Simulation, dir: EventDirector, order_id: String, now: int) -> bool:
	var cfg: EventConfig = dir.config
	if order_id != ORDER_GENERATOR or generator_min >= 0:
		return false
	var cost: int = cfg.ev_int(TYPE, "generator_cost")
	if sim.model.funds - cost < cfg.funds_floor:
		return false  # refused: would pass the funds floor (edge 9)
	dir.charge(sim, self, cost, false)
	generator_min = now + cfg.ev_int(TYPE, "generator_arrival_min")
	if now < outage_start:
		generator_min = mini(generator_min, outage_start)  # ordered in the warning: zero outage
	return true


func on_end(sim: Simulation, _dir: EventDirector) -> void:
	if outage_on:
		outage_on = false
		sim.set_power_out(false)


func extra_to_dict() -> Dictionary:
	return {"outage_start": outage_start, "outage_end": outage_end, "generator_min": generator_min,
			"outage_on": outage_on, "outage_minutes": outage_minutes}


func extra_from_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, ["outage_start", "outage_end", "generator_min", "outage_minutes"]) or not StateIO.has_bool(d, "outage_on"):
		return false
	outage_start = int(d["outage_start"])
	outage_end = int(d["outage_end"])
	generator_min = int(d["generator_min"])
	outage_on = d["outage_on"]
	outage_minutes = int(d["outage_minutes"])
	return true
