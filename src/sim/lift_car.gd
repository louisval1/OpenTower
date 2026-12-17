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
var dwell: int = 0  ## Quiet steps since the last boarding while loading.
var target: int = -1  ## Floor a dispatch or park order sends the car to, -1 none.
var target_dir: int = 0  ## Direction the car serves after reaching `target`.
var nonstop: bool = false  ## Peak-mode trip that ignores every call except `target`.
var retiring: bool = false  ## Removed by the player; delivers riders then disappears.
var riders: Array[Rider] = []
