class_name GlowModel
extends RefCounted
## Pure lit-window / lamp glow gate: which room glows how much, and in which tint.
## No scene access, no randomness, no clock reads: same inputs, same output, after load too.
##
## Implements design/quick-specs/day-night-lighting.md section 2 (target level only; the fade
## over 15 game minutes lives in GlowLayer). Mask naming: design/asset-requests/AR-011-day-night-glow.md.
##
## LIVE occupancy: `present` is the number of people inside the room this game minute. A room lights while
## present > 0 and goes dark when the last person leaves (GlowLayer holds the switch-off by off_delay).
## Rules live in assets/data/glow_rules.json (schema in its _doc field). Per family:
##  office: desk lamp (~10%) / cleaner light (~8%) when empty.
##  apartment: `present` = residents home (they are counted while asleep); lit while awake, after the hash
##    bedtime a hash subset keeps a dim cool TV-flicker level. Residents out = dark.
##  hotel: `present` = 1 while the guest is checked in (main.gd), 0 when vacant or dirty = dark. Bedside lamp
##    subset after bedtime; penthouse bedtime is 90 min later.
##  snack bar, bistro, boutique, event hall, cinema: lit while present; after the last one leaves a dim
##    "closing-up" lamp for `closing.minutes` (needs `empty_minutes`, tracked by GlowLayer), then dark.
##    Cinema also holds a marquee lamp 17:00-23:00 when empty; clinic a steady night-light.
##  car park, recycling plant, sky lobby, security, lobby, stairs: steady lamps (always).
## Day lights: rule `day_level` (default 0) is the level while the darkness gate is closed and people are inside
##  (staffed workplaces, lobby steady); homes keep 0 so residents' lights stay off by day and switch on as it
##  gets dark (per-placement threshold, one by one). Result = gate*night + (1 - gate)*day.
## Fades (6 min) smooth the flicker down to a gentle shimmer; flicker is hash-stepped, never RNG.

const SALT_TH := 0x6C0A01
const SALT_TINT := 0x6C0A02
const SALT_BED := 0x6C0A03
const SALT_LAMP := 0x6C0A04
const TH_BASE := 0.15
const TH_SPREAD := 0.55
const TH_WIDTH := 0.2
const SHIFT_TO := 1080  ## 18:00: the desk lamp window opens.
const LAMP_UNTIL := 1380  ## 23:00
const LAMP_FRACTION := 0.10  ## Offices that keep a desk lamp after hours when empty (h4 < this).
const LAMP_LEVEL := 0.35
const CLEANER_FRACTION := 0.08  ## Offices with a cleaner light (h4 in [LAMP_FRACTION, LAMP_FRACTION + this)).
const CLEANER_LEVEL := 0.3
const CLEANER_FROM := 1140  ## 19:00
const CLEANER_TO := 1260  ## 21:00
const BED_BASE := 1350.0  ## 22:30
const BED_SPAN := 150.0  ## to 01:00
const WAKE_BASE := 330.0  ## 05:30
const WAKE_SPAN := 60.0
const WAKE_MAX := 405.0  ## 06:45: no home lamp is lit by wake-up after this, whatever the shift.
const MAX_OFF_DELAY := 3.0  ## Game minutes a switch-off waits (scaled by h3).
const TINT_NEUTRAL := Color.WHITE
const TINT_SOFT := Color("#FFD9A0")
const TINT_DEEP := Color("#FFB066")  ## Used at 90%.
const TINT_BRASS := Color("#FFD08A")
const TINT_COOL := Color("#E6F0FF")

const RULES_PATH := "res://assets/data/glow_rules.json"
const SALT_FLICKER := 0x6C0A05
static var _rules: Dictionary = {}
static var _rules_loaded: bool = false


## Rule table (def id -> rule Dictionary), loaded once from RULES_PATH. Missing file = nothing glows.
static func rules() -> Dictionary:
	if not _rules_loaded:
		_rules_loaded = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
		if parsed is Dictionary and (parsed as Dictionary).get("rules") is Dictionary:
			_rules = (parsed as Dictionary)["rules"] as Dictionary
		else:
			push_warning("GlowModel: %s missing or invalid, no room will glow" % RULES_PATH)
	return _rules


## True when the def id can glow at all (everything else never lights).
static func has_glow(def_id: String) -> bool:
	return rules().has(def_id)


