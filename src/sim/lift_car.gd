class_name LiftCar
extends RefCounted
## State of one car (plain integers; see spec m3-lifts 3.3). Ticked by LiftShaft.

enum State { IDLE, MOVING, DOORS_OPENING, LOADING, DOORS_CLOSING }

class Rider extends RefCounted:
	var uid: int = 0
	var dest: int = 0  ## Floor the rider will leave at.
	var requested: int = 0  ## Floor originally asked for.
	var board_step: int = 0

var idx: int = 0  ## Stable car index inside the shaft (0 = sweeper in peak modes).
var floor: int = 0
var dir: int = 0  ## 1 up, -1 down, 0 none.
var state: State = State.IDLE
var timer: int = 0  ## Steps spent in the current movement or door phase.
var progress: int = 0  ## Milli-floors covered towards the next floor while MOVING (0..999).
var board_progress: int = 0  ## Milli-boardings gained while LOADING with people to move (1000 = one person).
var dwell: int = 0  ## Quiet steps since the last boarding while loading.
var target: int = -1  ## Floor a dispatch or park order sends the car to, -1 none.
var target_dir: int = 0  ## Direction the car serves after reaching `target`.
var nonstop: bool = false  ## Peak-mode trip that ignores every call except `target`.
var retiring: bool = false  ## Removed by the player; delivers riders then disappears.
var riders: Array[Rider] = []


const _NUM_KEYS: Array = ["idx", "floor", "dir", "state", "timer", "dwell", "target", "target_dir"]


## Save data (JSON safe).
func to_dict() -> Dictionary:
	var rs: Array = []
	for r: Rider in riders:
		rs.append([r.uid, r.dest, r.requested, r.board_step])
	var out: Dictionary = {"idx": idx, "floor": floor, "dir": dir, "state": int(state), "timer": timer, "progress": progress, "dwell": dwell,
			"target": target, "target_dir": target_dir, "nonstop": nonstop, "retiring": retiring, "riders": rs}
	if board_progress != 0:  # omitted when 0 so whole-person-per-step saves keep their old bytes
		out["board_progress"] = board_progress
	return out


## Replaces this car's state. False and unchanged when the data is malformed.
func load_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, _NUM_KEYS) or not StateIO.has_bool(d, "nonstop") or not StateIO.has_bool(d, "retiring") \
			or not StateIO.has_arr(d, "riders"):
		return false
	var st: int = int(d["state"])
	if st < 0 or st > int(State.DOORS_CLOSING):
		return false
	var new_riders: Array[Rider] = []
	for row: Variant in d["riders"]:
		if not StateIO.num_row(row, 4):
			return false
		var r := Rider.new()
		r.uid = int(row[0])
		r.dest = int(row[1])
		r.requested = int(row[2])
		r.board_step = int(row[3])
		new_riders.append(r)
	idx = int(d["idx"])
	floor = int(d["floor"])
	dir = int(d["dir"])
	state = st as State
	timer = int(d["timer"])
	progress = int(d.get("progress", 0))
	board_progress = int(d.get("board_progress", 0))
	dwell = int(d["dwell"])
	target = int(d["target"])
	target_dir = int(d["target_dir"])
	nonstop = bool(d["nonstop"])
	retiring = bool(d["retiring"])
	riders = new_riders
	return true
