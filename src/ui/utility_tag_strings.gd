class_name UtilityTagStrings
extends RefCounted
## English strings for the utility room tags and inspector rows (design/utilities/04-ux.md s3.2, s3.3),
## registered as a script-built Translation like ShortageStrings. Placeholder wording; the writer may polish.

const EN := {
	"util.tag.none.power": "No power",
	"util.tag.none.water": "No water",
	"util.tag.shed.power": "Overloaded: add a power station or another shaft",
	"util.tag.shed.water": "Overloaded: add a water pumphouse or another shaft",
	"util.tag.dead": "Line cut",
	"util.tag.served": "Connected",
	"util.row.power": "Power",
	"util.row.water": "Water",
	"util.row.connected": "Connected",
	"util.row.not_connected": "Not connected: draw a line here",
	"util.row.overloaded.power": "Overloaded: add a power station or another shaft",
	"util.row.overloaded.water": "Overloaded: add a water pumphouse or another shaft",
	"util.row.line_cut": "Line cut",
	"util.row.load": "Load",
	"util.plant.load": "%s: %d of %d",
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
