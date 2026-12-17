class_name AudioEventTable
extends RefCounted
## Data-driven audio configuration loaded from assets/data/audio_events.json: buses and their
## default dB, ducking rules, ambience/music time windows and the per-event table (priority,
## voice limit, cooldown, variants). Source of truth: design/audio/audio-direction.md.

const DEFAULT_PATH := "res://assets/data/audio_events.json"

## One row of the event table.
class EventDef extends RefCounted:
	var id: String = ""
	var group: String = "sfx"  ## Folder under the audio root: sfx, ui, ambience, music.
	var bus_key: String = "sfx"  ## Key into AudioEventTable.buses.
	var kind: String = "one_shot"  ## "one_shot", "loop" or "stinger".
	var variants: int = 1  ## Variant files expected (`<id>_01` ... `<id>_NN`); a bare `<id>.ogg` also works.
	var priority: int = 1  ## 0 (ambience) to 4 (ritual); higher survives voice stealing.
	var voices: int = 1  ## Max simultaneous voices of this id.
	var cooldown: float = 0.0  ## Minimum seconds between plays of this id.
	var max_speed: int = 10  ## Sim-driven cues are dropped above this sim speed.
	var sim_cue: bool = false  ## True for cues raised by the simulation (dropped when paused or too fast).
	var gain_db: float = 0.0
	var ducks: Array[String] = []  ## Duck rule names triggered while the cue plays.
	var hold_s: float = 0.0  ## Duck hold when the stream length is unknown.
	var optional: String = ""  ## Name of an AudioManager switch that must be on (e.g. "feed_tick").

## One bus: Godot bus name, baseline dB, default slider value and settings key.
class BusDef extends RefCounted:
	var key: String = ""
	var bus_name: String = ""
	var default_db: float = 0.0
	var default_volume: float = 1.0
	var setting: String = ""

## One ducking rule: target key -> dB offset, with attack and release seconds.
class DuckRule extends RefCounted:
	var name: String = ""
	var targets: Dictionary = {}
	var attack_s: float = 0.1
	var release_s: float = 1.0

var loaded: bool = false
var max_voices: int = 24
var pitch_jitter: float = 0.03
var gain_jitter_db: float = 1.5
var audio_root: String = "res://assets/audio"
var crossfade_ambience_s: float = 6.0
var crossfade_music_s: float = 4.0
var stinger_skip_fade_s: float = 0.15
var pause_lowpass_hz: float = 4000.0
var buses: Dictionary = {}  ## key -> BusDef
var bus_order: Array[String] = []
var events: Dictionary = {}  ## id -> EventDef
var ducks: Dictionary = {}  ## name -> DuckRule
var settings_defaults: Dictionary = {}
var hum_id: String = ""
var crowd_10x_id: String = ""
var hum_floors_min_db: float = -12.0
var hum_floors_full: int = 30
var weekend_crowd_db: float = 0.0
var crowd_speed_db: Dictionary = {}  ## speed (int) -> dB
var city_windows: Array[Dictionary] = []
var crowd_windows: Array[Dictionary] = []
var music_slots: Array[Dictionary] = []


## Loads the table from a JSON file; returns an unloaded (empty) table and logs on failure.
static func load_from_file(path: String = DEFAULT_PATH) -> AudioEventTable:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("AudioEventTable: cannot read %s" % path)
		return AudioEventTable.new()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("AudioEventTable: invalid JSON in %s" % path)
		return AudioEventTable.new()
	return from_dict(parsed as Dictionary)


