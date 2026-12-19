class_name ShortageStrings
extends RefCounted
## English strings for the Shortage feed lines (`feed.shortage.<need>` text keys pushed by
## Simulation._supply_feed_pins), registered as a script-built Translation like MenuStrings.
## Placeholder wording, short and plain; the writer may polish. Tab labels use tr() source strings.

const EN := {
	"feed.shortage.meals": "Workers cannot get lunch",
	"feed.shortage.lift": "Lift trips are failing",
	"feed.shortage.clean": "Rooms are not being cleaned",
	"shortage.utility.rooms": "%s: %d rooms without service",
	"feed.auto_connected": "Auto-connected power and water",
}

static var _installed: Translation


## Registers the English translation once (safe to call repeatedly) and returns it.
static func install() -> Translation:
	if _installed != null:
		return _installed
	var tr_en := Translation.new()
	tr_en.locale = "en"
	for k in EN:
		tr_en.add_message(k, EN[k])
	TranslationServer.add_translation(tr_en)
	_installed = tr_en
	return tr_en
