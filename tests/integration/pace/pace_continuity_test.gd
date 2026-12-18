extends GdUnitTestSuite
## Playtest2 B1: figures never snap back or jump at a game-minute rollover. One real tower is stepped at 1x for many
## minute rollovers with 60 fps frames; every frame each visible person is compared to its previous frame.
## Story type: Integration (BLOCKING).

const PaceWorld := preload("res://tests/integration/pace/pace_world.gd")
const RUN_GAME_MINUTES: int = 15
const SLACK: float = 1.05

var _w: RefCounted
var _rollovers: int = 0
var _frames_compared: int = 0
var _worst_step: float = 0.0  ## Largest same-floor walking x step in one frame
var _reversals: int = 0  ## Walkers whose direction flipped without a state change
var _jumps: int = 0  ## Frames where a non-walking person moved in x on the same floor
var _clock_back: int = 0  ## Frames where time_minutes() went backwards
var _lift_wait_rides: int = 0  ## Lift riders seen (proves the run includes lift waits and rides)


func before() -> void:
	_w = PaceWorld.new()
	_w.build()
	_run()


func _run() -> void:
	var sim: Simulation = _w.sim
	var prev: Dictionary = {}  # uid -> [state, x, floor_pos, dir]
	var pm: int = sim.clock.minute
	var pt: float = sim.clock.time_minutes()
	for i: int in range(RUN_GAME_MINUTES * 60 * 60):
		_w.frame()
		if sim.clock.minute != pm:
			_rollovers += 1
			pm = sim.clock.minute
		var tm: float = sim.clock.time_minutes()
		if tm < pt:
			_clock_back += 1
		pt = tm
		var seen: Dictionary = {}
		for v: PersonView in sim.people_views():
			seen[v.uid] = true
			if v.state == Person.State.LIFT_WAIT or v.state == Person.State.LIFT_RIDE:
				_lift_wait_rides += 1
			var p: Array = prev.get(v.uid, [])
			var dir: int = 0
			if not p.is_empty() and p[0] == v.state and is_equal_approx(p[2], v.floor_pos):
				_frames_compared += 1
				var dx: float = v.x - p[1]
				dir = signi(int(roundf(dx * 100000.0)))
				if v.state == Person.State.WALKING:
					_worst_step = maxf(_worst_step, absf(dx))
					if dir != 0 and p[3] != 0 and dir != p[3]:
						_reversals += 1
				elif v.state != Person.State.CLIMBING and absf(dx) > 0.0001:
					_jumps += 1
				if dir == 0:
					dir = p[3]
			prev[v.uid] = [v.state, v.x, v.floor_pos, dir]
		for uid: int in prev.keys():
			if not seen.has(uid):
				prev.erase(uid)


func test_run_covers_many_minute_rollovers() -> void:
	assert_int(_rollovers).is_greater_equal(RUN_GAME_MINUTES - 1)
	assert_int(_frames_compared).is_greater(1000)


func test_clock_render_time_never_goes_backwards() -> void:
	assert_int(_clock_back).is_equal(0)


func test_walkers_never_exceed_one_stride_per_frame() -> void:
	var stride: float = _w.sim.config.walk_speed * _w.sim.clock.minutes_per_real_second() * PaceWorld.FRAME  # cells per frame at the run speed
	assert_float(_worst_step).is_greater(0.0)
	assert_float(_worst_step).is_less_equal(stride * SLACK)


func test_walkers_never_reverse_direction_at_rollover() -> void:
	assert_int(_reversals).is_equal(0)


func test_waiting_and_riding_figures_do_not_slide_sideways() -> void:
	assert_int(_lift_wait_rides).is_greater(0)
	assert_int(_jumps).is_equal(0)
