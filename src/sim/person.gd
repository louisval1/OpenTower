class_name Person
extends RefCounted
## One simulated person: a cheap record. There is no per-frame logic; trips are computed once
## as a list of timed segments and the view interpolates from the clock.

enum State { WALKING, CLIMBING, QUEUING, USING, OFFSITE, LIFT_WAIT, LIFT_RIDE }
enum Loc { OFFSITE, HOME }  ## Where the person is when no trip is active.

## One timed piece of a trip. `fac_uid` is the placement the piece depends on (0 = none).
class Seg extends RefCounted:
	var kind: Person.State = Person.State.WALKING
	var t0: float = 0.0
	var t1: float = 0.0
	var floor_index: int = 0
	var floor_to: int = 0
	var x0: float = 0.0
	var x1: float = 0.0
	var fac_uid: int = 0

	## Save data (JSON safe).
	func to_dict() -> Dictionary:
		return {"kind": int(kind), "t0": t0, "t1": t1, "floor": floor_index, "floor_to": floor_to,
				"x0": x0, "x1": x1, "fac": fac_uid}

	## Builds a segment from `to_dict()` data; null when malformed.
	static func from_dict(d: Dictionary) -> Seg:
		if not StateIO.nums(d, ["kind", "t0", "t1", "floor", "floor_to", "x0", "x1", "fac"]):
			return null
		var k: int = int(d["kind"])
		if k < 0 or k > int(Person.State.LIFT_RIDE):
			return null
		var s := Seg.new()
		s.kind = k as Person.State
		s.t0 = float(d["t0"])
		s.t1 = float(d["t1"])
		s.floor_index = int(d["floor"])
		s.floor_to = int(d["floor_to"])
		s.x0 = float(d["x0"])
		s.x1 = float(d["x1"])
		s.fac_uid = int(d["fac"])
		return s

## A planned trip (possibly several phases, e.g. lunch) as consecutive segments.
class Trip extends RefCounted:
	var segs: Array[Seg] = []
	var phase_crowd: float = 0.0  ## Weighted crowd excess C of the current phase.

	func add(kind: Person.State, t0: float, t1: float, floor_index: int, x0: float, x1: float,
			fac_uid: int = 0, floor_to: int = -1) -> void:
		var s := Seg.new()
		s.kind = kind
		s.t0 = t0
		s.t1 = t1
		s.floor_index = floor_index
		s.floor_to = floor_index if floor_to < 0 else floor_to
		s.x0 = x0
		s.x1 = x1
		s.fac_uid = fac_uid
		segs.append(s)

	## Save data (JSON safe).
	func to_dict() -> Dictionary:
		var rows: Array = []
		for s: Seg in segs:
			rows.append(s.to_dict())
		return {"segs": rows, "phase_crowd": phase_crowd}

	## Builds a trip from `to_dict()` data; null when malformed.
	static func from_dict(d: Dictionary) -> Trip:
		if not StateIO.has_arr(d, "segs") or not StateIO.nums(d, ["phase_crowd"]):
			return null
		var t := Trip.new()
		for row: Variant in d["segs"]:
			if not (row is Dictionary):
				return null
			var sg: Seg = Seg.from_dict(row as Dictionary)
			if sg == null:
				return null
			t.segs.append(sg)
		t.phase_crowd = float(d["phase_crowd"])
		return t

	func end_time() -> float:
		return segs[segs.size() - 1].t1 if not segs.is_empty() else 0.0

	## Segment active at time t (first before the start, last after the end).
	func segment_at(t: float) -> Seg:
		for s: Seg in segs:
			if t < s.t1:
				return s
		return segs[segs.size() - 1]

