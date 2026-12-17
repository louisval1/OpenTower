class_name StateIO
extends RefCounted
## Validation helpers shared by the sim classes' to_dict()/load_dict(). Data read back from JSON has
## every number as float, so readers check "is a finite number" and cast explicitly.


## True when `v` is a finite int or float.
static func is_num(v: Variant) -> bool:
	var t: int = typeof(v)
	return t == TYPE_INT or (t == TYPE_FLOAT and is_finite(v))


## True when every key is present in `d` and holds a finite number.
static func nums(d: Dictionary, keys: Array) -> bool:
	for k: Variant in keys:
		if not d.has(k) or not is_num(d[k]):
			return false
	return true


## True when `d[key]` is an Array.
static func has_arr(d: Dictionary, key: String) -> bool:
	return d.has(key) and d[key] is Array


## True when `d[key]` is a Dictionary.
static func has_dict(d: Dictionary, key: String) -> bool:
	return d.has(key) and d[key] is Dictionary


## True when `d[key]` is a String.
static func has_str(d: Dictionary, key: String) -> bool:
	return d.has(key) and typeof(d[key]) == TYPE_STRING


## True when `d[key]` is a bool.
static func has_bool(d: Dictionary, key: String) -> bool:
	return d.has(key) and typeof(d[key]) == TYPE_BOOL


## True when `a` is an Array of exactly `n` finite numbers.
static func num_row(a: Variant, n: int) -> bool:
	if not (a is Array) or (a as Array).size() != n:
		return false
	for v: Variant in a:
		if not is_num(v):
			return false
	return true


## Int keys of a dictionary in ascending order.
static func sorted_int_keys(d: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for k: Variant in d.keys():
		out.append(int(k))
	out.sort()
	return out
