class_name UiIcons
extends RefCounted
## Single loader for the Glossy chrome icon set (AR-030): icon_<id>_64.png and icon_<id>_32.png.
## The 32 px file is the hand-simplified one, used when the icon is shown at 32 px or smaller.
## Missing files never error: texture() returns the caller's fallback (the old placeholder) or null.

const DIR := "res://assets/sprites/glossy/ui/"
## Largest displayed size (px) that still uses the 32 px file.
const SMALL_MAX_PX := 32
const IDS: Array[String] = [
	"play", "tower", "folder", "sliders", "book", "exit",
	"inspect", "bulldoze", "move", "pan", "lines", "undo",
	"pause", "fast", "faster", "overlays", "funds", "population", "report",
	"overview", "shortages",
	"info", "success", "warning", "alert",
	"tab_structure", "tab_work", "tab_living", "tab_food", "tab_transport", "tab_hotel", "tab_services", "tab_visitors",
]

static var _cache: Dictionary = {}  ## path -> Texture2D, or null for a known-missing file


## Pure: file size variant (32 or 64) for an icon shown at `display_px`.
static func variant_for(display_px: float) -> int:
	return 32 if display_px <= float(SMALL_MAX_PX) else 64


## Pure: res:// path of an icon id at the variant chosen for `display_px`.
static func path_for(id: String, display_px: float) -> String:
	return "%sicon_%s_%d.png" % [DIR, id, variant_for(display_px)]


## True when the set carries this id (does not check the files).
static func has_id(id: String) -> bool:
	return IDS.has(id)


## Texture for `id` at `display_px`, cached; `fallback` (may be null) when the id or file is missing.
static func texture(id: String, display_px: float, fallback: Texture2D = null) -> Texture2D:
	if not IDS.has(id):
		return fallback
	var path := path_for(id, display_px)
	if not _cache.has(path):
		_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	var t: Texture2D = _cache[path]
	return t if t != null else fallback


## Drops the cache (tests).
static func clear_cache() -> void:
	_cache.clear()
