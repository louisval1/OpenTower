class_name LoadRequest
extends RefCounted
## Hand-off from the title menu to the game scene: the slot the player chose to load.
## Fallback until `SaveSession.pending_load_slot` exists; main.gd reads `slot_id` on start and
## calls `take()` so a later New tower does not reload it.

## Slot id to load on the next game start, or "" for a fresh tower.
static var slot_id: String = ""


## Returns the pending slot id and clears it.
static func take() -> String:
	var id := slot_id
	slot_id = ""
	return id
