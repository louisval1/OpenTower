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
## Crowd buckets this person is currently counted in, as Vector2(floor, x). Consecutive walking legs
## overlap by up to a minute (a leg ends on the ceiling minute, the next starts on the floor), so
## there can be two; each LEG_END releases exactly its own leg's bucket.
var buckets: Array[Vector2] = []
