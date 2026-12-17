class_name TutorialState
extends RefCounted
## Serialisable tutorial progress, stored in the save as `tutorial_state`.
##
## Implements: design/quick-specs/tutorial-onboarding-design.md section 8.3 (a save carries
## `tutorial_state` and the data version) and design/ui/tutorial-ux-spec.md section 13 F
## (current step id, completed ids, hidden, seen tips). Plain data only; no signals, no sim access.

const UNSEEN: String = "unseen"  ## First launch, never offered or answered.
const ACTIVE: String = "active"  ## A guided session is in progress (resumable).
const SKIPPED: String = "skipped"  ## The player declined the guide.
const COMPLETED: String = "completed"  ## T15 reached and confirmed.
const LEFT: String = "left"  ## The guide was ended part-way; the tower is kept.
const STATUSES: Array[String] = [UNSEEN, ACTIVE, SKIPPED, COMPLETED, LEFT]

var status: String = UNSEEN
var data_version: int = 0
var step_id: String = ""  ## Current step ("" when not active).
var snapshot_id: String = ""  ## Snapshot taken at the current step start ("" none).
var completed: Array[String] = []
var skipped: Array[String] = []  ## Steps skipped (by the player, a gate or a precondition).
var assisted: Array[String] = []  ## Entries "assisted:<step id>", one per assist use.
var regrants: int = 0  ## tutorial_grant ledger lines issued so far.
var wait_used_s: float = 0.0  ## Real seconds spent in run_until waits.
var hidden: bool = false  ## Coach panel hidden by the player.
var seen_tips: Array[String] = []


## Plain dictionary for the save file (JSON-safe).
func to_dict() -> Dictionary:
	return {
		"status": status, "data_version": data_version, "step_id": step_id, "snapshot_id": snapshot_id,
		"completed": completed.duplicate(), "skipped": skipped.duplicate(), "assisted": assisted.duplicate(),
		"regrants": regrants, "wait_used_s": wait_used_s, "hidden": hidden, "seen_tips": seen_tips.duplicate(),
	}


## Rebuilds from a saved dictionary. Missing or malformed fields fall back to defaults; an unknown
## status becomes UNSEEN. Step ids are NOT checked here (see reconcile()).
static func from_dict(d: Dictionary) -> TutorialState:
	var s := TutorialState.new()
	var st: String = str(d.get("status", UNSEEN))
	s.status = st if STATUSES.has(st) else UNSEEN
	s.data_version = int(d.get("data_version", 0))
	s.step_id = str(d.get("step_id", ""))
	s.snapshot_id = str(d.get("snapshot_id", ""))
	s.completed = _strings(d.get("completed", []))
	s.skipped = _strings(d.get("skipped", []))
	s.assisted = _strings(d.get("assisted", []))
	s.regrants = int(d.get("regrants", 0))
	s.wait_used_s = float(d.get("wait_used_s", 0.0))
	s.hidden = bool(d.get("hidden", false))
	s.seen_tips = _strings(d.get("seen_tips", []))
	return s


## True when the step was completed or skipped already.
func is_done(id: String) -> bool:
	return completed.has(id) or skipped.has(id)


## Adjusts a loaded state to the current step table (spec 8.3: "if tutorial.json changes its step ids,
## old saves jump to the nearest step start"). Unknown ids are dropped from the lists; an unknown current
## step becomes the first step in `order` that is not done (all done -> COMPLETED). Stamps the data version.
func reconcile(order: Array[String], version: int) -> void:
	completed = _only_known(completed, order)
	skipped = _only_known(skipped, order)
	if status == ACTIVE and not order.has(step_id):
		step_id = ""
		for id: String in order:
			if not is_done(id):
				step_id = id
				break
		if step_id.is_empty():
			status = COMPLETED
		snapshot_id = ""
	data_version = version


static func _strings(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array:
		for e: Variant in v:
			out.append(str(e))
	return out


static func _only_known(ids: Array[String], order: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids:
		if order.has(id):
			out.append(id)
	return out
