class_name TutorialConfig
extends RefCounted
## Tutorial numbers, step table and copy, loaded from assets/data/tutorial.json.
##
## Implements: design/quick-specs/tutorial-onboarding-design.md sections 4 and 9.
## The tutorial never overrides a sim or catalog number; it only chooses when to look at them.

const DEFAULT_PATH: String = "res://assets/data/tutorial.json"
const _STEP_REQUIRED: Array[String] = ["chapter", "status", "requires", "pause", "trigger", "stuck_s", "seed",
		"goal_key", "action_key", "hint_keys"]
const PAUSE_POLICIES: Array[String] = ["paused", "run_until", "free"]

var data_version: int = 0
var enabled: bool = true
var order: Array[String] = []
var steps: Dictionary = {}  ## step id -> Dictionary
var copy: Dictionary = {}  ## copy key -> String
var capabilities: Dictionary = {}  ## capability id -> {needs_milestone, probe_path}
var seeds: Dictionary = {}
var preconditions: Dictionary = {}  ## precondition name -> description
var budget: Dictionary = {}
var staging: Dictionary = {}  ## precondition name -> how TutorialStager builds it (def ids and counts); absent = cannot stage
var globals: Dictionary = {}  ## every top-level scalar (tutorial_start_funds, skip_after_s, ...)
var _arrays: Dictionary = {}  ## top-level arrays (hint_ladder_multipliers)
## True while the game is in touch input mode (InputModeService is the single source; the host mirrors it).
var touch_mode: bool = false


## Loads from a JSON file; returns an empty config (validate() reports why) on failure.
static func load_from_file(path: String = DEFAULT_PATH) -> TutorialConfig:
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if not (parsed is Dictionary):
		push_error("TutorialConfig: cannot read or parse %s" % path)
		return TutorialConfig.new()
	return from_dict(parsed as Dictionary)


## Builds from a parsed dictionary in the tutorial.json shape.
static func from_dict(d: Dictionary) -> TutorialConfig:
	var c := TutorialConfig.new()
	c.data_version = int(d.get("data_version", 0))
	c.enabled = bool(d.get("enabled", true))
	for id: Variant in d.get("order", []):
		c.order.append(str(id))
	c.steps = (d.get("steps", {}) as Dictionary).duplicate(true)
	c.copy = (d.get("copy", {}) as Dictionary).duplicate()
	c.capabilities = (d.get("capabilities", {}) as Dictionary).duplicate(true)
	c.seeds = (d.get("seeds", {}) as Dictionary).duplicate(true)
	c.preconditions = (d.get("preconditions", {}) as Dictionary).duplicate()
	c.budget = (d.get("budget", {}) as Dictionary).duplicate(true)
	c.staging = (d.get("staging", {}) as Dictionary).duplicate(true)
	for k: String in d:
		var v: Variant = d[k]
		if v is int or v is float or v is bool or v is String:
			c.globals[k] = v
		elif v is Array:
			c._arrays[k] = (v as Array).duplicate()
	return c


## A step's dictionary ({} for an unknown id).
func step(id: String) -> Dictionary:
	return steps.get(id, {}) as Dictionary


## True when `id` is a step in the table.
func has_step(id: String) -> bool:
	return steps.has(id)


## Resolves a parameter name: the step's own key first, then a global key. Returns null when absent.
func param(step_id: String, name: String) -> Variant:
	var s: Dictionary = step(step_id)
	if s.has(name):
		return s[name]
	return globals.get(name, null)


## Number of seconds a step may sit idle before hint `level` (1..3), from stuck_s and the ladder multipliers.
func hint_time_s(step_id: String, level: int) -> float:
	var mult: Array = globals_array("hint_ladder_multipliers", [1, 2, 3])
	var idx: int = clampi(level - 1, 0, mult.size() - 1)
	return float(step(step_id).get("stuck_s", 0)) * float(mult[idx])


