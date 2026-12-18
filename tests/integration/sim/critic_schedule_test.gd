extends GdUnitTestSuite
## Critic visit scheduling on a small staged tower (design/quick-specs/m6-events.md 3.6, FC1). Natural dailies run
## (tiny event_rate_scale so the random rolls stay quiet); the tier IV size gate is satisfied by a staged history
## row, then the next quarter-aligned 06:00 must schedule a visit within delay_days and a healthy trip yields
## critic_good. Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const PRESTIGE_PATH: String = "res://assets/data/prestige_tiers.json"
const TOP: int = 8
const PENT_FLOOR: int = 6
const PENT_X: int = 40
const SHAFT_X: int = 52

var _model: TowerModel
var _sim: Simulation


func _row(x0: int, x1: int, f: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x: int in range(x0, x1 + 1):
		cells.append(Vector2i(x, f))
	return cells


func _setup() -> int:
	_model = TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	_sim = UtilityOff.apply(Simulation.new(_model, SimConfig.load_from_file(SIM_PATH), PrestigeConfig.load_from_file(PRESTIGE_PATH)))
	_sim.event_config.event_rate_scale = 0.000001
	_model.funds = 5000000
	_sim.tier_state.current = 3
	_model.tier = 3
	_model.place_many("lobby", _row(0, 99, 0))
	for f: int in range(1, TOP + 1):
		_model.place_many("floor", _row(16, 97, f))
	assert_int(_model.place_shaft("lift", Vector2i(SHAFT_X, 0), TOP + 1)).is_equal(TowerModel.Result.OK)
	assert_int(_model.set_shaft_cars(_model.placement_at(Vector2i(SHAFT_X, 0)).uid, 3)).is_equal(TowerModel.Result.OK)
	assert_int(_model.place("clinic", Vector2i(60, 2))).is_equal(TowerModel.Result.OK)
	assert_int(_model.place("recycling_plant", Vector2i(70, 3))).is_equal(TowerModel.Result.OK)
	assert_int(_model.place("penthouse_critic", Vector2i(PENT_X, PENT_FLOOR))).is_equal(TowerModel.Result.OK)
	_model.tier = 3
	return _model.placement_at(Vector2i(PENT_X, PENT_FLOOR)).uid


func _to(day: int, mod: int) -> void:
	var target: int = day * _sim.config.minutes_per_day + mod
	while _sim.clock.minute < target:
		_sim.step_minute()


## The Critic Suite is a bookable hotel room: guests dirty it and only a cleaning crew restores it, so the fixture
## (no crew) restores it by hand. A dirty suite blocks scheduling (candidate() == 0), asserted in the second test.
func _clean(pent: int) -> void:
	var fs: FacilityState = _sim.facility_state(pent)
	fs.room = FacilityState.Room.CLEAN


func test_dirty_suite_blocks_scheduling() -> void:
	var pent: int = _setup()
	var day: int = (_sim.event_config.grace_quarters + 1) * _sim.events.days_per_quarter
	_to(day, 5 * 60)
	_sim.facility_state(pent).room = FacilityState.Room.DIRTY
	_sim.tier_state.history.append({"quarter": 0, "target_tier": 4, "size": 4500.0, "content": 0.8,
			"wait": 10.0, "mix": 0.7, "qualifies": false, "hold_count": 0, "build_met": false, "awarded": false})
	_to(day, 7 * 60)
	assert_int(CriticEvent.candidate(_sim)).is_equal(0)
	assert_int(_sim.events.active_of_type("critic").size()).is_equal(0)


func test_critic_visit_is_scheduled_and_a_healthy_trip_is_good() -> void:
	var pent: int = _setup()
	var dpq: int = _sim.events.days_per_quarter
	var day: int = (_sim.event_config.grace_quarters + 1) * dpq
	_to(day, 5 * 60)  # earlier quarter settlements are done; stage the tier IV size gate
	_sim.tier_state.history.append({"quarter": day / dpq - 1, "target_tier": 4, "size": 4500.0, "content": 0.8,
			"wait": 10.0, "mix": 0.7, "qualifies": false, "hold_count": 0, "build_met": false, "awarded": false})
	_clean(pent)
	assert_bool(CriticEvent.candidate(_sim) == pent).is_true()
	_to(day, 7 * 60)
	var act: Array = _sim.events.active_of_type("critic")
	assert_int(act.size()).is_equal(1)  # scheduled at the quarter-aligned 06:00
	var ev: CriticEvent = act[0] as CriticEvent
	var lo: int = int(_sim.event_config.ev("critic", "delay_days", [1, 3])[0])
	var hi: int = int(_sim.event_config.ev("critic", "delay_days", [1, 3])[1])
	assert_int(ev.visit_day).is_between(day + lo, day + hi)
	_to(ev.visit_day, 5 * 60)
	_clean(pent)  # no cleaning crew in the fixture: keep the suite clean until the critic arrives
	_to(ev.visit_day + 1, 0)
	assert_bool(ev.arrived).is_true()
	assert_float(ev.score).is_greater_equal(60.0)
	assert_str(ev.note_key).is_equal("critic_good")
	assert_bool(_sim.events.critic_good).is_true()
