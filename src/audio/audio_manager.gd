class_name AudioManager
extends Node
## Audio runtime, registered as the autoload `Audio`.
##
## Owns the bus layout (created in code at startup, so it works unchanged on web), a pooled set
## of one-shot players, ambience/music crossfade layers, stingers and ducking. Cue rules (cooldown,
## voice limits, variants) come from assets/data/audio_events.json; the decisions themselves live in
## AudioVoiceGate. Files are loaded lazily from `res://assets/audio/<group>/<id>.ogg` (or
## `<id>_01.ogg` ... for variants) and missing files are skipped silently.
##
## Settings are persistence-agnostic: use set_volume/set_mute and load_settings/export_settings
## with the keys audio.master, audio.music, audio.ambience, audio.sfx, audio.ui, audio.mute and
## audio.mute_unfocused; volumes_changed fires after any change.

## Emitted after any volume, mute or mute-when-unfocused change.
signal volumes_changed

const MUSIC_BED_BUS: StringName = &"MusicBed"  ## Child of Music; music beds play here so stingers can duck them.
const MUTE_KEY: String = "audio.mute"
const MUTE_UNFOCUSED_KEY: String = "audio.mute_unfocused"
const LAYER_FADE_OUT_DB: float = -60.0

## Music-bed dimming on pause on top of the table's pause rule is part of the data (rule "pause").
## Soft rung-1 feed tick (sfx_ui_tick_note); off by default (design decision, audio-direction 7.3).
var feed_tick_enabled: bool = false
var table: AudioEventTable
var gate: AudioVoiceGate
var ducker: AudioDucker

var _volumes: Dictionary = {}  ## bus key -> float 0..1
var _mute: bool = false
var _mute_unfocused: bool = true
var _focused: bool = true
var _speed: int = 1
var _hour: float = 12.0
var _weekend: bool = false
var _floors: int = 0
var _rng := RandomNumberGenerator.new()  # audio-only RNG: never touches the sim's determinism
var _streams: Dictionary = {}  ## path -> AudioStream or null (null = known missing)
var _variants: Dictionary = {}  ## event id -> Array[AudioStream]
var _free_players: Array[AudioStreamPlayer] = []
var _all_players: Array[AudioStreamPlayer] = []
var _voice_players: Dictionary = {}  ## handle -> AudioStreamPlayer
var _stinger_handles: Array[int] = []
var _layers: Dictionary = {}  ## "hum"/"city"/"crowd"/"music" -> _Layer
var _lowpass_index: int = -1


## A crossfading loop slot: two players, one active.
class _Layer extends RefCounted:
	var a: AudioStreamPlayer
	var b: AudioStreamPlayer
	var active: AudioStreamPlayer
	var id: String = ""
	var gain_db: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	table = AudioEventTable.load_from_file()
	gate = AudioVoiceGate.new(table.max_voices)
	ducker = AudioDucker.new(table.ducks)
	reset_settings()
	_ensure_buses()
	_apply_buses()
	set_process(false)


func _process(delta: float) -> void:
	ducker.update(delta)
	_apply_buses()
	if ducker.is_idle():
		set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_apply_buses()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_apply_buses()


# --- settings contract ----------------------------------------------------------------


## Sets a slider (0..1) for `bus_key` ("master", "music", "ambience", "sfx", "ui") and applies it live.
## 0 mutes the bus. Unknown keys are ignored.
func set_volume(bus_key: String, v: float) -> void:
	if table == null or not table.buses.has(bus_key):
		return
	_volumes[bus_key] = AudioMix.sanitize_volume(v, float(_volumes.get(bus_key, 1.0)))
	_apply_buses()
	volumes_changed.emit()


## Current slider (0..1) for `bus_key`; 1.0 for unknown keys.
func get_volume(bus_key: String) -> float:
	return float(_volumes.get(bus_key, 1.0))


## Master mute switch (restores the previous volume when cleared).
func set_mute(on: bool) -> void:
	_mute = on
	_apply_buses()
	volumes_changed.emit()


## True when the mute switch is on.
func is_muted() -> bool:
	return _mute


## Mute while the window is unfocused.
func set_mute_unfocused(on: bool) -> void:
	_mute_unfocused = on
	_apply_buses()
	volumes_changed.emit()


## True when audio mutes on focus loss.
func is_mute_unfocused() -> bool:
	return _mute_unfocused


## Restores every setting to its default from the data file.
func reset_settings() -> void:
	for key: String in table.bus_order:
		_volumes[key] = (table.buses[key] as AudioEventTable.BusDef).default_volume
	_mute = bool(table.settings_defaults.get(MUTE_KEY, false))
	_mute_unfocused = bool(table.settings_defaults.get(MUTE_UNFOCUSED_KEY, true))


