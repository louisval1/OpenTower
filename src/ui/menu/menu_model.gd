class_name MenuModel
extends RefCounted
## Pure data for the main menu: entry list, shortcuts, enabled state and save-card rows.
## No nodes, so it is unit-testable. Strings are translation keys resolved by the view via tr().

const CONTINUE := &"continue"
const NEW_TOWER := &"new_tower"
const LOAD_TOWER := &"load_tower"
const OPTIONS := &"options"
const HOW_TO_PLAY := &"how_to_play"
const QUIT := &"quit"

## One entry per button, in display order. `kind` picks the theme variation, `glyph` the icon.
const ENTRIES: Array[Dictionary] = [
	{"id": CONTINUE, "key": "MENU_CONTINUE", "shortcut": KEY_ENTER, "chip": "Enter", "kind": "primary", "glyph": "play"},
	{"id": NEW_TOWER, "key": "MENU_NEW_TOWER", "shortcut": KEY_N, "chip": "N", "kind": "normal", "glyph": "tower"},
	{"id": LOAD_TOWER, "key": "MENU_LOAD_TOWER", "shortcut": KEY_L, "chip": "L", "kind": "normal", "glyph": "folder"},
	{"id": OPTIONS, "key": "MENU_OPTIONS", "shortcut": KEY_O, "chip": "O", "kind": "normal", "glyph": "sliders"},
	{"id": HOW_TO_PLAY, "key": "MENU_HOW_TO_PLAY", "shortcut": KEY_H, "chip": "H", "kind": "normal", "glyph": "book"},
	{"id": QUIT, "key": "MENU_QUIT", "shortcut": KEY_Q, "chip": "Q", "kind": "danger", "glyph": "exit"},
]

## Entries whose action is not built yet and shows a "coming soon" modal.
const COMING_SOON: Array[StringName] = [HOW_TO_PLAY]

## Latest save summary, or empty when there is none (no save system exists yet). Keys: name, tier,
## population, funds, in_game, saved_ago.
var save: Dictionary = {}


## True when a most-recent save exists, so Continue is enabled.
func has_save() -> bool:
	return not save.is_empty()


## Whether the entry can be activated.
func is_enabled(id: StringName) -> bool:
	return id != CONTINUE or has_save()


## Entry id for a pressed key, or &"" when no entry uses it. Disabled entries return &"".
func entry_for_key(keycode: int) -> StringName:
	for e in ENTRIES:
		if int(e["shortcut"]) == keycode and is_enabled(e["id"]):
			return e["id"]
	return &""


## True when the entry opens a coming-soon modal.
func is_coming_soon(id: StringName) -> bool:
	return COMING_SOON.has(id)


## Save-card rows as [translation key, value text] pairs; empty without a save.
func save_rows() -> Array:
	if not has_save():
		return []
	return [
		["SAVE_POPULATION", str(int(save.get("population", 0)))],
		["SAVE_FUNDS", format_money(int(save.get("funds", 0)))],
		["SAVE_IN_GAME", String(save.get("in_game", ""))],
		["SAVE_SAVED", String(save.get("saved_ago", ""))],
	]


## Formats dollars with thousands separators, e.g. 24300 -> "$24,300".
static func format_money(v: int) -> String:
	var digits := str(absi(v))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-$" if v < 0 else "$") + out


## Roman numeral for a prestige tier 1..5 (the card badge).
static func tier_numeral(tier: int) -> String:
	var n := ["I", "II", "III", "IV", "V"]
	return n[clampi(tier, 1, 5) - 1]


## "just now", "12 min ago", "3 h ago", "2 days ago" for a save made at `then` (unix s), seen at
## `now`. Empty when `then` is unknown (0).
static func saved_ago(now: int, then: int) -> String:
	if then <= 0:
		return ""
	var d := maxi(0, now - then)
	if d < 60:
		return "just now"
	if d < 3600:
		return "%d min ago" % (d / 60)
	if d < 86400:
		return "%d h ago" % (d / 3600)
	return "%d days ago" % (d / 86400)