var uid: int = 0
var role: String = ""
var home_uid: int = 0  ## Placement uid of the office/apartment.
var home_floor: int = 0
var home_x: float = 0.0  ## Use slot x inside the home facility.
var lane: int = 0
var loc: Loc = Loc.OFFSITE
var stress: float = 0.0
var rest_since: float = 0.0  ## Minute from which recovery has not been applied yet.
var rest_rate_per_hour: float = 0.0
var trip: Trip = null
var run: RefCounted = null  ## Simulation.Run while a trip with lift legs is in progress.
var trip_id: int = 0  ## Bumped when a trip ends or is aborted; stale events carry the old id.
var day_peak: float = 0.0
var day_trips: int = 0
var guest_phase: int = 0  ## Guests: 1 checking in, 2 in the room, 3 checking out.
var job: int = 0  ## Staff: placement uid of the room being cleaned (0 none).
var job_phase: int = 0  ## Staff: 1 walking to the room, 2 cleaning, 3 walking home.
var at_floor: int = 0  ## Staff: where the person stands between trips.
var at_x: float = 0.0
var home_since: float = -1.0  ## Absolute game minute the last trip ended at home (-1 never). Feeds the late-arrival evening shrink (PeopleView.home_life arrive_min).
## Crowd buckets this person is currently counted in, as Vector2(floor, x). Consecutive walking legs
## overlap by up to a minute (a leg ends on the ceiling minute, the next starts on the floor), so
## there can be two; each LEG_END releases exactly its own leg's bucket.
var buckets: Array[Vector2] = []


const _NUM_KEYS: Array = ["uid", "home_uid", "home_floor", "home_x", "lane", "loc", "stress", "rest_since",
		"rest_rate_per_hour", "trip_id", "day_peak", "day_trips", "guest_phase", "job", "job_phase",
		"at_floor", "at_x"]


## Save data (JSON safe). The in-progress lift `run` is saved by the Simulation (it owns that class).
func to_dict() -> Dictionary:
	var bs: Array = []
	for b: Vector2 in buckets:
		bs.append([b.x, b.y])
	return {"uid": uid, "role": role, "home_uid": home_uid, "home_floor": home_floor, "home_x": home_x,
			"lane": lane, "loc": int(loc), "stress": stress, "rest_since": rest_since,
			"rest_rate_per_hour": rest_rate_per_hour, "trip": trip.to_dict() if trip != null else null,
			"trip_id": trip_id, "day_peak": day_peak, "day_trips": day_trips, "guest_phase": guest_phase,
			"job": job, "job_phase": job_phase, "at_floor": at_floor, "at_x": at_x, "home_since": home_since, "buckets": bs}


## Replaces this person's state (run is cleared). False and unchanged when the data is malformed.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, _NUM_KEYS) or not StateIO.has_str(d, "role") or not StateIO.has_arr(d, "buckets") \
			or not d.has("trip"):
		return false
	var l: int = int(d["loc"])
	if l < 0 or l > int(Loc.HOME) or int(d["uid"]) <= 0:
		return false
	var new_trip: Trip = null
	if d["trip"] != null:
		if not (d["trip"] is Dictionary):
			return false
		new_trip = Trip.from_dict(d["trip"] as Dictionary)
		if new_trip == null:
			return false
	var new_buckets: Array[Vector2] = []
	for b: Variant in d["buckets"]:
		if not StateIO.num_row(b, 2):
			return false
		new_buckets.append(Vector2(float(b[0]), float(b[1])))
	uid = int(d["uid"])
	role = String(d["role"])
	home_uid = int(d["home_uid"])
	home_floor = int(d["home_floor"])
	home_x = float(d["home_x"])
	lane = int(d["lane"])
	loc = l as Loc
	stress = float(d["stress"])
	rest_since = float(d["rest_since"])
	rest_rate_per_hour = float(d["rest_rate_per_hour"])
	trip = new_trip
	run = null
	trip_id = int(d["trip_id"])
	day_peak = float(d["day_peak"])
	day_trips = int(d["day_trips"])
	guest_phase = int(d["guest_phase"])
	job = int(d["job"])
	job_phase = int(d["job_phase"])
	at_floor = int(d["at_floor"])
	at_x = float(d["at_x"])
	home_since = float(d["home_since"]) if d.has("home_since") and (d["home_since"] is float or d["home_since"] is int) else -1.0  # older saves: unknown
	buckets = new_buckets
	return true
