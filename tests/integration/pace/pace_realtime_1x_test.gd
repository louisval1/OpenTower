extends GdUnitTestSuite
## Real-time pace at 1x (realtime-pace-architecture.md): 1 game minute = 60 real seconds, people walk 75 cells per
## game minute, local lifts take 2.5 s per floor and 4 s per door cycle half. Values are read from the shipped data
## and measured through the real Simulation.advance() loop with 60 fps frames. Story type: Integration (BLOCKING).

const PaceWorld := preload("res://tests/integration/pace/pace_world.gd")
const RUN_GAME_MINUTES: int = 16
const MIN_WALK_RUN_S: float = 20.0  ## Only unbroken walks at least this long (real seconds) are timed.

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
	var car_t0: float = 0.0
	var car_floor0: int = car.floor
	var frames: int = RUN_GAME_MINUTES * 60 * 60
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
			if car_state == LiftCar.State.MOVING:
				_moves.append([absi(car.floor - car_floor0), dur])
			elif car_state == LiftCar.State.DOORS_OPENING or car_state == LiftCar.State.DOORS_CLOSING:
				_door_runs.append(dur)
			car_state = car.state
			car_t0 = _w.t
			car_floor0 = car.floor
	_minutes_elapsed = sim.clock.minute - start_minute
	_real_elapsed = _w.t


func _close_walk(r: Array, _t_end: float) -> void:
	var secs: float = r[5] - r[0]  # first frame to the last frame the figure moved
	if secs >= MIN_WALK_RUN_S:
		_walks.append([secs, r[4]])


func test_one_game_minute_takes_sixty_real_seconds_at_1x() -> void:
	assert_float(_w.sim.clock.minutes_per_real_second()).is_equal_approx(1.0 / 60.0, 0.000001)
	assert_int(_minutes_elapsed).is_equal(RUN_GAME_MINUTES)
	assert_float(_real_elapsed).is_equal_approx(float(RUN_GAME_MINUTES) * 60.0, 0.1)


func test_walkers_cover_walk_speed_cells_per_game_minute() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(PaceWorld.SIM_PATH)
	assert_array(_walks).is_not_empty()  # the run must contain real walks, or this test proves nothing
	for w: Array in _walks:
		var cells_per_game_minute: float = w[1] / (w[0] / 60.0)
		assert_float(cells_per_game_minute).is_equal_approx(cfg.walk_speed, cfg.walk_speed * 0.02)


func test_lift_takes_floor_seconds_per_floor() -> void:
	var lc: LiftConfig = _w.sim.lifts.cfg
	assert_float(lc.floor_s()).is_greater(0.0)
	assert_array(_moves).is_not_empty()
	for m: Array in _moves:
		assert_int(m[0]).is_greater(0)
		# Motion runs in 1 s ticks, so a run is the exact time rounded up to a whole tick, within one tick.
		assert_float(absf(m[1] - float(m[0]) * lc.floor_s())).is_less_equal(float(lc.step_seconds) + 0.05)


func test_lift_doors_take_door_seconds_each_way() -> void:
	var lc: LiftConfig = _w.sim.lifts.cfg
	assert_float(lc.door_s()).is_greater(0.0)
	assert_array(_door_runs).is_not_empty()
	for d: float in _door_runs:
		assert_float(d).is_equal_approx(lc.door_s(), 0.05)


func test_shipped_pace_numbers_are_the_design_values() -> void:
	# The design numbers themselves (pace architecture): changing them is a design decision, so pin them once.
	var lc: LiftConfig = _w.sim.lifts.cfg
	assert_float(_w.sim.config.walk_speed).is_equal(75.0)
	assert_float(lc.floor_s()).is_equal(2.5)
	assert_float(lc.door_s()).is_equal(4.0)


func test_arrived_walker_does_not_keep_walking_in_place() -> void:
	# A figure that has reached its destination must leave the WALKING state (it would play the walk cycle on the
	# spot). Allow a couple of seconds for the tick that ends the trip.
	assert_float(_max_idle_walk_s).is_less_equal(2.0)
