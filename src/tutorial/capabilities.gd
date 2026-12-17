class_name TutorialCapabilities
extends RefCounted
## Registry of optional game systems the tutorial may depend on (`requires` in tutorial.json).
##
## Implements: design/quick-specs/tutorial-onboarding-design.md section 9 (Gates) and AC-1.
## A capability is available when its `probe_path` script exists, or when a caller forces it with
## set_available() (tests, or a UI thread that registers a system without a script path).

## capability id -> bool (explicit override; wins over the probe path)
var _forced: Dictionary = {}
## capability id -> probe path (res://...)
var _paths: Dictionary = {}
## Injected existence check, so tests need no real files. Callable(path: String) -> bool.
var _exists: Callable = Callable()


## Builds a registry from the `capabilities` map of tutorial.json.
## `exists` defaults to ResourceLoader.exists.
static func from_config(cfg: TutorialConfig, exists: Callable = Callable()) -> TutorialCapabilities:
	var c := TutorialCapabilities.new()
	c._exists = exists if exists.is_valid() else Callable(ResourceLoader, "exists")
	for id: String in cfg.capabilities:
		var entry: Dictionary = cfg.capabilities[id] as Dictionary
		c._paths[id] = str(entry.get("probe_path", ""))
	return c


## A registry where every named capability has the given availability (for tests).
static func fixed(available: Array[String], known: Array[String] = []) -> TutorialCapabilities:
	var c := TutorialCapabilities.new()
	for id: String in known:
		c._forced[id] = false
	for id: String in available:
		c._forced[id] = true
	return c


## Forces a capability on or off, overriding the probe path.
func set_available(id: String, value: bool) -> void:
	_forced[id] = value


## True when the capability exists. Unknown ids are unavailable.
func has(id: String) -> bool:
	if _forced.has(id):
		return bool(_forced[id])
	var path: String = str(_paths.get(id, ""))
	if path.is_empty() or not _exists.is_valid():
		return false
	return bool(_exists.call(path))


## True when every id in `ids` is available (an empty list is always satisfied).
func has_all(ids: Array) -> bool:
	for id: Variant in ids:
		if not has(str(id)):
			return false
	return true


## The first unavailable id in `ids`, or "" when all are available.
func first_missing(ids: Array) -> String:
	for id: Variant in ids:
		if not has(str(id)):
			return str(id)
	return ""
