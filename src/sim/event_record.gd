class_name EventRecord
extends RefCounted
## One event instance (spec m6 section 1). Event kinds (fire, scare, ...) extend this class and are
## registered by type id with `EventDirector.register_kind()`. The base class does nothing by itself:
## it has no warning logic and never ends; kinds override the `on_*` hooks.

enum Phase { WARNING, ACTIVE, RESOLVED }

const HANDLED: String = "handled"
const LOST: String = "lost"
const FOUND: String = "found"
const PENDING: String = "pending"

var uid: int = 0
var type: String = ""  ## Registry id, e.g. "fire".
var is_major: bool = false
var phase: Phase = Phase.WARNING
var start_min: int = 0
var deadline_min: int = -1  ## Minute of the first possible loss (feed countdown), -1 none.
var ended_min: int = -1
var outcome: String = PENDING
var floor_index: int = 0
var target_uid: int = -1
var cost_full: int = 0  ## Everything the event asked for (costs and losses).
var cost_charged: int = 0  ## What the funds floor let through.
var loss: int = 0  ## Part of cost_charged that was a loss (not a paid order).
var destroyed: int = 0
var note_key: String = ""
var natural: bool = false  ## Set by the director: started by the daily roll (not forced).
var orders: Array[Dictionary] = []  ## {id, minute} in the order given (later orders may be ignored by the kind).


## Called once when the director starts the event (phase is WARNING).
func on_start(_sim: Simulation, _dir: EventDirector) -> void:
	pass


## Called every minute after the start minute while the event is active.
func on_minute(_sim: Simulation, _dir: EventDirector, _now: int) -> void:
	pass


## A player order (`order_id` is kind specific) stamped at `now`. Returns true when accepted.
func on_order(_sim: Simulation, _dir: EventDirector, _order_id: String, _now: int) -> bool:
	return false


## Called after the event ended (outcome set); kinds undo overlays (closed floors) here.
func on_end(_sim: Simulation, _dir: EventDirector) -> void:
	pass


## Floors this event holds closed right now (lifts skip them); the Simulation unions them every minute.
func closed_floors() -> Array[int]:
	return []


## Kind-specific save data (JSON-safe). Restored with `extra_from_dict`.
func extra_to_dict() -> Dictionary:
	return {}


func extra_from_dict(_d: Dictionary) -> bool:
	return true


## Text key of the feed line (the UI looks the headline up by it).
func feed_text_key() -> String:
	return "event_%s" % type


func feed_key() -> String:
	return "event:%d" % uid


func is_active() -> bool:
	return phase != Phase.RESOLVED


func to_dict() -> Dictionary:
	return {"uid": uid, "type": type, "phase": int(phase), "start_min": start_min, "deadline_min": deadline_min,
			"ended_min": ended_min, "outcome": outcome, "floor": floor_index, "target_uid": target_uid,
			"cost_full": cost_full, "cost_charged": cost_charged, "loss": loss, "destroyed": destroyed,
			"note_key": note_key, "orders": orders.duplicate(true), "extra": extra_to_dict()}


## Restores `to_dict()` data. Returns false on malformed data (the record may be half filled; discard it).
func load_dict(d: Dictionary) -> bool:
	if not StateIO.nums(d, ["uid", "phase", "start_min", "deadline_min", "ended_min", "floor", "target_uid",
			"cost_full", "cost_charged", "loss", "destroyed"]):
		return false
	if not (d.get("outcome") is String) or not (d.get("note_key") is String) \
			or not (d.get("orders") is Array) or not (d.get("extra") is Dictionary):
		return false
	var ph: int = int(d["phase"])
	if ph < 0 or ph > int(Phase.RESOLVED):
		return false
	var ords: Array[Dictionary] = []
	for o: Variant in d["orders"]:
		if not (o is Dictionary) or not (o.get("id") is String) or not StateIO.is_num(o.get("minute")):
			return false
		ords.append({"id": o["id"], "minute": int(o["minute"])})
	uid = int(d["uid"])
	phase = ph as Phase
	start_min = int(d["start_min"])
	deadline_min = int(d["deadline_min"])
	ended_min = int(d["ended_min"])
	outcome = d["outcome"]
	floor_index = int(d["floor"])
	target_uid = int(d["target_uid"])
	cost_full = int(d["cost_full"])
	cost_charged = int(d["cost_charged"])
	loss = int(d["loss"])
	destroyed = int(d["destroyed"])
	note_key = d["note_key"]
	orders = ords
	return extra_from_dict(d["extra"])
