extends GdUnitTestSuite
## Real-time pace fixes (playtest2 B1/B2). B1: SimClock.time_minutes() is monotonic and continuous across a
## minute rollover, so moving figures never snap back one minute. B2: an arrival is not in people_views()
## until its departure jitter offset has elapsed. Story type: Logic (BLOCKING).

const TPM: int = 60


func _clock() -> SimClock:
	var clock := SimClock.new(SimFixtures.make_config())
	clock.ticks_per_minute = TPM
	return clock


## Runs one tick the way Simulation.step_tick does (the first tick of a minute opens it).
func _tick(clock: SimClock) -> void:
	if clock.at_minute_start():
		clock.step()
	clock.tick_done()


func test_time_minutes_is_monotonic_across_minute_rollover() -> void:
	var clock: SimClock = _clock()
	_tick(clock)  # the very first tick opens the first minute (a one-off step from the initial state)
	var prev: float = clock.time_minutes()
	var start_minute: int = clock.minute
	for frame: int in range(600):  # several game minutes, 60 fps
		for i: int in range(clock.advance(1.0 / 60.0)):
			_tick(clock)
			var t_tick: float = clock.time_minutes()  # sampled after every tick, incl. the finished-minute state
			assert_float(t_tick).is_greater_equal(prev)
			prev = t_tick
		var t: float = clock.time_minutes()
		assert_float(t).is_greater_equal(prev)
		assert_float(t - prev).is_less(2.0 * clock.minutes_per_real_second() / 60.0)  # no jump, forward or back
		prev = t
	assert_int(clock.minute).is_greater_equal(start_minute + 1)


func test_finished_minute_reads_as_next_minute_start() -> void:
	var clock: SimClock = _clock()
	for i: int in range(TPM):
		_tick(clock)
	var end_of_minute: float = clock.time_minutes()
	_tick(clock)  # opens the next minute and runs its first tick
	assert_float(end_of_minute).is_equal_approx(float(clock.minute), 0.0001)
	assert_float(clock.time_minutes()).is_equal_approx(float(clock.minute) + 1.0 / TPM, 0.0001)


func test_walker_position_does_not_snap_back_at_rollover() -> void:
	var sim := PeopleSynth.make_sim()
	PeopleSynth.fill(sim, 2)
	var p: Person = sim._persons[1] as Person
	var m0: float = float(sim.clock.minute)
	var trip := Person.Trip.new()
	trip.add(Person.State.WALKING, m0 - 1.0, m0 + 3.0, 0, 100.0, 20.0)  # spans the rollover
	p.trip = trip
	p.loc = Person.Loc.HOME
	sim.clock.ticks_per_minute = TPM
	var prev_x: float = INF
	for i: int in range(TPM * 2):
		_tick(sim.clock)
		var x: float = sim.person_view(1).x
		assert_float(x).is_less_equal(prev_x)  # walks left only; never back to the right
		prev_x = x


func test_arrival_hidden_until_departure_offset_elapsed() -> void:
	var sim := PeopleSynth.make_sim()
	PeopleSynth.fill(sim, 2)
	var p: Person = sim._persons[1] as Person
	var now: float = sim.clock.time_minutes()
	var trip := Person.Trip.new()
	trip.add(Person.State.WALKING, now + 0.5, now + 2.0, 0, 128.0, 60.0)
	p.trip = trip
	p.loc = Person.Loc.OFFSITE
	var ids: Array[int] = []
	for v: PersonView in sim.people_views():
		ids.append(v.uid)
	assert_array(ids).not_contains([1])
	var rows := PackedFloat32Array()
	sim.people_view_rows_scan(Rect2(-1000.0, -1000.0, 4000.0, 4000.0), rows)
	var row_ids: Array[int] = []
	for i: int in range(rows.size() / Simulation.VIEW_ROW_STRIDE):
		row_ids.append(int(rows[i * Simulation.VIEW_ROW_STRIDE + 5]))
	assert_array(row_ids).not_contains([1])
	# Once the offset has elapsed the figure appears at the street edge.
	sim.clock.ticks_per_minute = 1
	sim.clock.ticks_done = 1
	sim.clock.minute = int(now) + 1  # time_minutes() = now_int + 2 > trip start
	var shown: Array[int] = []
	for v: PersonView in sim.people_views():
		shown.append(v.uid)
	assert_array(shown).contains([1])
