class_name CrewAid
extends RefCounted
## FC1 crew capacity aid (editor tooltip only; the simulation never reads it).


## Rooms one crew cleans between check-out end and the booking roll:
## cleaners * floor(window_min / (clean_avg + 2 * travel_avg)).
static func rooms_per_crew(cleaners: int, clean_avg: float, travel_avg: float, window_min: float) -> int:
	var per_room: float = clean_avg + 2.0 * travel_avg
	if per_room <= 0.0:
		return 0
	return cleaners * floori(window_min / per_room)
