class_name TutorialText
extends RefCounted
## Pure helper: picks the tutorial text key for the input mode.
##
## In touch mode `<base>.touch` is tried first; if it has no translation the base key is used.

## `has_translation` is Callable(key: String) -> bool (e.g. wraps TranslationServer).
static func resolve_key(base_key: String, touch: bool, has_translation: Callable) -> String:
	if touch:
		var k := base_key + ".touch"
		if has_translation.call(k):
			return k
	return base_key
