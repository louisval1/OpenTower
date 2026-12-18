extends GdUnitTestSuite
## Default-speed pace (design/quick-specs/two-clock-pace.md): at the default speed a game day lasts
## real_seconds_per_day / default_speed real seconds, people walk the pace walk_cells_per_s, local lifts take
## lift_floor_s per floor and door_s per door half. Values come from the shipped data and are measured through the
## real Simulation.advance() loop with 60 fps frames. Story type: Integration (BLOCKING).

const PaceWorld := preload("res://tests/integration/pace/pace_world.gd")
const RUN_GAME_MINUTES: int = 60
const MIN_WALK_RUN_S: float = 0.5  ## Only unbroken walks at least this long (real seconds) are timed.
const FRAME_GAME_S_SLACK: float = 1.0 / 60.0  ## one 60 fps frame, in real seconds (times g = game s)
const PACE_TOL: float = 0.05  ## Relative tolerance on measured rates (one 60 fps frame is ~1 tick at the default speed)

var _w: RefCounted
var _walks: Array = []  ## [seconds, cells] of each unbroken WALKING run on one floor
var _moves: Array = []  ## [floors travelled, seconds] per lift MOVING run
var _door_runs: Array = []  ## seconds per DOORS_OPENING / DOORS_CLOSING run
var _minutes_elapsed: int = 0
var _real_elapsed: float = 0.0
var _max_idle_walk_s: float = 0.0  ## Longest stretch a figure reports WALKING without moving (after arriving)


func before() -> void:
	_w = PaceWorld.new()
	_w.build()
	_run()


func _run() -> void:
	var sim: Simulation = _w.sim
	var car: LiftCar = _w.shaft.cars[0]
	var start_minute: int = sim.clock.minute
	var run: Dictionary = {}  # uid -> [t0, x0, last_x, floor_pos, dist]
	var idle_since: Dictionary = {}  # uid -> real time the WALKING figure stopped moving
	var car_state: int = car.state
	var prev_state: int = -1
	var car_t0: float = -1.0  ## < 0: the first state began before the run, so its duration is unknown
	var car_floor0: int = car.floor
	var frames: int = ceili(float(RUN_GAME_MINUTES) / _w.sim.clock.minutes_per_real_second() * 60.0)
	for i: int in range(frames):
		_w.frame()
		var seen: Dictionary = {}
		for v: PersonView in sim.people_views():
			if v.state != Person.State.WALKING:
				continue
			seen[v.uid] = true
			var r: Array = run.get(v.uid, [])
			if r.is_empty() or not is_equal_approx(r[3], v.floor_pos):
				if not r.is_empty():
					_close_walk(r, _w.t)
				run[v.uid] = [_w.t, v.x, v.x, v.floor_pos, 0.0, _w.t]
			else:
				var moved: float = absf(v.x - r[2])
				if moved > 0.0:
					idle_since.erase(v.uid)
				elif r[4] > 0.0:
					if not idle_since.has(v.uid):
						idle_since[v.uid] = _w.t
					_max_idle_walk_s = maxf(_max_idle_walk_s, _w.t - idle_since[v.uid])
				# A walk is timed while the figure moves; a stopped figure ends the timed run.
				if moved > 0.0:
					r[4] += moved
					r[2] = v.x
					r[5] = _w.t
		for uid: int in run.keys():
			if not seen.has(uid):
				_close_walk(run[uid], _w.t)
				run.erase(uid)
		if car.state != car_state:
			var dur: float = _w.t - car_t0
			if car_t0 < 0.0:
				pass
			elif car_state == LiftCar.State.MOVING:
				_moves.append([absi(car.floor - car_floor0), dur])
			elif (car_state == LiftCar.State.DOORS_OPENING and car.state == LiftCar.State.LOADING \
					and prev_state != LiftCar.State.DOORS_CLOSING) \
					or (car_state == LiftCar.State.DOORS_CLOSING and car.state != LiftCar.State.DOORS_OPENING):
				_door_runs.append(dur)  # whole half-cycles only: a door that reverses mid-close, or opens again from a close, is shorter
			prev_state = car_state
			car_state = car.state
			car_t0 = _w.t
			car_floor0 = car.floor
	_minutes_elapsed = sim.clock.minute - start_minute
	_real_elapsed = _w.t


