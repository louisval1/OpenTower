class_name AudioVoiceGate
extends RefCounted
## Decides whether a cue may play: per-event cooldown, per-event voice limit, global voice cap
## with priority stealing (lowest priority first, oldest first), and no-immediate-repeat variant
## rotation. Pure logic with injected time so it is unit-testable; it owns no players.

## The answer to request(): `handle` identifies the voice (pass to release()); `stolen` lists voices
## the caller must stop because they were dropped to make room.
class Decision extends RefCounted:
	var allowed: bool = false
	var handle: int = -1
	var stolen: Array[int] = []
	var reason: String = ""  ## "", "cooldown", "voice_limit" or "global_cap" when denied.

class _Voice extends RefCounted:
	var handle: int = 0
	var id: String = ""
	var priority: int = 0
	var start: float = 0.0
	var seq: int = 0

var max_voices: int = 24
var _voices: Dictionary = {}  ## handle -> _Voice
var _last_play: Dictionary = {}  ## id -> time of last allowed play
var _last_variant: Dictionary = {}  ## id -> last variant index
var _next_handle: int = 1


func _init(p_max_voices: int = 24) -> void:
	max_voices = p_max_voices


## Asks to play `id`. On success the voice is registered and `handle` is valid until release().
func request(id: String, priority: int, voice_limit: int, cooldown: float, now: float) -> Decision:
	var d := Decision.new()
	if cooldown > 0.0 and _last_play.has(id) and now - float(_last_play[id]) < cooldown:
		d.reason = "cooldown"
		return d
	var steal: Array[int] = []
	var same: Array[_Voice] = []
	for v: _Voice in _voices.values():
		if v.id == id:
			same.append(v)
	if same.size() >= voice_limit:
		var oldest: _Voice = _oldest(same)
		if oldest.priority > priority:
			d.reason = "voice_limit"
			return d
		steal.append(oldest.handle)
	if _voices.size() - steal.size() >= max_voices:
		var rest: Array[_Voice] = []
		for v: _Voice in _voices.values():
			if not steal.has(v.handle):
				rest.append(v)
		var victim: _Voice = _lowest(rest)
		if victim == null or victim.priority > priority:
			d.reason = "global_cap"
			return d
		steal.append(victim.handle)
	for h: int in steal:
		_voices.erase(h)
	var nv := _Voice.new()
	nv.handle = _next_handle
	_next_handle += 1
	nv.seq = nv.handle
	nv.id = id
	nv.priority = priority
	nv.start = now
	_voices[nv.handle] = nv
	_last_play[id] = now
	d.allowed = true
	d.handle = nv.handle
	d.stolen = steal
	return d


## Frees a voice (its stream finished or was stopped). Unknown handles are ignored.
func release(handle: int) -> void:
	_voices.erase(handle)


## Number of live voices, optionally only those of `id`.
func active_count(id: String = "") -> int:
	if id == "":
		return _voices.size()
	var n: int = 0
	for v: _Voice in _voices.values():
		if v.id == id:
			n += 1
	return n


## True when `handle` is still a live voice.
func is_active(handle: int) -> bool:
	return _voices.has(handle)


## Forgets all voices, cooldowns and rotation state.
func reset() -> void:
	_voices.clear()
	_last_play.clear()
	_last_variant.clear()


## Picks a variant index in [0, count) that differs from the previous pick for `id` (when count > 1).
func pick_variant(id: String, count: int, rng: RandomNumberGenerator) -> int:
	if count <= 1:
		_last_variant[id] = 0
		return 0
	var last: int = int(_last_variant.get(id, -1))
	var pick: int = rng.randi_range(0, count - 1)
	if pick == last:
		pick = (pick + 1 + rng.randi_range(0, count - 2)) % count
	_last_variant[id] = pick
	return pick


static func _oldest(list: Array[_Voice]) -> _Voice:
	var best: _Voice = list[0]
	for v: _Voice in list:
		if v.seq < best.seq:
			best = v
	return best


## Lowest priority; among equals the oldest.
static func _lowest(list: Array[_Voice]) -> _Voice:
	var best: _Voice = null
	for v: _Voice in list:
		if best == null or v.priority < best.priority or (v.priority == best.priority and v.seq < best.seq):
			best = v
	return best