## Builds a table from a parsed dictionary (tests use this with inline data).
static func from_dict(d: Dictionary) -> AudioEventTable:
	var t := AudioEventTable.new()
	var g: Dictionary = d.get("global", {})
	t.max_voices = int(g.get("max_voices", t.max_voices))
	t.pitch_jitter = float(g.get("pitch_jitter", t.pitch_jitter))
	t.gain_jitter_db = float(g.get("gain_jitter_db", t.gain_jitter_db))
	t.audio_root = String(g.get("audio_root", t.audio_root))
	t.crossfade_ambience_s = float(g.get("crossfade_ambience_s", t.crossfade_ambience_s))
	t.crossfade_music_s = float(g.get("crossfade_music_s", t.crossfade_music_s))
	t.stinger_skip_fade_s = float(g.get("stinger_skip_fade_s", t.stinger_skip_fade_s))
	t.pause_lowpass_hz = float(d.get("pause_lowpass_hz", t.pause_lowpass_hz))
	t.settings_defaults = (d.get("settings_defaults", {}) as Dictionary).duplicate()
	var bd: Dictionary = d.get("buses", {})
	for key: Variant in bd:
		var b: Dictionary = bd[key]
		var bus := BusDef.new()
		bus.key = String(key)
		bus.bus_name = String(b.get("bus", String(key).capitalize()))
		bus.default_db = float(b.get("default_db", 0.0))
		bus.default_volume = clampf(float(b.get("default_volume", 1.0)), 0.0, 1.0)
		bus.setting = String(b.get("setting", "audio." + bus.key))
		t.buses[bus.key] = bus
		t.bus_order.append(bus.key)
	var dk: Dictionary = d.get("ducks", {})
	for name: Variant in dk:
		var r: Dictionary = dk[name]
		var rule := DuckRule.new()
		rule.name = String(name)
		rule.targets = (r.get("targets", {}) as Dictionary).duplicate()
		rule.attack_s = float(r.get("attack_s", 0.1))
		rule.release_s = float(r.get("release_s", 1.0))
		t.ducks[rule.name] = rule
	var sg: Dictionary = d.get("speed_gain_db", {})
	t.weekend_crowd_db = float(sg.get("weekend_crowd", 0.0))
	var crowd_speed: Dictionary = sg.get("crowd", {})
	for s: Variant in crowd_speed:
		t.crowd_speed_db[int(String(s))] = float(crowd_speed[s])
	var amb: Dictionary = d.get("ambience", {})
	t.hum_id = String(amb.get("hum", ""))
	t.crowd_10x_id = String(amb.get("crowd_10x", ""))
	t.hum_floors_min_db = float(amb.get("hum_floors_min_db", t.hum_floors_min_db))
	t.hum_floors_full = int(amb.get("hum_floors_full", t.hum_floors_full))
	t.city_windows = _windows(amb.get("city", []))
	t.crowd_windows = _windows(amb.get("crowd", []))
	var mus: Dictionary = d.get("music", {})
	t.music_slots = _windows(mus.get("slots", []))
	var ed: Dictionary = d.get("events", {})
	for id: Variant in ed:
		var e: Dictionary = ed[id]
		var ev := EventDef.new()
		ev.id = String(id)
		ev.group = String(e.get("group", "sfx"))
		ev.bus_key = String(e.get("bus", "sfx"))
		ev.kind = String(e.get("kind", "one_shot"))
		ev.variants = maxi(1, int(e.get("variants", 1)))
		ev.priority = clampi(int(e.get("priority", 1)), 0, 4)
		ev.voices = maxi(1, int(e.get("voices", 1)))
		ev.cooldown = maxf(0.0, float(e.get("cooldown", 0.0)))
		ev.max_speed = int(e.get("max_speed", 10))
		ev.sim_cue = bool(e.get("sim_cue", false))
		ev.gain_db = float(e.get("gain_db", 0.0))
		ev.hold_s = float(e.get("hold_s", 0.0))
		ev.optional = String(e.get("optional", ""))
		for r: Variant in e.get("ducks", []):
			ev.ducks.append(String(r))
		t.events[ev.id] = ev
	t.loaded = not t.events.is_empty()
	return t


## Event row for `id`, or null.
func get_event(id: String) -> EventDef:
	return events.get(id) as EventDef


## Picks the entry whose [from, to) hour window contains `hour` (windows may wrap midnight,
## e.g. from 22 to 5). Returns "" when none match.
static func pick_window(windows: Array[Dictionary], hour: float) -> String:
	var h: float = fposmod(hour, 24.0)
	for w: Dictionary in windows:
		if in_window(h, float(w.get("from", 0.0)), float(w.get("to", 24.0))):
			return String(w.get("id", ""))
	return ""


## True when hour `h` (0..24) lies in [from, to), wrapping midnight when to <= from.
static func in_window(h: float, from_h: float, to_h: float) -> bool:
	if from_h < to_h:
		return h >= from_h and h < to_h
	return h >= from_h or h < to_h


## Music track for an hour; a slot may name a `weekend` replacement.
func music_for(hour: float, weekend: bool) -> String:
	var h: float = fposmod(hour, 24.0)
	for w: Dictionary in music_slots:
		if in_window(h, float(w.get("from", 0.0)), float(w.get("to", 24.0))):
			if weekend and w.has("weekend"):
				return String(w["weekend"])
			return String(w.get("id", ""))
	return ""


static func _windows(src: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if src is Array:
		for item: Variant in src as Array:
			if item is Dictionary:
				out.append(item as Dictionary)
	return out