func _close_walk(r: Array, _t_end: float) -> void:
	var secs: float = r[5] - r[0]  # first frame to the last frame the figure moved
	if secs >= MIN_WALK_RUN_S:
		_walks.append([secs, r[4]])


## Game seconds per real second at the current (default) speed.
func _game_s_per_real_s() -> float:
	return _w.sim.clock.minutes_per_real_second() * 60.0


func test_game_day_lasts_real_seconds_per_day_over_default_speed() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(PaceWorld.SIM_PATH)
	assert_int(_w.sim.clock.speed).is_equal(cfg.default_speed)
	var day_real_s: float = float(cfg.minutes_per_day) / _w.sim.clock.minutes_per_real_second()
	assert_float(day_real_s).is_equal_approx(cfg.real_seconds_per_day / float(cfg.default_speed), 0.000001)
	# And the loop really delivers that rate: RUN_GAME_MINUTES whole minutes in the matching real time.
	assert_int(_minutes_elapsed).is_equal(RUN_GAME_MINUTES)
	assert_float(_real_elapsed).is_equal_approx(float(RUN_GAME_MINUTES) / _w.sim.clock.minutes_per_real_second(), 0.05)


func test_walkers_cover_pace_cells_per_real_second() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(PaceWorld.SIM_PATH)
	var expected: float = cfg.walk_speed * _w.sim.clock.minutes_per_real_second()
	assert_array(_walks).is_not_empty()  # the run must contain real walks, or this test proves nothing
	for w: Array in _walks:
		assert_float(w[1] / w[0]).is_equal_approx(expected, expected * PACE_TOL)


func test_lift_takes_floor_seconds_per_floor() -> void:
	var lc: LiftConfig = _w.sim.lifts.cfg
	var g: float = _game_s_per_real_s()
	assert_float(lc.floor_s()).is_greater(0.0)
	assert_array(_moves).is_not_empty()
	for m: Array in _moves:
		assert_int(m[0]).is_greater(0)
		# Motion runs in step_seconds ticks and is timed per 60 fps frame: within one tick plus one frame (game s).
		var measured_game_s: float = float(m[1]) * g
		assert_float(absf(measured_game_s - float(m[0]) * lc.floor_s())).is_less_equal(float(lc.step_seconds) + FRAME_GAME_S_SLACK * g)


func test_lift_doors_take_door_seconds_each_way() -> void:
	var lc: LiftConfig = _w.sim.lifts.cfg
	var g: float = _game_s_per_real_s()
	assert_float(lc.door_s()).is_greater(0.0)
	assert_array(_door_runs).is_not_empty()
	for d: float in _door_runs:
		# Doors run a whole number of ticks (door_steps), timed per frame.
		assert_float(d * g).is_equal_approx(float(lc.door_steps * lc.step_seconds), float(lc.step_seconds) + FRAME_GAME_S_SLACK * g)
		assert_float(float(lc.door_steps * lc.step_seconds)).is_equal_approx(lc.door_s(), float(lc.step_seconds))


func test_shipped_pace_numbers_are_the_design_values() -> void:
	# The design numbers themselves (two-clock pace, default speed): changing them is a design decision, so pin
	# them once, in screen units (per real second at the default speed).
	var lc: LiftConfig = _w.sim.lifts.cfg
	var mpr: float = _w.sim.clock.minutes_per_real_second()
	var g: float = mpr * 60.0
	assert_int(_w.sim.config.default_speed).is_equal(4)
	assert_float(_w.sim.config.real_seconds_per_day).is_equal(1200.0)
	assert_float(mpr).is_equal_approx(4.8, 0.000001)
	assert_float(_w.sim.config.walk_speed * mpr).is_equal_approx(18.75, 0.001)
	assert_float(lc.floor_s() / g).is_equal_approx(1.0 / 6.0, 0.0001)
	assert_float(lc.door_s() / g).is_equal_approx(0.2666667, 0.0001)


func test_arrived_walker_does_not_keep_walking_in_place() -> void:
	# A figure that has reached its destination must leave the WALKING state (it would play the walk cycle on the
	# spot). Allow a few frames for the tick that ends the trip.
	assert_float(_max_idle_walk_s).is_less_equal(0.1)