## Applies a settings dictionary (keys audio.*). Missing or invalid keys fall back to defaults.
## Unknown keys (e.g. audio.captions) are ignored. Emits volumes_changed once.
func load_settings(d: Dictionary) -> void:
	for key: String in table.bus_order:
		var bus: AudioEventTable.BusDef = table.buses[key]
		_volumes[key] = AudioMix.sanitize_volume(d.get(bus.setting), bus.default_volume)
	_mute = AudioMix.sanitize_bool(d.get(MUTE_KEY), bool(table.settings_defaults.get(MUTE_KEY, false)))
	_mute_unfocused = AudioMix.sanitize_bool(d.get(MUTE_UNFOCUSED_KEY),
			bool(table.settings_defaults.get(MUTE_UNFOCUSED_KEY, true)))
	_apply_buses()
	volumes_changed.emit()


## Current settings as a dictionary with the audio.* contract keys.
func export_settings() -> Dictionary:
	var out: Dictionary = {}
	for key: String in table.bus_order:
		out[(table.buses[key] as AudioEventTable.BusDef).setting] = float(_volumes.get(key, 1.0))
	out[MUTE_KEY] = _mute
	out[MUTE_UNFOCUSED_KEY] = _mute_unfocused
	return out


# --- cues -----------------------------------------------------------------------------


## Plays a one-shot event by id (also accepts the id without its "sfx_" prefix).
## Returns true when a voice started; false when gated (cooldown, voices, speed) or no file exists.
func play_sfx(id: String, gain_db: float = 0.0) -> bool:
	var def: AudioEventTable.EventDef = _find(id, ["", "sfx_"])
	if def == null or def.kind == "loop":
		return false
	return _play_def(def, gain_db)


## Plays a UI cue ("sfx_ui_button_click" or "button_click"). Returns true when a voice started.
func play_ui(id: String, gain_db: float = 0.0) -> bool:
	var def: AudioEventTable.EventDef = _find(id, ["", "sfx_ui_", "sfx_"])
	if def == null or def.kind == "loop":
		return false
	return _play_def(def, gain_db)


## Plays a stinger on the Music bus and applies its ducks (D1 ritual, D2 stinger).
## Returns true when it started.
func play_stinger(id: String, gain_db: float = 0.0) -> bool:
	var def: AudioEventTable.EventDef = _find(id, ["", "stg_"])
	if def == null:
		return false
	return _play_def(def, gain_db)


## Stops running stingers with a short fade and releases the ritual/stinger/urgent ducks at once.
func skip_ritual() -> void:
	for h: int in _stinger_handles.duplicate():
		var p: AudioStreamPlayer = _voice_players.get(h)
		if p != null and p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", LAYER_FADE_OUT_DB, maxf(table.stinger_skip_fade_s, 0.01))
			tw.tween_callback(_finish_voice.bind(p, true))
	_stinger_handles.clear()
	ducker.release_all(true)
	_apply_buses()


## Crossfades the music bed to `track` (id such as "mus_day_calm_loop"); "" fades it out.
func play_music(track: String) -> void:
	_set_layer("music", track, 0.0, table.crossfade_music_s, MUSIC_BED_BUS)


## Picks and plays the music bed for an hour of day (see music.slots in the data file).
func play_music_for_time(hour: float, weekend: bool = false) -> void:
	play_music(table.music_for(hour, weekend))


## Crossfades the time-of-day city and crowd beds (and starts the tower hum).
## `hour` is 0..24; `weekend` lowers the crowd bed (data: speed_gain_db.weekend_crowd).
func set_ambience_for_time(hour: float, weekend: bool = false) -> void:
	_hour = hour
	_weekend = weekend
	_refresh_ambience()


## Tells the audio about the sim speed (0 pause, 1, 3, 10): pause ducks and low-passes the beds
## (D3), 10x swaps in the busy crowd bed, 3x lifts the crowd bed.
func set_sim_speed(speed: int) -> void:
	_speed = speed
	if speed == 0:
		ducker.trigger("pause")
	else:
		ducker.release("pause")
	if _lowpass_index >= 0:
		var amb: int = AudioServer.get_bus_index((table.buses["ambience"] as AudioEventTable.BusDef).bus_name)
		if amb >= 0:
			AudioServer.set_bus_effect_enabled(amb, _lowpass_index, speed == 0)
	set_process(true)
	_refresh_ambience()


## Scales the tower hum with the number of built floors.
func set_tower_floors(floors: int) -> void:
	_floors = floors
	_refresh_ambience()


## True when an event's files could be found on disk (lazy; loads them).
func has_stream(id: String) -> bool:
	var def: AudioEventTable.EventDef = table.get_event(id)
	return def != null and not _variant_streams(def).is_empty()


# --- internals: playback ----------------------------------------------------------------


