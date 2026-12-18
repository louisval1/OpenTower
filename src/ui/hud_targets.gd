class_name HudTargets
extends RefCounted
## Pure helpers for the HUD's stable ui-target ids (design/ui/tutorial-ux-spec.md section 13).
## Ids are StringNames with the prefix `hud.`; dynamic ones are derived from catalog ids
## (`hud.build.tab.<tab_id>`, `hud.build.item.<def_id>`). Hud owns the node registry; this class
## owns the id grammar and the input-filter reply format so both are testable without a scene.

const PREFIX := "hud."
const TAB_PREFIX := "hud.build.tab."
const ITEM_PREFIX := "hud.build.item."
const SPEED_PREFIX := "hud.top.speed."

## Every fixed id of the spec table. Ids whose node does not exist yet resolve to null in Hud.
const STATIC_IDS: Array[StringName] = [
	&"hud.top.menu", &"hud.top.help", &"hud.top.date", &"hud.top.speed", &"hud.top.speed.pause",
	&"hud.top.speed.x1", &"hud.top.speed.x4", &"hud.top.speed.x8", &"hud.top.speed.x16",
	&"hud.top.funds",
	&"hud.top.population", &"hud.top.prestige", &"hud.top.report", &"hud.top.finance",
	&"hud.dock.left", &"hud.dock.left.handle", &"hud.dock.right", &"hud.dock.right.handle",
	&"hud.minimap", &"hud.floor_nav",
	&"hud.tools.inspect", &"hud.tools.bulldoze", &"hud.tools.pan", &"hud.tools.move", &"hud.tools.lines", &"hud.tools.overlays",
	&"hud.tools.undo", &"hud.tools.redo",
	&"hud.lift.button",
	&"hud.window.tower_report", &"hud.window.finance", &"hud.window.lift_editor",
	&"hud.status", &"hud.toast",
]


## Tab id from `hud.build.tab.<tab_id>`, or "" when the id is not a tab id.
static func tab_id_of(id: StringName) -> String:
	var s := String(id)
	return s.substr(TAB_PREFIX.length()) if s.begins_with(TAB_PREFIX) and s.length() > TAB_PREFIX.length() else ""


## Def id from `hud.build.item.<def_id>`, or "" when the id is not an item id.
static func item_id_of(id: StringName) -> String:
	var s := String(id)
	return s.substr(ITEM_PREFIX.length()) if s.begins_with(ITEM_PREFIX) and s.length() > ITEM_PREFIX.length() else ""


## Speed value for `hud.top.speed.pause` (0) or `hud.top.speed.x<N>` (N), or -1 for any other id.
static func speed_of(id: StringName) -> int:
	var s := String(id)
	if s == "hud.top.speed.pause":
		return 0
	if s.begins_with(SPEED_PREFIX + "x"):
		var n := s.substr(SPEED_PREFIX.length() + 1)
		if n.is_valid_int() and int(n) > 0:
			return int(n)
	return -1


## Id of the speed button for a speed value.
static func speed_id(speed: int) -> StringName:
	return &"hud.top.speed.pause" if speed == 0 else StringName("%sx%d" % [SPEED_PREFIX, speed])


## Normalises an input-filter reply to {"allow": bool, "reason": String}.
## Accepted replies: bool; Dictionary with "allow" (and optional "reason"); Array [allow, reason];
## String (empty = allow, non-empty = deny with that reason); null = allow.
static func normalize_reply(reply: Variant) -> Dictionary:
	if reply == null:
		return {"allow": true, "reason": ""}
	if reply is bool:
		return {"allow": reply, "reason": ""}
	if reply is Dictionary:
		return {"allow": bool(reply.get("allow", true)), "reason": String(reply.get("reason", ""))}
	if reply is Array and not (reply as Array).is_empty():
		var a: Array = reply
		return {"allow": bool(a[0]), "reason": String(a[1]) if a.size() > 1 else ""}
	if reply is String or reply is StringName:
		var r := String(reply)
		return {"allow": r == "", "reason": r}
	return {"allow": true, "reason": ""}
