extends GdUnitTestSuite
## Playtest2 B2 end to end: a commuter is hidden until its departure, enters from the street (off the lot), walks
## through the lobby, waits for and rides the lift, walks to its floor and sits at the desk. Real data, real clock
## at the default speed, stepped by Simulation.advance(). Behaviour only: no funds, ratings or timings of the balance are pinned.
## Story type: Integration (BLOCKING).

const PaceWorld := preload("res://tests/integration/pace/pace_world.gd")
const FRAME: float = 1.0 / 20.0
const MAX_GAME_MINUTES: int = 2880  ## Upper bound only: the run stops at the first complete trip
const WANTED: Array[Person.State] = [Person.State.WALKING, Person.State.LIFT_WAIT, Person.State.LIFT_RIDE,
		Person.State.WALKING, Person.State.USING]

var _w: RefCounted
var _trace: Array = []  ## [uid, state, x, floor_pos, floor_index, t] per observed frame of the followed person
var _followed: int = 0
var _hidden_before: bool = false
var _lot: float = 0.0


func before() -> void:
	_w = PaceWorld.new()
	_w.build()
	_lot = float(TowerGrid.LOT_CELLS)
	_run_until_trip_done()


## Steps the sim and watches every person; follows the first one whose collapsed states contain a full lift trip.
func _run_until_trip_done() -> void:
	var sim: Simulation = _w.sim
	var seqs: Dictionary = {}  # uid -> collapsed state list
	var traces: Dictionary = {}
	var hidden: Dictionary = {}  # uid -> was seen OFFSITE (absent from people_views) before first onsite frame
	var first_x: Dictionary = {}
	var skip: Dictionary = {}  # uid -> already mid-trip when first seen (a queue left over from the evening)
	# People already visible when the window opens left home before it (arrive-by departures start earlier than 07:50),
	# so their first frame is mid-street or in the lot by construction: their start was never observed. Do not follow them.
	for uid: int in sim._persons:
		if sim.person_view(uid).state != Person.State.OFFSITE:
			skip[uid] = true
			hidden[uid] = false
			traces[uid] = []
			seqs[uid] = []
	var frames: int = ceili(float(MAX_GAME_MINUTES) / sim.clock.minutes_per_real_second() / FRAME)
	for i: int in range(frames):
		sim.advance(FRAME)
		_w.t += FRAME
		for uid: int in sim._persons:
			var v: PersonView = sim.person_view(uid)
			if not traces.has(uid):
				traces[uid] = []
				seqs[uid] = []
				hidden[uid] = false
			if v.state == Person.State.OFFSITE:
				# Off site: the next onsite frame is a fresh departure whose start IS observed (a new cycle).
				# Needed because every worker is already en route at 07:50 (arrive-by departures run earlier).
				hidden[uid] = true
				skip.erase(uid)
				(seqs[uid] as Array).clear()
				(traces[uid] as Array).clear()
				continue
			var seq: Array = seqs[uid]
			if skip.has(uid):
				continue
			if seq.is_empty():
				first_x[uid] = v.x
				if v.state != Person.State.WALKING:  # not a fresh street arrival: follow someone else
					skip[uid] = true
					continue
			if seq.is_empty() or seq[seq.size() - 1] != v.state:
				seq.append(v.state)
			(traces[uid] as Array).append([uid, v.state, v.x, v.floor_pos, v.floor_index, _w.t])
			if _has_trip(seq):
				_followed = uid
				_trace = traces[uid]
				_hidden_before = hidden[uid]
				return


## True when `seq` contains WANTED as an ordered subsequence.
func _has_trip(seq: Array) -> bool:
	var k: int = 0
	for s: Variant in seq:
		if k < WANTED.size() and s == WANTED[k]:
			k += 1
	return k == WANTED.size()


func test_commuter_completes_street_lobby_lift_desk_trip() -> void:
	assert_int(_followed).is_greater(0)
	var seq: Array = []
	for r: Array in _trace:
		if seq.is_empty() or seq[seq.size() - 1] != r[1]:
			seq.append(r[1])
	assert_bool(_has_trip(seq)).is_true()
	assert_int(seq[0]).is_equal(Person.State.WALKING)  # the first thing seen is a walk in, never a desk or a car


func test_commuter_is_hidden_before_departure_and_first_seen_off_lot() -> void:
	assert_int(_followed).is_greater(0)
	assert_bool(_hidden_before).is_true()  # absent from people_views() until the departure offset elapsed
	var x0: float = _trace[0][2]
	assert_bool(x0 < 0.0 or x0 > _lot).is_true()  # never pops in on the lot or at the lobby door
	var p: Person = _w.sim._persons[_followed] as Person
	assert_bool(p.home_floor >= 1).is_true()


func test_commuter_walk_never_jumps_and_reaches_the_lobby() -> void:
	var stride: float = _w.sim.config.walk_speed * _w.sim.clock.minutes_per_real_second() * FRAME  # cells per frame at the run speed
	var entered_lot: bool = false
	for i: int in range(1, _trace.size()):
		var a: Array = _trace[i - 1]
		var b: Array = _trace[i]
		if a[1] == Person.State.WALKING and b[1] == Person.State.WALKING and is_equal_approx(a[3], b[3]):
			assert_float(absf(b[2] - a[2])).is_less_equal(stride * 1.05 + 0.0001)
		if b[1] == Person.State.WALKING and b[2] >= 0.0 and b[2] <= _lot:
			entered_lot = true
	assert_bool(entered_lot).is_true()


func test_commuter_rides_lift_to_its_home_floor_and_sits_there() -> void:
	var p: Person = _w.sim._persons[_followed] as Person
	var last: Array = _trace[_trace.size() - 1]
	assert_int(last[1]).is_equal(Person.State.USING)
	assert_float(last[3]).is_equal_approx(float(p.home_floor), 0.001)
	var rode_to: float = -1.0
	for r: Array in _trace:
		if r[1] == Person.State.LIFT_RIDE:
			rode_to = r[3]
	assert_float(rode_to).is_greater(0.0)
	assert_float(absf(rode_to - float(p.home_floor))).is_less_equal(0.001)  # alights on the floor of the desk