## Hash in [0, 1) of (salt, placement uid, cell). Index 1..4 = h1 (threshold), h2 (tint), h3 (bedtime, off delay), h4 (desk lamp / cleaner).
static func hash01(index: int, uid: int, cell: Vector2i) -> float:
	var salt: int = [SALT_TH, SALT_TINT, SALT_BED, SALT_LAMP][clampi(index, 1, 4) - 1]
	var h: int = SimHash.mix32(salt)
	h = SimHash.combine(h, uid)
	h = SimHash.combine(h, cell.x)
	h = SimHash.combine(h, cell.y)
	return float(h) / 4294967296.0


## Darkness threshold at which the room starts to light.
static func threshold(uid: int, cell: Vector2i, def_id: String) -> float:
	var rule: Dictionary = rules().get(def_id, {}) as Dictionary
	if rule.has("th"):
		return float(rule["th"])
	var lo: float = float(rule.get("th_min", TH_BASE))
	var hi: float = float(rule.get("th_max", TH_BASE + TH_SPREAD))
	return lo + (hi - lo) * hash01(1, uid, cell)


## Target glow level 0..1 (before the 0.6 alpha scale and before fading).
## `present`: people inside the room right now; `leased`: the room has a tenant (only the office desk lamp
## needs one); `minute_of_day` 0..1439; `empty_minutes`: game minutes since the last person left (default
## unknown = long ago, so no closing-up lamp; GlowLayer supplies it).
## `residents_asleep`: -1 = unknown (hash bedtime, hotels), 0 = awake, 1 = all residents asleep per PeopleView.all_asleep_time
## (used only by rules with "sleep_from_residents": true, see `follows_residents`).
static func glow_level(uid: int, cell: Vector2i, def_id: String, present: int, minute_of_day: int, darkness: float, leased: bool = true, empty_minutes: float = 1.0e9, residents_asleep: int = -1) -> float:
	if not rules().has(def_id):
		return 0.0
	var rule: Dictionary = rules()[def_id] as Dictionary
	var th: float = threshold(uid, cell, def_id)
	var gate_dark: float = smoothstep(th, th + TH_WIDTH, darkness)
	var day_peak: float = clampf(float(rule.get("day_level", 0.0)), 0.0, 1.0)
	var inside: bool = present > 0
	# Daylight share (1 - gate_dark): interior lights only while people are inside (always-rooms: steady).
	var day_part: float = 0.0
	if day_peak > 0.0 and (inside or str(rule["use"]) == "always"):
		day_part = (1.0 - gate_dark) * day_peak
	if gate_dark <= 0.0:
		return day_part
	var m: int = posmod(minute_of_day, 1440)
	var peak: float = float(rule["level"])
	match str(rule["use"]):
		"occupied":
			if not inside:
				peak = _empty_level(rule, m, empty_minutes)
		"office":
			if not inside:
				peak = _empty_office_level(hash01(4, uid, cell), m, leased)
		"bedtime":
			if not inside:
				peak = 0.0
			elif _is_sleeping(rule, uid, cell, m, residents_asleep):
				peak = _night_lamp_level(rule, hash01(4, uid, cell), uid, m)
	return gate_dark * peak + day_part


## True when the room is in its asleep / late-lamp state: residents asleep AND this placement is in the
## bedside / TV lamp subset AND the darkness gate is open. The layer then draws the `_glow_night` mask
## (bedside / TV only) instead of the main-lights mask. False for non-bedtime rules and in the evening.
static func night_lamp_active(uid: int, cell: Vector2i, def_id: String, minute: int, darkness: float, residents_asleep: int = -1) -> bool:
	var rule: Dictionary = rules().get(def_id, {}) as Dictionary
	if str(rule.get("use", "")) != "bedtime":
		return false
	var lamp: Dictionary = rule.get("night_lamp", {}) as Dictionary
	if lamp.is_empty() or hash01(4, uid, cell) >= float(lamp["fraction"]):
		return false
	if darkness <= threshold(uid, cell, def_id):
		return false
	return _is_sleeping(rule, uid, cell, posmod(minute, 1440), residents_asleep)


## True when the rule takes its sleep state from the room's residents (PeopleView sleep window), not the hash bedtime.
static func follows_residents(def_id: String) -> bool:
	return bool((rules().get(def_id, {}) as Dictionary).get("sleep_from_residents", false))


## True for rules whose lights keep the hash bedtime while no resident/guest is in the room (hotel rooms with the guest out).
static func legacy_when_empty(def_id: String) -> bool:
	return bool((rules().get(def_id, {}) as Dictionary).get("legacy_when_empty", false))


