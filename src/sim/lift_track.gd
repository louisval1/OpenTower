class_name LiftTrack
extends RefCounted
## Pure helper: smooth visual car travel inside one game minute (presentation only, never saved or hashed).
## Knots are [start, s0, s1, ... s(n-1)] at times 0, 1/n, ... 1 of a minute: `start` is the car's floor position
## at the start of the minute, s(i) its position after sub-step i. Linear between knots.


## Floor position at `frac` (0..1) of the minute, given the start position and the n end-of-step samples.
static func interpolate(start: float, samples: Array[float], frac: float) -> float:
	var n: int = samples.size()
	if n == 0:
		return start
	var x: float = clampf(frac, 0.0, 1.0) * float(n)
	var i: int = mini(floori(x), n - 1)
	var a: float = start if i == 0 else samples[i - 1]
	return lerpf(a, samples[i], x - float(i))
