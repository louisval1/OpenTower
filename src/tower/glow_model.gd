class_name GlowModel
extends RefCounted
## Pure lit-window / lamp glow gate: which room glows how much, and in which tint.
## No scene access, no randomness, no clock reads: same inputs, same output, after load too.
##
## Implements design/quick-specs/day-night-lighting.md section 2 (target level only; the fade
## over 15 game minutes lives in GlowLayer). Mask naming: design/asset-requests/AR-011-day-night-glow.md.
##
## RULES per def id (data, tune here): use = "occupied" | "always" | "bedtime" (occupied and
## follows bedtime) | "shift" (occupied, office shift plus stragglers); level = peak level;
## th = fixed threshold (omit to spread 0.15 + 0.55 * h1); tint = fixed tint (omit for the h2 pick).

const SALT_TH := 0x6C0A01
const SALT_TINT := 0x6C0A02
const SALT_BED := 0x6C0A03
const TH_BASE := 0.15
const TH_SPREAD := 0.55
const TH_WIDTH := 0.2
const SHIFT_FROM := 480  ## 08:00
const SHIFT_TO := 1080  ## 18:00
const STRAGGLER_FRACTION := 0.15
const STRAGGLER_UNTIL := 1380  ## 23:00
const BED_BASE := 1350.0  ## 22:30
const BED_SPAN := 150.0  ## to 01:00
const WAKE_BASE := 330.0  ## 05:30
const WAKE_SPAN := 60.0
const MAX_OFF_DELAY := 20.0  ## Game minutes a switch-off waits (scaled by h3).
const TINT_NEUTRAL := Color.WHITE
const TINT_SOFT := Color("#FFD9A0")
const TINT_DEEP := Color("#FFB066")  ## Used at 90%.
const TINT_BRASS := Color("#FFD08A")
const TINT_COOL := Color("#E6F0FF")

const RULES := {
	"office": {"use": "shift", "level": 1.0},
	"apartment": {"use": "bedtime", "level": 1.0},
	"hotel_single": {"use": "bedtime", "level": 1.0},
	"hotel_double": {"use": "bedtime", "level": 1.0},
	"hotel_penthouse": {"use": "bedtime", "level": 1.0},
	"snack_bar": {"use": "occupied", "level": 1.0},
	"cleaning_crew": {"use": "occupied", "level": 1.0},
	"security_post": {"use": "always", "level": 0.8, "tint": TINT_COOL},
	"lobby": {"use": "always", "level": 1.0, "th": 0.15, "tint": TINT_BRASS},
	"stairs": {"use": "always", "level": 0.7},
	"bistro": {"use": "occupied", "level": 1.0, "th": 0.1},
	"event_hall": {"use": "occupied", "level": 1.0, "th": 0.1},
	"cinema": {"use": "occupied", "level": 1.0, "th": 0.1},
}


## True when the def id can glow at all (everything else never lights).
static func has_glow(def_id: String) -> bool:
	return RULES.has(def_id)


## Hash in [0, 1) of (salt, placement uid, cell). Index 1..3 = h1 (threshold), h2 (tint), h3 (bedtime).
static func hash01(index: int, uid: int, cell: Vector2i) -> float:
	var salt: int = [SALT_TH, SALT_TINT, SALT_BED][clampi(index, 1, 3) - 1]
	var h: int = SimHash.mix32(salt)
	h = SimHash.combine(h, uid)
	h = SimHash.combine(h, cell.x)
	h = SimHash.combine(h, cell.y)
	return float(h) / 4294967296.0


## Darkness threshold at which the room starts to light.
static func threshold(uid: int, cell: Vector2i, def_id: String) -> float:
	var rule: Dictionary = RULES.get(def_id, {}) as Dictionary
	if rule.has("th"):
		return float(rule["th"])
	return TH_BASE + TH_SPREAD * hash01(1, uid, cell)


## Target glow level 0..1 (before the 0.6 alpha scale and before fading).
## `occupied`: workers / residents / guest / staff present per the sim; `minute_of_day` 0..1439.
static func glow_level(uid: int, cell: Vector2i, def_id: String, occupied: bool, minute_of_day: int, darkness: float) -> float:
	if not RULES.has(def_id):
		return 0.0
	var rule: Dictionary = RULES[def_id] as Dictionary
	var th: float = threshold(uid, cell, def_id)
	var gate_dark: float = smoothstep(th, th + TH_WIDTH, darkness)
	if gate_dark <= 0.0:
		return 0.0
	var h3: float = hash01(3, uid, cell)
	var m: int = posmod(minute_of_day, 1440)
	var use: float = 1.0
	match str(rule["use"]):
		"always":
			use = 1.0
		"occupied":
			use = 1.0 if occupied else 0.0
		"shift":
			var straggler: bool = h3 < STRAGGLER_FRACTION and m >= SHIFT_FROM and m < STRAGGLER_UNTIL
			var on_shift: bool = m >= SHIFT_FROM and m < SHIFT_TO
			use = 1.0 if (occupied and (on_shift or straggler)) else 0.0
		"bedtime":
			use = 1.0 if (occupied and not is_asleep(h3, m)) else 0.0
	return gate_dark * use * float(rule["level"])


## True between bedtime (22:30 + 150 * h3 min) and wake-up (05:30 + 60 * h3 min).
static func is_asleep(h3: float, minute_of_day: int) -> bool:
	var bed: float = BED_BASE + BED_SPAN * h3
	var wake: float = WAKE_BASE + WAKE_SPAN * h3
	var m: float = float(minute_of_day)
	if bed >= 1440.0:  # bedtime past midnight: the off window is [bed - 1440, wake)
		return m >= bed - 1440.0 and m < wake
	return m >= bed or m < wake


## Game minutes a switch-off is held back (0..MAX_OFF_DELAY), per placement.
static func off_delay(uid: int, cell: Vector2i) -> float:
	return MAX_OFF_DELAY * hash01(3, uid, cell)


## Multiply tint applied to the baked mask colour (h2 pick unless the rule fixes one).
static func tint(uid: int, cell: Vector2i, def_id: String) -> Color:
	var rule: Dictionary = RULES.get(def_id, {}) as Dictionary
	if rule.has("tint"):
		return rule["tint"] as Color
	var h2: float = hash01(2, uid, cell)
	if h2 < 0.45:
		return TINT_NEUTRAL
	if h2 < 0.80:
		return TINT_SOFT
	return Color(TINT_DEEP.r * 0.9, TINT_DEEP.g * 0.9, TINT_DEEP.b * 0.9)