## Array-valued top-level key (kept out of `globals`, which holds scalars only).
func globals_array(name: String, fallback: Array) -> Array:
	return _arrays.get(name, fallback) as Array



## Looks up a copy string; returns the key itself when missing so gaps are visible.
## In touch mode `<key>.touch` wins when present (see TutorialText); otherwise the base key is used.
func text(key: String) -> String:
	var k: String = TutorialText.resolve_key(key, touch_mode, func(c: String) -> bool: return copy.has(c))
	return str(copy.get(k, key))


## Problems found in the data (empty when valid). `known_events` is TutorialProbe.EVENTS.
func validate(known_events: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if order.is_empty():
		out.append("order is empty")
	if data_version <= 0:
		out.append("data_version missing")
	for id: String in order:
		if not steps.has(id):
			out.append("order names unknown step '%s'" % id)
	for id: String in steps:
		if not order.has(id):
			out.append("step '%s' is not in order" % id)
		_validate_step(id, known_events, out)
	return out


func _validate_step(id: String, known_events: Dictionary, out: Array[String]) -> void:
	var s: Dictionary = step(id)
	for key: String in _STEP_REQUIRED:
		if not s.has(key):
			out.append("%s: missing key '%s'" % [id, key])
	if not s.has("trigger"):
		return
	if not PAUSE_POLICIES.has(str(s.get("pause", ""))):
		out.append("%s: unknown pause policy" % id)
	for cap: Variant in s.get("requires", []):
		if not capabilities.has(str(cap)):
			out.append("%s: requires unknown capability '%s'" % [id, cap])
	for pre: Variant in s.get("needs", []):
		if not preconditions.has(str(pre)):
			out.append("%s: needs unknown precondition '%s'" % [id, pre])
	if not seeds.has(str(s.get("seed", ""))):
		out.append("%s: unknown seed '%s'" % [id, s.get("seed", "")])
	_validate_trigger(id, s.get("trigger", {}), known_events, out)
	for extra: Variant in s.get("extra_triggers", []):
		var e: Dictionary = extra as Dictionary
		if not capabilities.has(str(e.get("capability", ""))):
			out.append("%s: extra trigger names unknown capability" % id)
		_validate_trigger(id, {"all": e.get("all", [])}, known_events, out)
	for key: Variant in [s.get("goal_key", ""), s.get("action_key", "")] + (s.get("hint_keys", []) as Array):
		if not copy.has(str(key)):
			out.append("%s: missing copy '%s'" % [id, key])
	if (s.get("hint_keys", []) as Array).size() != 3:
		out.append("%s: hint_keys must hold 3 keys" % id)
	for suffix: String in ["title", "body", "action", "done"]:
		if not copy.has("tutorial.%s.%s" % [id, suffix]):
			out.append("%s: missing copy 'tutorial.%s.%s'" % [id, id, suffix])


func _validate_trigger(id: String, node: Variant, known_events: Dictionary, out: Array[String]) -> void:
	if not (node is Dictionary):
		out.append("%s: trigger node is not a dictionary" % id)
		return
	var d: Dictionary = node as Dictionary
	if d.has("all") or d.has("any"):
		var kids: Array = (d.get("all", d.get("any", [])) as Array)
		if kids.is_empty():
			out.append("%s: empty trigger group" % id)
		for kid: Variant in kids:
			_validate_trigger(id, kid, known_events, out)
		return
	var ev: String = str(d.get("event", ""))
	if not known_events.has(ev):
		out.append("%s: trigger event '%s' is not a known event" % [id, ev])
	var refs: Array = []
	for key: String in ["min", "after_clock"]:
		for v: Variant in (d.get(key, {}) as Dictionary).values():
			if v is String:
				refs.append(v)
	if d.get("count", 1) is String:
		refs.append(d["count"])
	for ref: Variant in refs:
		if param(id, str(ref)) == null:
			out.append("%s: trigger parameter '%s' does not resolve" % [id, ref])
