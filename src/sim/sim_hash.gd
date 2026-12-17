class_name SimHash
extends RefCounted
## Deterministic integer hash for the simulation (never the engine RNG).
## All intermediate products stay below 2^62 so 64-bit GDScript ints never overflow.

const MASK: int = 0xFFFFFFFF


## 32-bit integer finaliser (avalanche mix).
static func mix32(value: int) -> int:
	var x: int = value & MASK
	x = x ^ (x >> 16)
	x = (x * 0x2c1b3c6d) & MASK
	x = x ^ (x >> 12)
	x = (x * 0x297a2d39) & MASK
	x = x ^ (x >> 15)
	return x


## Folds one more value into a running hash.
static func combine(h: int, value: int) -> int:
	return mix32((h ^ (value & MASK)) + 0x9E3779B9)


## Hash of (seed, uid, day, slot) reduced to [0, span). Returns 0 when span <= 0.
static func hash_range(seed_value: int, uid: int, day: int, slot: int, span: int) -> int:
	if span <= 0:
		return 0
	var h: int = mix32(seed_value)
	h = combine(h, uid)
	h = combine(h, day)
	h = combine(h, slot)
	return h % span