func _find(id: String, prefixes: Array[String]) -> AudioEventTable.EventDef:
	if table == null:
		return null
	for p: String in prefixes:
		var def: AudioEventTable.EventDef = table.get_event(p + id)
		if def != null:
			return def
	return null


func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


## True when the sim speed lets a cue through (sim cues need a running sim, at or below max_speed).
func _speed_allows(def: AudioEventTable.EventDef) -> bool:
	if not def.sim_cue:
		return true
	return _speed > 0 and _speed <= def.max_speed


func _play_def(def: AudioEventTable.EventDef, gain_db: float) -> bool:
	if not _speed_allows(def):
		return false
	if def.optional == "feed_tick" and not feed_tick_enabled:
		return false
	var streams: Array[AudioStream] = _variant_streams(def)
	if streams.is_empty():
		return false
	var d: AudioVoiceGate.Decision = gate.request(def.id, def.priority, def.voices, def.cooldown, _now())
	if not d.allowed:
		return false
	for h: int in d.stolen:
		var old: AudioStreamPlayer = _voice_players.get(h)
		if old != null:
			_finish_voice(old, false)
	var stream: AudioStream = streams[gate.pick_variant(def.id, streams.size(), _rng)]
	var player: AudioStreamPlayer = _acquire_player()
	player.stream = stream
	player.bus = StringName((table.buses[def.bus_key] as AudioEventTable.BusDef).bus_name if table.buses.has(def.bus_key) else "Master")
	player.pitch_scale = 1.0 + _rng.randf_range(-table.pitch_jitter, table.pitch_jitter)
	player.volume_db = gain_db + def.gain_db + _rng.randf_range(-table.gain_jitter_db, table.gain_jitter_db)
	player.set_meta(&"handle", d.handle)
	_voice_players[d.handle] = player
	if def.kind == "stinger":
		_stinger_handles.append(d.handle)
	player.play()
	if not def.ducks.is_empty():
		var hold: float = stream.get_length() if stream.get_length() > 0.0 else def.hold_s
		for rule: String in def.ducks:
			ducker.trigger(rule, hold)
		set_process(true)
	return true


func _acquire_player() -> AudioStreamPlayer:
	if not _free_players.is_empty():
		return _free_players.pop_back()
	var p := AudioStreamPlayer.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.finished.connect(_on_player_finished.bind(p))
	add_child(p)
	_all_players.append(p)
	return p


func _on_player_finished(p: AudioStreamPlayer) -> void:
	_finish_voice(p, true)


func _finish_voice(p: AudioStreamPlayer, _natural: bool) -> void:
	var handle: int = int(p.get_meta(&"handle", -1))
	if handle < 0:
		return  # already released (a stop() racing a finished signal)
	p.set_meta(&"handle", -1)
	p.stop()
	gate.release(handle)
	_voice_players.erase(handle)
	_stinger_handles.erase(handle)
	if not _free_players.has(p):
		_free_players.append(p)


## Existing stream files for an event, loaded lazily: `<id>_01..NN.ogg`, else `<id>.ogg`.
func _variant_streams(def: AudioEventTable.EventDef) -> Array[AudioStream]:
	if _variants.has(def.id):
		return _variants[def.id]
	var out: Array[AudioStream] = []
	for i in range(1, def.variants + 1):
		var s: AudioStream = _load_stream("%s/%s/%s_%02d.ogg" % [table.audio_root, def.group, def.id, i])
		if s != null:
			out.append(s)
	if out.is_empty():
		var single: AudioStream = _load_stream("%s/%s/%s.ogg" % [table.audio_root, def.group, def.id])
		if single != null:
			out.append(single)
	if def.kind == "loop":
		for s: AudioStream in out:
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
	# Only cache a found result: files may appear later (generated assets, hot reload).
	if not out.is_empty():
		_variants[def.id] = out
	return out