static func _is_sleeping(rule: Dictionary, uid: int, cell: Vector2i, m: int, residents_asleep: int) -> bool:
	if residents_asleep >= 0 and bool(rule.get("sleep_from_residents", false)):
		return residents_asleep == 1
	return _asleep_for(rule, hash01(3, uid, cell), m)


## Asleep test for a rule: optional `sleep` {bed, bed_span, wake, wake_span} (minutes of day) else the
## legacy 22:30 + 150 h3 / 05:30 + 60 h3 window; plus `bed_shift`.
static func _asleep_for(rule: Dictionary, h3: float, m: int) -> bool:
	var sl: Dictionary = rule.get("sleep", {}) as Dictionary
	return is_asleep(h3, m, float(rule.get("bed_shift", 0)), float(sl.get("bed", BED_BASE)),
			float(sl.get("bed_span", BED_SPAN)), float(sl.get("wake", WAKE_BASE)), float(sl.get("wake_span", WAKE_SPAN)))


## Empty "occupied" room: closing-up lamp right after the last person left, else the idle lamp, else dark.
static func _empty_level(rule: Dictionary, m: int, empty_minutes: float) -> float:
	var closing: Dictionary = rule.get("closing", {}) as Dictionary
	if not closing.is_empty() and empty_minutes < float(closing["minutes"]):
		return float(closing["level"])
	var idle: Dictionary = rule.get("idle", {}) as Dictionary
	if idle.is_empty():
		return 0.0
	var from: int = int(idle.get("from", 0))
	var to: int = int(idle.get("to", 1440))
	if m >= from and m < to:
		return float(idle["level"])
	return 0.0


## Asleep occupants: a hash subset keeps a dim lamp; flicker > 0 modulates it (TV) in hash steps per game time.
static func _night_lamp_level(rule: Dictionary, h4: float, uid: int, m: int) -> float:
	var lamp: Dictionary = rule.get("night_lamp", {}) as Dictionary
	if lamp.is_empty() or h4 >= float(lamp["fraction"]):
		return 0.0
	var level: float = float(lamp["level"])
	var flicker: float = float(lamp.get("flicker", 0.0))
	if flicker > 0.0:
		var step: int = m / maxi(1, int(lamp.get("flicker_step", 3)))
		var h: int = SimHash.combine(SimHash.mix32(SALT_FLICKER), uid)
		h = SimHash.combine(h, step)
		level += flicker * (float(h) / 4294967296.0 - 0.5)
	return level


## Level of an office with nobody inside: desk lamp (leased, 18:00-23:00) or cleaner light (19:00-21:00).
static func _empty_office_level(h4: float, m: int, leased: bool) -> float:
	if h4 < LAMP_FRACTION:
		return LAMP_LEVEL if (leased and m >= SHIFT_TO and m < LAMP_UNTIL) else 0.0
	if h4 < LAMP_FRACTION + CLEANER_FRACTION:
		return CLEANER_LEVEL if (m >= CLEANER_FROM and m < CLEANER_TO) else 0.0
	return 0.0


## True between bedtime and wake-up (defaults 22:30 + 150 h3 / 05:30 + 60 h3, shift added, wake capped at 06:45).
static func is_asleep(h3: float, minute_of_day: int, shift: float = 0.0, bed_base: float = BED_BASE,
		bed_span: float = BED_SPAN, wake_base: float = WAKE_BASE, wake_span: float = WAKE_SPAN) -> bool:
	var bed: float = bed_base + bed_span * h3 + shift
	var wake: float = minf(wake_base + wake_span * h3 + shift, WAKE_MAX)
	if bed >= 2880.0:
		bed -= 1440.0
	var m: float = float(minute_of_day)
	if bed >= 1440.0:  # bedtime past midnight: the off window is [bed - 1440, wake)
		return m >= bed - 1440.0 and m < wake
	return m >= bed or m < wake


## Game minutes a switch-off is held back (0..MAX_OFF_DELAY), per placement.
static func off_delay(uid: int, cell: Vector2i) -> float:
	return MAX_OFF_DELAY * hash01(3, uid, cell)


## Multiply tint applied to the baked mask colour (h2 pick unless the rule fixes one).
static func tint(uid: int, cell: Vector2i, def_id: String) -> Color:
	var rule: Dictionary = rules().get(def_id, {}) as Dictionary
	if rule.has("tint"):
		return Color(str(rule["tint"]))
	var h2: float = hash01(2, uid, cell)
	if h2 < 0.45:
		return TINT_NEUTRAL
	if h2 < 0.80:
		return TINT_SOFT
	return Color(TINT_DEEP.r * 0.9, TINT_DEEP.g * 0.9, TINT_DEEP.b * 0.9)
