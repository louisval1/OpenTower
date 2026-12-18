class_name IncrementalJson
extends RefCounted
## Compact JSON writer (same text as `JSON.stringify(value, "", true, true)`; full precision, so floats read back bit-identical) that runs in time slices.
## Large containers are walked element by element, so a multi-megabyte save is encoded over several
## frames instead of one long stall. Small subtrees go through the native stringifier.
##
## Usage: `var j := IncrementalJson.new(value, sink)`, then `while not j.step(2000): await frame`.
## `sink` is a Callable(text: String) -> void that receives the output in order.

const DEEP_LEVELS: int = 4  ## containers at depth < this are always walked
const WALK_MIN_SIZE: int = 32  ## deeper containers are walked only when larger than this
const FLUSH_BYTES: int = 65536

var _sink: Callable
var _stack: Array[Dictionary] = []
var _buf: PackedStringArray = PackedStringArray()
var _buf_len: int = 0
var _started: bool = false
var _root: Variant

## True once everything has been sent to the sink.
var done: bool = false


func _init(value: Variant, sink: Callable) -> void:
	_root = value
	_sink = sink


## Encodes for about `budget_usec` microseconds. Returns true when finished.
func step(budget_usec: int) -> bool:
	if done:
		return true
	var t0: int = Time.get_ticks_usec()
	if not _started:
		_started = true
		_emit_value(_root, 0)
	while not _stack.is_empty():
		var f: Dictionary = _stack.back()
		var n: int = f["n"]
		var i: int = f["i"]
		var is_dict: bool = f["dict"]
		if i >= n:
			_put("}" if is_dict else "]")
			_stack.pop_back()
			continue
		if i > 0:
			_put(",")
		f["i"] = i + 1
		if is_dict:
			var key: Variant = (f["keys"] as Array)[i]
			_put(JSON.stringify(str(key)))
			_put(":")
			_emit_value((f["c"] as Dictionary)[key], f["depth"] + 1)
		else:
			_emit_value((f["c"] as Array)[i], f["depth"] + 1)
		if Time.get_ticks_usec() - t0 >= budget_usec:
			_flush()
			return false
	_flush()
	done = true
	return true


func _emit_value(v: Variant, depth: int) -> void:
	var t: int = typeof(v)
	if t == TYPE_DICTIONARY and _walk(v.size(), depth):
		var d: Dictionary = v
		var keys: Array = d.keys()
		keys.sort()
		_put("{")
		_stack.append({"c": d, "keys": keys, "n": keys.size(), "i": 0, "dict": true, "depth": depth})
	elif t == TYPE_ARRAY and _walk(v.size(), depth):
		var a: Array = v
		_put("[")
		_stack.append({"c": a, "n": a.size(), "i": 0, "dict": false, "depth": depth})
	else:
		_put(JSON.stringify(v, "", true, true))


func _walk(size: int, depth: int) -> bool:
	return size > 0 and (depth < DEEP_LEVELS or size > WALK_MIN_SIZE)


func _put(s: String) -> void:
	_buf.append(s)
	_buf_len += s.length()
	if _buf_len >= FLUSH_BYTES:
		_flush()


func _flush() -> void:
	if _buf_len > 0:
		_sink.call("".join(_buf))
		_buf = PackedStringArray()
		_buf_len = 0
