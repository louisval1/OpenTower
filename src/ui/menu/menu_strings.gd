class_name MenuStrings
extends RefCounted
## English strings for the menu, registered as a script-built Translation (no project.godot edit,
## no .po file yet). All menu text goes through tr() with these keys.

const EN := {
	"MENU_CONTINUE": "Continue",
	"MENU_NEW_TOWER": "New tower",
	"MENU_LOAD_TOWER": "Load tower",
	"MENU_OPTIONS": "Options",
	"MENU_HOW_TO_PLAY": "How to play",
	"MENU_QUIT": "Quit",
	"MENU_TAGLINE": "BUILD UPWARD",
	"MENU_CREDITS": "Credits",
	"MENU_LICENCES": "Licences and third-party notices",
	"MENU_BUILD": "Build %s - Godot %s",
	"SAVE_TITLE": "Most recent save",
	"SAVE_AUTOSAVE": "Autosave",
	"SAVE_POPULATION": "POPULATION",
	"SAVE_FUNDS": "FUNDS",
	"SAVE_IN_GAME": "IN-GAME",
	"SAVE_SAVED": "SAVED",
	"SAVE_EMPTY_TITLE": "No saved tower yet",
	"SAVE_EMPTY_BODY": "Start a new tower and it will appear here.",
	"MODAL_SOON_TITLE": "Coming soon",
	"MODAL_SOON_BODY": "%s is not built yet. It arrives in a later milestone.",
	"MODAL_CREDITS_TITLE": "Credits",
	"MODAL_CREDITS_BODY": "OpenTower is built with Godot Engine.\nDesign, code and art by the OpenTower team and its AI collaborators.",
	"MODAL_LICENCES_TITLE": "Licences and third-party notices",
	"MODAL_LICENCES_BODY": "Fraunces typeface, SIL Open Font License 1.1.\nGodot Engine, MIT licence.\nFull notices: docs/THIRD_PARTY.md.",
	"MODAL_OK": "OK",
	"PAUSE_TITLE": "Paused",
	"PAUSE_RESUME": "Resume",
	"PAUSE_SAVE": "Save tower",
	"PAUSE_LOAD": "Load tower",
	"PAUSE_QUIT": "Quit to menu",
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
