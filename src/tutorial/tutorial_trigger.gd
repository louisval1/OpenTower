class_name TutorialTrigger
extends RefCounted
## Evaluates one step's trigger tree against a stream of probe events.
##
## Implements: design/quick-specs/tutorial-onboarding-design.md section 4 (triggers) and section 5
## ("the step watches its trigger continuously"). A leaf, once satisfied, stays satisfied, so
## `all` groups complete in any order and "different valid route" actions still count.
##
## TriggerNode grammar (JSON):
##   {"all": [node, ...]}  {"any": [node, ...]}
##   {"event": name, "match": {key: value}, "min": {key: number|param}, "after_clock": {"day": p, "minute": p},
##    "count": n|param}
## A string value in `min`, `after_clock` or `count` is a parameter name resolved by the injected resolver.

class TriggerNode extends RefCounted:
	var kind: String = "leaf"  ## "leaf", "all" or "any"
	var kids: Array[TriggerNode] = []
	var spec: Dictionary = {}
	var satisfied: bool = false
	var hits: int = 0

var _root: TriggerNode
var _leaves: Array[TriggerNode] = []
var _resolve: Callable  ## Callable(name: String) -> Variant


## Builds an evaluator. `resolve` maps a parameter name to its value.
static func build(trigger: Dictionary, resolve: Callable) -> TutorialTrigger:
	var t := TutorialTrigger.new()
	t._resolve = resolve
	t._root = t._compile(trigger)
	return t


## Feeds one event; returns true when the whole tree is satisfied (also on later calls).
func feed(event: String, payload: Dictionary) -> bool:
	for leaf: TriggerNode in _leaves:
		if leaf.satisfied or str(leaf.spec.get("event", "")) != event:
			continue
		if _matches(leaf.spec, payload):
			leaf.hits += 1
			if leaf.hits >= _count_needed(leaf.spec):
				leaf.satisfied = true
	return is_satisfied()


## True when the whole tree is satisfied.
func is_satisfied() -> bool:
	return _eval(_root)


## Forgets all progress (step_regress reverts to the step start).
func reset() -> void:
	for leaf: TriggerNode in _leaves:
		leaf.satisfied = false
		leaf.hits = 0


## Names of events of leaves not yet satisfied (for hints and tests).
func pending_events() -> Array[String]:
	var out: Array[String] = []
	for leaf: TriggerNode in _leaves:
		if not leaf.satisfied:
			out.append(str(leaf.spec.get("event", "")))
	return out


func _compile(d: Dictionary) -> TriggerNode:
	var n := TriggerNode.new()
	if d.has("all") or d.has("any"):
		n.kind = "all" if d.has("all") else "any"
		for kid: Variant in (d[n.kind] as Array):
			n.kids.append(_compile(kid as Dictionary))
	else:
		n.spec = d
		_leaves.append(n)
	return n


func _eval(n: TriggerNode) -> bool:
	if n.kind == "leaf":
		return n.satisfied
	if n.kind == "all":
		for k: TriggerNode in n.kids:
			if not _eval(k):
				return false
		return true
	for k: TriggerNode in n.kids:
		if _eval(k):
			return true
	return false


func _value(v: Variant) -> Variant:
	return _resolve.call(v) if v is String else v


func _count_needed(spec: Dictionary) -> int:
	return int(_value(spec.get("count", 1)))


func _matches(spec: Dictionary, payload: Dictionary) -> bool:
	var want: Dictionary = spec.get("match", {}) as Dictionary
	for k: String in want:
		if not payload.has(k) or payload[k] != want[k]:
			return false
	var mins: Dictionary = spec.get("min", {}) as Dictionary
	for k: String in mins:
		if not payload.has(k):
			return false
		var bound: Variant = _value(mins[k])
		if bound == null or float(payload[k]) < float(bound):
			return false
	if spec.has("after_clock"):
		var ac: Dictionary = spec["after_clock"] as Dictionary
		if not (payload.has("day") and payload.has("minute")):
			return false
		var day: int = int(_value(ac.get("day", 0)))
		var minute: int = int(_value(ac.get("minute", 0)))
		var pd: int = int(payload["day"])
		if pd < day or (pd == day and int(payload["minute"]) < minute):
			return false
	return true