func _load_stream(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	if not ResourceLoader.exists(path):
		return null  # not cached: the file may be imported later
	var s: AudioStream = load(path) as AudioStream
	_streams[path] = s
	return s


# --- internals: layers (ambience, music) -------------------------------------------------


func _refresh_ambience() -> void:
	if table == null:
		return
	_set_layer("hum", table.hum_id, AudioMix.hum_gain_db(_floors, table.hum_floors_min_db, table.hum_floors_full),
			table.crossfade_ambience_s, &"Ambience")
	_set_layer("city", AudioEventTable.pick_window(table.city_windows, _hour), 0.0, table.crossfade_ambience_s, &"Ambience")
	var crowd_id: String = AudioEventTable.pick_window(table.crowd_windows, _hour)
	if _speed >= 10 and table.crowd_10x_id != "":
		crowd_id = table.crowd_10x_id
	var crowd_db: float = float(table.crowd_speed_db.get(_speed, 0.0)) + (table.weekend_crowd_db if _weekend else 0.0)
	_set_layer("crowd", crowd_id, crowd_db, table.crossfade_ambience_s, &"Ambience")


func _set_layer(layer_name: String, id: String, gain_db: float, fade_s: float, bus: StringName) -> void:
	var layer: _Layer = _layers.get(layer_name)
	if layer == null:
		layer = _Layer.new()
		layer.a = _make_layer_player(bus)
		layer.b = _make_layer_player(bus)
		_layers[layer_name] = layer
	layer.gain_db = gain_db
	if id == layer.id:
		if layer.active != null:
			_fade_player(layer.active, gain_db, 0.5, false)
		return
	var old: AudioStreamPlayer = layer.active
	var streams: Array[AudioStream] = []
	var def: AudioEventTable.EventDef = table.get_event(id)
	if def != null:
		streams = _variant_streams(def)
	layer.id = id
	if old != null:
		_fade_player(old, LAYER_FADE_OUT_DB, fade_s, true)
	if streams.is_empty():
		layer.active = null
		return
	var nxt: AudioStreamPlayer = layer.b if old == layer.a else layer.a
	_kill_fade(nxt)
	nxt.stream = streams[0]
	nxt.volume_db = LAYER_FADE_OUT_DB
	nxt.play()
	layer.active = nxt
	_fade_player(nxt, gain_db, fade_s, false)


## Tweens a player's volume; `stop_after` stops it at the end. Replaces any fade already running on it.
func _fade_player(p: AudioStreamPlayer, to_db: float, secs: float, stop_after: bool) -> void:
	_kill_fade(p)
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, maxf(secs, 0.01))
	if stop_after:
		tw.tween_callback(p.stop)
	p.set_meta(&"fade", tw)


func _kill_fade(p: AudioStreamPlayer) -> void:
	if not p.has_meta(&"fade"):
		return
	var tw: Tween = p.get_meta(&"fade") as Tween
	if tw != null and tw.is_valid():
		tw.kill()


func _make_layer_player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.bus = bus
	add_child(p)
	return p


# --- internals: buses -------------------------------------------------------------------


## Creates any missing bus (idempotent, so a hand-made default_bus_layout.tres also works):
## Music, Ambience, SFX, UI under Master, plus MusicBed under Music; a limiter on Master and a
## 4 kHz low-pass (disabled until pause) on Ambience.
func _ensure_buses() -> void:
	for key: String in table.bus_order:
		var bus: AudioEventTable.BusDef = table.buses[key]
		if AudioServer.get_bus_index(bus.bus_name) < 0:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus.bus_name)
			AudioServer.set_bus_send(idx, &"Master")
	if AudioServer.get_bus_index(MUSIC_BED_BUS) < 0:
		AudioServer.add_bus()
		var bed: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bed, MUSIC_BED_BUS)
		AudioServer.set_bus_send(bed, &"Music")
	var master: int = AudioServer.get_bus_index(&"Master")
	if master >= 0 and AudioServer.get_bus_effect_count(master) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(master, lim)
	var amb_def: AudioEventTable.BusDef = table.buses.get("ambience")
	if amb_def != null:
		var amb: int = AudioServer.get_bus_index(amb_def.bus_name)
		if amb >= 0:
			_lowpass_index = -1
			for i in AudioServer.get_bus_effect_count(amb):
				if AudioServer.get_bus_effect(amb, i) is AudioEffectLowPassFilter:
					_lowpass_index = i
			if _lowpass_index < 0:
				var lp := AudioEffectLowPassFilter.new()
				lp.cutoff_hz = table.pause_lowpass_hz
				AudioServer.add_bus_effect(amb, lp)
				_lowpass_index = AudioServer.get_bus_effect_count(amb) - 1
				AudioServer.set_bus_effect_enabled(amb, _lowpass_index, false)


## Writes volume (default dB + slider + duck) and mute to every bus.
func _apply_buses() -> void:
	if table == null:
		return
	for key: String in table.bus_order:
		var bus: AudioEventTable.BusDef = table.buses[key]
		var idx: int = AudioServer.get_bus_index(bus.bus_name)
		if idx < 0:
			continue
		var v: float = float(_volumes.get(key, 1.0))
		AudioServer.set_bus_volume_db(idx, AudioMix.volume_to_db(bus.default_db, v) + ducker.offset_db(key))
		var muted: bool = AudioMix.is_silent(v)
		if key == "master":
			muted = muted or AudioMix.master_muted(_mute, _mute_unfocused, _focused)
		AudioServer.set_bus_mute(idx, muted)
	var bed: int = AudioServer.get_bus_index(MUSIC_BED_BUS)
	if bed >= 0:
		AudioServer.set_bus_volume_db(bed, ducker.offset_db("music_bed"))
