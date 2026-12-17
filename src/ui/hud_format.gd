class_name HudFormat
extends RefCounted
## Text formatting helpers shared by the HUD and the build controller.


## Formats an amount as "$1,234,567" ("-$500" when negative).
static func money(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if value < 0 else "") + "$" + digits + out


## Describes a footprint in metres and floors, e.g. "9 m x 1 floor" (1 cell = 1 m).
static func size_text(width_cells: int, floors_tall: int) -> String:
	return "%d m x %d floor%s" % [width_cells, floors_tall, "" if floors_tall == 1 else "s"]
