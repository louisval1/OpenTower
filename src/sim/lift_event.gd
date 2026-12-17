class_name LiftEvent
extends RefCounted
## One thing that happened to a rider or waiting person, produced by LiftSystem and read by the
## route planner / Person layer through LiftSystem.drain_events().

enum Kind {
	BOARDED,  ## Entered a car at `floor`; `wait_steps` waited, `load` riders aboard afterwards.
	ALIGHTED,  ## Left a car at `floor` (may differ from the requested destination after a stop edit); `ride_steps` rode.
	GAVE_UP,  ## Waited longer than lift_giveup_minutes and left the queue.
	ABORTED,  ## Removed by an edit (`reason`: "shaft_removed", "replan" or "bad_request"); the person must re-plan.
}

var kind: Kind = Kind.BOARDED
var uid: int = 0  ## Person uid.
var shaft_uid: int = 0
var floor: int = 0
var dest: int = 0  ## Requested destination floor.
var step: int = 0
var wait_steps: int = 0
var ride_steps: int = 0
var load: int = 0
var reason: String = ""


static func make(p_kind: Kind, p_uid: int, p_shaft: int, p_floor: int, p_dest: int, p_step: int) -> LiftEvent:
	var e := LiftEvent.new()
	e.kind = p_kind
	e.uid = p_uid
	e.shaft_uid = p_shaft
	e.floor = p_floor
	e.dest = p_dest
	e.step = p_step
	return e
