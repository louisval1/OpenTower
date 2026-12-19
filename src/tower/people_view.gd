class_name PeopleView
extends Node2D
## Draws the simulation's people as placeholder figures (capsule body + head) in the walking
## band of each floor, in front of facility art. Child of TowerView so it draws after it.
##
## Figures are the Glossy 3D sheets of AR-006 (assets/sprites/glossy/people/); when a sheet is missing
## the placeholder capsule drawing is used instead.
##
## Pure presentation: reads Simulation.people_view_rows() (culled, no per-person allocation), owns no game state, one canvas item for
## every person (no node per person). Off-camera people are culled. Art-agnostic: swap
## the placeholder _draw_figure is the fallback when a sheet is missing.
## Implements design/quick-specs/m2-people-and-time.md section 3.2 (walking band, lanes) and 8 (view).

## AR-006 sheet layout: 8 cells of 96x128 (stand, sit, walk_1..4, stand_slump, sit_slump), all facing right.
const SHEET_PATH := "res://assets/sprites/glossy/people/char_body%d_cw%d_sheet_96x128.png"
const OVERLAY_PATH := "res://assets/sprites/glossy/people/char_overlay_stress%d_64x48.png"
const VARIANT_PATH := "res://assets/sprites/glossy/people/char_var%02d_sheet_96x128.png"  ## AR-008 extra sheets
## Smooth-clock redraws are capped to one per this many real milliseconds (about 30 per second).
const MIN_REDRAW_MSEC := 33
const BODY_COUNT := 4
const COLOURWAY_COUNT := 3
const BASE_SHEET_COUNT := BODY_COUNT * COLOURWAY_COUNT  ## 12 AR-006 sheets, pool indices 0..11
const VARIANT_COUNT := 12  ## AR-008 sheets, pool indices 12..23
const SHEET_COUNT := BASE_SHEET_COUNT + VARIANT_COUNT
## Stride coprime with SHEET_COUNT (gcd(13, 24) = 1): every 24 consecutive uids hit all sheets once, and adjacent
## uids never share a sheet (and alternate between the AR-006 and AR-008 groups).
const SHEET_STRIDE := 13
## Role sheets (indices 24..29 after the 24-sheet pool): staff cleaners, guards, hotel guests with luggage.
const ROLE_SHEET_PATH := "res://assets/sprites/glossy/people/char_%s_sheet_96x128.png"
const ROLE_SHEETS := {"staff": ["staff_cleaner1", "staff_cleaner2"], "guard": ["staff_guard1", "staff_guard2"],
		"guest": ["guest_luggage1", "guest_luggage2"]}
const ROLE_SHEET_FIRST := 24  ## index of the first role sheet; roles in ROLE_SHEETS order, 2 sheets each
const ROLE_SHEET_STAFF_END := 30  ## one past the last staff/guard/guest role sheet
## Visitor sheets (M5, role "visitor"): a pool of 10 appended after the role sheets, indices 30..39, picked by uid.
const VISITOR_PATH := "res://assets/sprites/glossy/people/char_visitor%02d_sheet_96x128.png"
const VISITOR_SHEET_COUNT := 10
const VISITOR_SHEET_FIRST := ROLE_SHEET_STAFF_END
## Clerk sheets (indices 40..42): anim-sheet only (`char_staff_clerkN_anim_sheet_96x128.png`, 20 cells: walk 0-7, idle 8-9,
## serve 16-19), picked by the shop type the clerk works in (CLERK_SHEET_BY_DEF).
const CLERK_SHEET_FIRST := VISITOR_SHEET_FIRST + VISITOR_SHEET_COUNT
const CLERK_SHEET_COUNT := 3
const CLERK_SHEET_PATH := "res://assets/sprites/glossy/people/char_staff_clerk%d_sheet_96x128.png"
const CLERK_SHEET_BY_DEF := {"bistro": 1, "clinic": 1, "event_hall": 1, "snack_bar": 2, "boutique": 3, "cinema": 3}
const CLERK_SHEET_DEFAULT := 1  ## shop types not in the table
const C_SERVE_FIRST := 16  ## clerk serve cells 16-19 (lift, offer, hand over, withdraw), played once
const C_SERVE_FRAMES := 4
const CLERK_SERVE_FRAME_S := 0.3  ## real seconds per serve frame
const CLERK_IDLE_FRAME_S := 0.6  ## real seconds per idle frame (cells 8-9)
const ROLE_SHEET_TOTAL := ROLE_SHEET_STAFF_END + VISITOR_SHEET_COUNT + CLERK_SHEET_COUNT  ## all sheet indices are below this
const CELL_SIZE := Vector2(96.0, 128.0)
const FEET_Y := 124.0  ## baseline inside a cell; the sheet's 112 px figure equals TowerGrid.PERSON_H at scale 1
const OVERLAY_SIZE := Vector2(64.0, 48.0)
const OVERLAY_MIN_SCREEN_PX := 56.0  ## stress overlay is enlarged at low zoom to at least this many screen px wide
const OVERLAY_MAX_SCALE := 2.5
const OVERLAY_GAP := 8.0  ## px between the head top and the overlay (AR-006)
const F_STAND := 0
const F_SIT := 1
const F_WALK_FIRST := 2
const WALK_FRAMES := 4
const F_STAND_SLUMP := 6
const F_SIT_SLUMP := 7
## Fallback head-top row of each cell (median over the 24 sheets, measured 2026-12-17), used only when a
## sheet's image cannot be read. Normally the rows are measured per sheet at load (see head_top_rows).
const ALPHA_THRESHOLD := 32  ## 8-bit alpha above which a pixel counts as figure / overlay ink
const HEAD_TOP: PackedInt32Array = [12, 33, 14, 17, 13, 11, 18, 39]
## One walk cycle (4 frames) spans this many world px of travel; frame phase follows distance, not time.
const WALK_CYCLE_PX := 96.0
## AR-018 animation sheet (optional `<name>_anim_sheet_96x128.png`): 16 cells, same baseline and facing as the old sheet.
const ANIM_SUFFIX := "_anim_sheet_96x128.png"
const A_WALK_FIRST := 0
const A_WALK_FRAMES := 8
const A_IDLE_FIRST := 8
const A_WAIT_FIRST := 10
const A_WORK_FIRST := 12
const A_EAT_FIRST := 14
## One walk cycle of the 8-frame animation spans this many world px of travel. Measured from the AR-018 sheets:
## outer-foot spread at the contact poses is 44-60 px with ~14 px feet, so one step is about 38-40 px and a full
## two-step cycle about 80 px; at the real-time pace (about 80 px per real second at 1x) that is about one cycle
## per second, so the planted foot does not slide.
const ANIM_WALK_CYCLE_PX_DEFAULT := 80.0
## Live cadence (People audit fix 2), set by apply_cadence from simulation.json "cadence" + "pace". Defaults are the legacy 1x values.
static var anim_walk_cycle_px: float = ANIM_WALK_CYCLE_PX_DEFAULT
static var anim_flip_minutes: float = 0.4
static var home_segment_mean_min: float = 3.5
static var home_segment_jitter_min: float = 1.5
## simulation.json "home_day" (game minutes). `home_day_active` false: the sleep window comes from room_variants.json "sleep".
static var home_day_active: bool = false
static var home_wake_min: float = SLEEP_WAKE_MIN
static var home_bed_min: float = SLEEP_BED_MIN
static var home_offset_min: float = SLEEP_OFFSET_MIN
static var home_midday_at: float = 720.0
static var _chain_acts: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
static var _chain_mins: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
static var _win := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])  ## scratch: 5 chain windows (start, end) of home_life
static var _fp_act: int = 0  ## scratch: act and segment key of the last _free_pose
static var _fp_k: int = 0
static var _chains_ready: bool = false
static var last_act: int = 0  ## HomeAct of the last home_life call (read-out for tests and probes)
## Standing/seated two-frame loops flip once per this many game minutes.
## View-row activity codes (optional field index 6 when Simulation.VIEW_ROW_STRIDE > 6).
const ACT_UNKNOWN := 0
const ACT_WORK := 1
const ACT_EAT := 2
const ACT_REST := 3
const ANIM_KEY_OFFSET := ROLE_SHEET_TOTAL  ## draw-group key offset of anim sheets
## AR-020 desk-back sheet (optional `<name>_deskback_sheet_96x128.png`): 4 cells, 0-1 typing, 2-3 thinking/reading.
const DESKBACK_SUFFIX := "_deskback_sheet_96x128.png"
const DESKBACK_TYPING_FIRST := 0
const DESKBACK_THINK_FIRST := 2
const DESKBACK_KEY_OFFSET := ROLE_SHEET_TOTAL * 2  ## draw-group key offset of desk-back sheets
## The art is drawn this many px higher than the standard baseline to sit in the room's own chair.
const DESKBACK_LIFT_PX := 38.0
## Typing/thinking is decided once per this many flips (~2.4 game minutes); about 1 interval in 4 is thinking.
const DESKBACK_INTERVAL_FLIPS := 6
## AR-021 home-life: residents at home (USING, rest activity, residential room) live a repeating schedule instead of one
## static sit frame. Everything below is a pure function of (uid, game minutes, room px), so nothing is stored per person.
const HOME_SUFFIX := "_home_sheet_96x128.png"  ## optional 12-cell sheet: 0-1 tea, 2-3 read, 4-7 sweep, 8-9 water plants, 10-11 stretch
const HOME_KEY_OFFSET := ROLE_SHEET_TOTAL * 3  ## draw-group key offset of home sheets
## AR-022 wave 2: optional 20-cell sheet, 2 cells per activity in HomeAct order COOK..LAPTOP (cell = HOME2_CELL_STEP * (act - COOK)).
const HOME2_SUFFIX := "_home2_sheet_96x128.png"
const HOME2_KEY_OFFSET := ROLE_SHEET_TOTAL * 4  ## draw-group key offset of home2 sheets
const HOME2_CELL_STEP := 2
## AR-025 bathroom sheet: optional 8 cells, 2 per activity in HomeAct order SHOWER..FACE. Missing -> idle at the same zone spot.
const BATH_SUFFIX := "_bath_sheet_96x128.png"
const BATH_KEY_OFFSET := ROLE_SHEET_TOTAL * 6  ## draw-group key offset of bath sheets
const BATH_CELL_STEP := 2
## AR-029 couch sheet (optional `<name>_couch_sheet_96x128.png`): 12 cells, 3 per activity, all facing right.
## Cells 0-2 COUCH_TV, 3-5 COUCH_LEAN_DRINK, 6-8 COUCH_READ, 9-11 COUCH_PHONE. Hips and feet are baked in (no seat lift).
const COUCH_SUFFIX := "_couch_sheet_96x128.png"
const COUCH_KEY_OFFSET := ROLE_SHEET_TOTAL * 7  ## draw-group key offset of couch sheets
const COUCH_CELL_STEP := 3
## Frame order per couch activity (offset within its 3 cells): TV A-B-A-C, drink/phone ping-pong, read cycle.
const COUCH_PLAYBACK: Dictionary = {"tv": [0, 1, 0, 2], "drink": [0, 1, 2, 1], "read": [0, 1, 2, 0], "phone": [0, 1, 2, 1]}
const COUCH_READ_SLOWDOWN := 2  ## read steps advance once per this many flips
const HOME_SEAT_CLEAR_PX := 48.0  ## self-seated activities (TV, laptop) keep this far from every seat anchor
const HOME_RESIDENTIAL: PackedStringArray = ["apartment", "condo", "hotel_single", "hotel_double", "hotel_penthouse", "penthouse_critic"]
enum HomeAct { REST_SIT, IDLE, TEA, READ, SWEEP, WATER_PLANTS, STRETCH, WANDER,
		COOK, DISHES, PHONE, TV, YOGA, LAUNDRY, DUSTING, WINDOW_GAZE, GUITAR, LAPTOP,
		SHOWER, TOWEL, TEETH, FACE,
		COUCH_TV, COUCH_LEAN_DRINK, COUCH_READ, COUCH_PHONE }  ## COUCH_* (AR-029) are only produced by home_life from REST_SIT/TV/READ/PHONE at a couch seat; SHOWER..FACE (AR-025 bath sheet) are only ever chosen by the zone rhythm, never by the random routine
## AR-024 home zones: `zones` = RoomVariants.zone_pack [kitchen, shower, sink] px (-1 absent); `rhythm` = [minutes per day,
## bed minute, wake minute, offset, midday start (optional)]. The day is three chains (morning after waking, midday,
## evening ending at bed time) with random free blocks between them; see design/quick-specs/home-day-schedule.md.
enum Chain { MORNING, MIDDAY, EVENING }
const CHAIN_ACT_NAMES: Dictionary = {"shower": HomeAct.SHOWER, "towel": HomeAct.TOWEL, "teeth": HomeAct.TEETH,
		"face": HomeAct.FACE, "cook": HomeAct.COOK, "tv": HomeAct.TV, "dishes": HomeAct.DISHES}
const EVENING_DISHES_MIN_REMAIN := 85.0  ## a late arrival with less than this before bed skips the dishes
const EVENING_TV_FLOOR_MIN := 30.0  ## a late arrival's TV shrinks to the time left, never below this
const HOME_NO_BOUND := 1.0e30
const HOME_CHAIN_KEY_BASE := 1000000  ## hash keys of chain steps, kept clear of the random segment indices
## Defaults (game minutes) used when simulation.json has no "home_day" block: identical to the shipped data.
const HOME_DAY_DEFAULT_MORNING: Array = [["shower", 15], ["towel", 10], ["teeth", 10], ["face", 10], ["cook", 25]]
const HOME_DAY_DEFAULT_MIDDAY: Array = [["cook", 30], ["tv", 45]]
const HOME_DAY_DEFAULT_EVENING: Array = [["cook", 30], ["tv", 75], ["dishes", 15], ["teeth", 10]]
## Night sleep (AR-023): inside a per-resident window (room_variants.json "sleep") residents of a variant with a floor bed lie
## on it (optional 2-cell sheet, head left), others stand idle; both are pure functions of (uid, game minutes).
const SLEEP_SUFFIX := "_sleep_sheet_160x64.png"
const SLEEP_CELL := Vector2(160.0, 64.0)
const SLEEP_KEY_OFFSET := ROLE_SHEET_TOTAL * 5  ## draw-group key offset of sleepers (not a texture key)
const SLEEP_BED_MIN := 1365.0  ## defaults (simulation.json "home_day"): bed 22:45
const SLEEP_WAKE_MIN := 345.0  ## wake 05:45
const SLEEP_OFFSET_MIN := 20.0  ## per-resident +-offset of bed, wake and midday start
const SLEEP_LIFT_PX := 58.0  ## mattress top above the floor
const SLEEP_SIDE_PX := 70.0  ## no sleep sheet: the standing figure waits this far beside the bed
const SLEEP_BREATH_MSEC := 1500  ## cell 0/1 alternate this often (real time)
const ZZZ_CYCLE_MSEC := 2000
const ZZZ_REDRAW_MSEC := 66  ## sleepers on screen: redraw about 15 times a second for the Zzz and breathing
enum SleepMode { AWAKE, IN_BED, STANDING }  ## STANDING: night but the variant has no floor bed (no lying, no bubble)
enum HomeKind { OLD_SHEET, ANIM_SHEET, HOME_SHEET, HOME2_SHEET, BATH_SHEET, COUCH_SHEET }  ## which sheet `frame` indexes
const HOME_CELL_TEA := 0
const HOME_CELL_READ := 2
const HOME_CELL_SWEEP := 4
const HOME_SWEEP_FRAMES := 4
const HOME_CELL_WATER := 8
const HOME_CELL_STRETCH := 10
const HOME_SEGMENT_MEAN_MIN_DEFAULT := 3.5  ## segment k starts at k * mean + jitter, jitter in +-0.75 => every segment lasts 2-5 game minutes
const HOME_SEGMENT_JITTER_MIN_DEFAULT := 1.5
const HOME_REST_WEIGHT := 0.15  ## share of segments spent in the old-sheet sit frame; the other 7 kinds split the rest evenly
const HOME_MARGIN_PX := 40.0  ## spots stay this far inside the room's left/right edge (capped at 30% of a very narrow room)
## Walk speed = the sim's: simulation.json movement.walk_speed (75 cells per game minute, "1.25 m/s, real time") * CELL_W.
## One game minute is 60 real seconds at 1x (86400 s per 1440 min), so that is 75 * 64 / 60 = 80 px per real second,
## the pace anim_walk_cycle_px was measured for, so planted feet do not slide. Callers with a SimConfig pass its value.
const HOME_WALK_PX_PER_MIN := 75.0 * 64.0
## Stress tint that maps to AR-006 "stress 3" (slump + overlay 3) and "stress 4" (overlay 4).
const STRESS3_TINT := StressModel.Tint.UNEASY
const DOT_CROWD_MIN := 300  ## dots are only a perf fallback: used only when more than this many people are visible
const DOT_MAX_PX := 32.0  ## below this on-screen height a person is drawn as a dot (person is 112 px tall: dots only at zoom 0.25, full figures at 0.5x and above)
## Lift queue presentation (no sim effect). Waiting people line up on the floor beside the shaft door:
## slot 0 is QUEUE_START_PX from the door, then QUEUE_SPACING_PX apart on the side with more room, in a serpentine of
## QUEUE_ROWS rows (row 1 comes back toward the door). Beyond the slots (or SimConfig lifts.queue_draw_max) the rest
## stack in the last slot and the shaft's "N+" badge carries the count.
const QUEUE_SPACING_PX := 14.0
const QUEUE_START_PX := 40.0
const QUEUE_ROWS := 2
const CLERK_OFFSET_CELLS := 1.5  ## a shop clerk stands this far (cells) in from the room's left edge
const CLERK_SPACING_CELLS := 1.5  ## ...and each further clerk of the same room one step to the right
const QUEUE_MAX_PER_ROW := 12
const QUEUE_EDGE_MARGIN_PX := 16.0
const EASE_SPEED_MULT := 2.0  ## seat/home easing runs this many times walk speed so it also catches a walker leaving the seat
const EASE_EPS_PX := 0.5  ## drawn-vs-target gap below which a figure counts as settled
const WALK_PHASE_SALT := 40503  ## per-uid walk-cycle phase hash multiplier (People audit fix 6)
const QUEUE_JUMP_MIN := 5.0  ## a clock jump larger than this (game minutes) or backwards snaps people to their slots
const STRESS4_TINT := StressModel.Tint.ANGRY

## Placeholder figure, scaled from the old 32 px prototype (about 44 px tall) until the people art lands (AR-006, 112 px).
const BODY_W := 8.0 * TowerGrid.LEGACY_SCALE
const BODY_H := 14.0 * TowerGrid.LEGACY_SCALE
const HEAD_R := 4.0 * TowerGrid.LEGACY_SCALE
const CALM := Color("#4C8DB5")
const UNEASY := Color("#F2B33D")
const ANGRY := Color("#D9534F")
const OUTLINE := Color(0.08, 0.1, 0.14, 0.9)

var sim: Simulation
## Evidence-only override: every person uses this pool sheet index (-1 = off).
var debug_force_sheet: int = -1
var debug_clerk_cell: int = -1  ## evidence only: when >= 0 a standing clerk is drawn with this cell (e.g. a serve frame)
var _anim_sheets: Dictionary = {}  ## sheet index -> anim Texture2D (or null when absent)
var _deskback_sheets: Dictionary = {}  ## sheet index -> desk-back Texture2D (or null when absent)
var _home_sheets: Dictionary = {}  ## sheet index -> home Texture2D (or null when absent)
var _couch_sheets: Dictionary = {}  ## sheet index -> couch Texture2D (or null when absent)
var _home2_sheets: Dictionary = {}  ## sheet index -> home2 Texture2D (or null when absent)
var _bath_sheets: Dictionary = {}  ## sheet index -> bath Texture2D (or null when absent)
var _rhythm := PackedFloat32Array()  ## scratch [minutes per day, bed, wake, offset, midday] for the zone rhythm
var _home_out := PackedFloat64Array()  ## scratch for home_life
var _home_arrive: Dictionary = {}  ## uid -> game minute (absolute) the resident was last seen arriving home (late-evening shrink)
var _was_away: Dictionary = {}  ## uid -> true when last drawn outside the home room; the next home draw is an arrival
var _sleep_lift: Dictionary = {}  ## uid -> mattress lift px of the bed the resident sleeps in (room_variants.json "bed_lift")
var _sleep_out := PackedFloat64Array()  ## scratch for sleep_life
var _sleep_sheets: Dictionary = {}  ## sheet index -> sleep Texture2D (or null when absent)
var _zzz_pts := PackedVector2Array()  ## third pass: Zzz bubble anchor (above the head) per sleeper
var _zzz_box: StyleBoxFlat  ## the bubble body (built once)
var _zzz_tail := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])  ## reused tail triangle
var _sleepers_drawn: bool = false  ## the last draw had sleepers: keep redrawing for breathing and the Zzz
var _cell_of := PackedInt32Array()  ## scratch: anim cell per row, -1 = old sheet
var _rows := PackedFloat32Array()  ## reused row buffer for Simulation.people_view_rows
var _sheets: Dictionary = {}  ## sheet index -> Texture2D (or null when missing)
var _overlays: Dictionary = {}  ## stress level (3/4) -> Texture2D (or null)
var _head_tops: Dictionary = {}  ## sheet index -> PackedInt32Array of per-cell head-top rows
var _overlay_pad: Dictionary = {}  ## stress level -> transparent rows under the overlay's lowest ink
var _pend_foot := PackedVector2Array()  ## second pass (stress overlays): foot position per overlay
var _pend_info := PackedInt32Array()  ## second pass: head_top, level per overlay (2 ints each)
var _order := PackedInt32Array()  ## row indices bucketed by lane, far lane first (reused)
var _lane_start := PackedInt32Array()  ## scratch: write cursor per lane/sheet bucket (reused)
var _lane_of := PackedInt32Array()  ## scratch: lane per row (reused); seated-in-anchored-room rows hold lane_count (drawn first)
var _seat_x := PackedFloat32Array()  ## scratch: drawn x per row (seat anchor for seated rows)
var _seat_keys := PackedInt64Array()  ## scratch: (placement uid << 32 | person uid) of seated rows, sorted per draw
var _seat_lift := PackedFloat32Array()  ## scratch: per row px the seated figure is drawn above floor depth (stool/bench seat height)
var _seat_left := PackedInt32Array()  ## scratch: per row 1 = seat faces left, 0 = seat faces right, -1 = no seat facing (use movement)
var _stand := PackedByteArray()  ## scratch: per row 1 = overflow person standing in an anchored room (no chair left)
var _serve_start: Dictionary = {}  ## room uid -> real seconds when a visitor last arrived (clerk serve trigger)
var _room_visitors: Dictionary = {}  ## room uid -> {visitor uid: true} seen last frame
var _serve_primed := false
var debug_log_serves := false  ## evidence only: print when a serve is triggered
var _clerk_rank: Dictionary = {}  ## scratch: room uid -> clerks placed so far this draw
var _seat_rank: Dictionary = {}  ## scratch: person uid -> rank among seated people of its room (cleared per draw)
var _sheet_of := PackedInt32Array()  ## scratch: sheet index per row (reused)
var _q_off: Dictionary = {}  ## uid -> drawn queue offset from the door (px, signed toward the queue side); only LIFT_WAIT people
var _lane_q := PackedInt32Array()  ## scratch: per row queue lane (>= 0) or -1
var _ease_px: Dictionary = {}  ## uid -> drawn x (px) of a USING person displaced from its sim x (seat or home spot); see _ease_rows
var _e_t: float = -1.0  ## clock minutes at the last ease update
var _q_t: float = -1.0  ## clock minutes at the last queue update
var _q_scratch: Dictionary = {}  ## scratch: group key -> Array of [t0, uid, row index]
var _draw_calls: int = 0  ## sprite/dot draws issued by the last _draw (debug counter)
var _last_t: float = -1.0  ## clock time at the last queued redraw; redraw only when it moves
var _role_of: Dictionary = {}  ## uid -> role string (cached)
var _facing_left: Dictionary = {}  ## uid -> bool, last horizontal direction of travel
var _last_x: Dictionary = {}  ## uid -> last drawn x (cells)
## Camera used for culling; if null the viewport canvas transform is used.
var _redraw_pending: bool = false  ## clock moved since the last draw; drawn once the rate cap allows (also covers the last frame before a pause)
var _last_redraw_msec: int = 0
var camera: CameraRig:
	set(value):
		camera = value
		if camera != null and not camera.moved.is_connected(queue_redraw):
			camera.moved.connect(queue_redraw)


## Binds the simulation to draw.
func setup(p_sim: Simulation, p_camera: CameraRig) -> void:
	apply_cadence(p_sim.config)
	sim = p_sim
	camera = p_camera
	sim.person_spawned.connect(_on_people_changed)
	sim.person_removed.connect(_on_person_removed)
	_last_t = sim.clock.time_minutes()
	queue_redraw()


## Figures move with the smooth clock time only, so redraw when it changes (not while paused/idle). Camera moves
## are handled by CameraRig.moved, spawns/removals by the person signals.
func _process(_delta: float) -> void:
	if sim == null:
		return
	var t := sim.clock.time_minutes()
	if t != _last_t:
		_last_t = t
		_redraw_pending = true
	if _redraw_pending and redraw_due(Time.get_ticks_msec(), _last_redraw_msec, MIN_REDRAW_MSEC):
		queue_redraw()
	elif _sleepers_drawn and redraw_due(Time.get_ticks_msec(), _last_redraw_msec, ZZZ_REDRAW_MSEC):
		queue_redraw()


## True when at least `min_ms` real milliseconds passed since the last redraw (or the tick counter wrapped back).
## Example: `redraw_due(1040, 1000, 33)` is true, `redraw_due(1020, 1000, 33)` is false.
static func redraw_due(now_msec: int, last_msec: int, min_ms: int) -> bool:
	return now_msec < last_msec or now_msec - last_msec >= min_ms


func _on_people_changed(_uid: int) -> void:
	queue_redraw()


## Drops the uid-keyed caches of a removed person so they do not grow for the whole session.
func _on_person_removed(uid: int) -> void:
	_role_of.erase(uid)
	_last_x.erase(uid)
	_facing_left.erase(uid)
	queue_redraw()


## Foot position (world) of a person: lane 0 stands exactly on the slab top (painted floor line); other lanes lift up to band_frac * FLOOR_H (<= ~20 px) for depth separation. Lane 0 nearest the
## viewer (lowest on screen). `band_frac` and `lane_count` come from SimConfig.
static func foot_position(x_cells: float, floor_pos: float, lane: int, band_frac: float, lane_count: int) -> Vector2:
	var band_h: float = band_frac * float(TowerGrid.FLOOR_H)
	var slab_top: float = -floor_pos * float(TowerGrid.FLOOR_H) - float(TowerGrid.SLAB_H)
	var depth: float = float(lane % maxi(lane_count, 1)) / float(maxi(lane_count, 1))
	return Vector2(x_cells * float(TowerGrid.CELL_W), slab_top - depth * band_h)


## Extra drop (px, view only) so a walker's feet meet the painted surface: street walkers outside the building stand on the street ground (y 0), not on a
## lobby slab top, and the Transit Hub's top deck is painted about `HUB_DECK_DROP_PX` below the sim slab line. `placement_at` is null on the street.
const HUB_DECK_DROP_PX := 30.0
static func ground_drop_px(model: TowerModel, x_cells: float, floor_pos: float) -> float:
	if model == null:
		return 0.0
	var cell := Vector2i(floori(x_cells), roundi(floor_pos))
	if absf(floor_pos) < 0.01:
		if model.placement_at(cell) == null and model.structure_at(cell) == "":
			return float(TowerGrid.SLAB_H)
	elif absf(floor_pos + 1.0) < 0.01:
		var pl := model.placement_at(cell)
		if pl != null and pl.def_id == "transit_hub":
			return HUB_DECK_DROP_PX
	return 0.0


## Tint colour for a stress tint.
static func tint_color(t: StressModel.Tint) -> Color:
	match t:
		StressModel.Tint.UNEASY:
			return UNEASY
		StressModel.Tint.ANGRY:
			return ANGRY
	return CALM


## Deterministic sheet index 0..23 for a person id: (|uid| * SHEET_STRIDE) mod SHEET_COUNT.
## 0..11 are the AR-006 body/colourway sheets (body * 3 + colourway), 12..23 the AR-008 variants.
static func sheet_index(uid: int) -> int:
	return (absi(uid) * SHEET_STRIDE) % SHEET_COUNT


## Sheet index for a person: a role sheet (24..29, 2 per role, picked by uid) for staff/guard/guest, a visitor sheet (30..39) for visitors,
## else the pool index. Deterministic per uid and role.
static func sheet_index_for(role: String, uid: int) -> int:
	if role == "visitor":
		return VISITOR_SHEET_FIRST + absi(uid) % VISITOR_SHEET_COUNT
	if role == "clerk":
		return clerk_sheet_index(CLERK_SHEET_DEFAULT)
	if not ROLE_SHEETS.has(role):
		return sheet_index(uid)
	return ROLE_SHEET_FIRST + (ROLE_SHEETS.keys().find(role) * 2) + absi(uid) % 2


## Clerk sheet number (1..3) for the shop type a clerk works in.
static func clerk_sheet_for(def_id: String) -> int:
	return int(CLERK_SHEET_BY_DEF.get(def_id, CLERK_SHEET_DEFAULT))


## Sheet index (40..42) of clerk sheet `n` (1..3).
static func clerk_sheet_index(n: int) -> int:
	return CLERK_SHEET_FIRST + clampi(n, 1, CLERK_SHEET_COUNT) - 1


## Cell of a clerk anim sheet. Walking uses cells 0-7 (`walk_cell`); standing is idle 8-9 at CLERK_IDLE_FRAME_S per frame
## (`t_s` real seconds); `serve_age_s` >= 0 plays serve cells 16-19 once (CLERK_SERVE_FRAME_S each), then back to idle.
static func clerk_cell(walking: bool, walk_cell: int, t_s: float, serve_age_s: float, uid: int = 0) -> int:
	if walking:
		return walk_cell
	if serve_age_s >= 0.0 and serve_age_s < CLERK_SERVE_FRAME_S * float(C_SERVE_FRAMES):
		return C_SERVE_FIRST + int(serve_age_s / CLERK_SERVE_FRAME_S)
	return A_IDLE_FIRST + ((int(floorf(t_s / CLERK_IDLE_FRAME_S)) + absi(uid)) & 1)


## Resource path of the sheet with the given index (0..42; 0..23 pool, 24..29 role sheets, 30..39 visitors).
static func sheet_path_for_index(index: int) -> String:
	if index >= CLERK_SHEET_FIRST:
		return CLERK_SHEET_PATH % (index - CLERK_SHEET_FIRST + 1)
	if index >= VISITOR_SHEET_FIRST:
		return VISITOR_PATH % (index - VISITOR_SHEET_FIRST + 1)
	if index >= ROLE_SHEET_FIRST:
		var k := index - ROLE_SHEET_FIRST
		return ROLE_SHEET_PATH % (ROLE_SHEETS.values()[k / 2] as Array)[k % 2]
	if index >= BASE_SHEET_COUNT:
		return VARIANT_PATH % (index - BASE_SHEET_COUNT + 1)
	return SHEET_PATH % [index / COLOURWAY_COUNT + 1, index % COLOURWAY_COUNT + 1]


## Resource path of the sheet chosen for a person id.
static func sheet_path(uid: int) -> String:
	return sheet_path_for_index(sheet_index(uid))


## Stress overlay level for a tint: 0 none, 3 uneasy, 4 angry.
static func stress_level(t: StressModel.Tint) -> int:
	if t == STRESS4_TINT:
		return 4
	if t == STRESS3_TINT:
		return 3
	return 0


## Walk-cycle frame (0..3) from travelled distance in world px.
static func walk_phase(travel_px: float) -> int:
	return int(floorf(fposmod(travel_px, WALK_CYCLE_PX) / WALK_CYCLE_PX * float(WALK_FRAMES))) % WALK_FRAMES


## Sheet cell for a person: sitting while USING (a stay inside a room), walking cycle while WALKING or
## CLIMBING, otherwise standing; the slump cells are used at stress level 3 and 4.
## `seated` is true only when the person is on a seat anchor of the room (RoomVariants.seat_anchors); a USING person
## who is not standing at one stands instead of sitting in mid-air.
static func frame_index(state: Person.State, stress: int, travel_px: float, seated: bool = true) -> int:
	var slump := stress >= 3
	match state:
		Person.State.USING:
			if not seated:
				return F_STAND_SLUMP if slump else F_STAND
			return F_SIT_SLUMP if slump else F_SIT
		Person.State.WALKING, Person.State.CLIMBING:
			return F_WALK_FIRST + walk_phase(travel_px)
	return F_STAND_SLUMP if slump else F_STAND


## Derive the animation cadence from the config (data-driven, People audit fix 2). With an active pace block the
## displayed walk speed is walk_cells_per_s * CELL_W px per screen second; one leg cycle spans that speed divided by
## "cadence".walk_cycles_per_s, so legs run at a natural rate however fast the figure travels. Flip and home-segment
## times are screen seconds at the default speed, converted to game minutes with pace_g. No cadence block or no pace:
## the legacy constants (tuned for real-time 1x) stay.
static func apply_cadence(cfg: SimConfig) -> void:
	anim_walk_cycle_px = ANIM_WALK_CYCLE_PX_DEFAULT
	anim_flip_minutes = 0.4
	home_segment_mean_min = HOME_SEGMENT_MEAN_MIN_DEFAULT
	home_segment_jitter_min = HOME_SEGMENT_JITTER_MIN_DEFAULT
	_apply_home_day(cfg.home_day if cfg != null else {})
	if cfg == null or cfg.cadence.is_empty() or not cfg.pace_active or cfg.pace_g <= 0.0:
		return
	var c: Dictionary = cfg.cadence
	var game_min_per_s := cfg.pace_g / 60.0
	var px_per_s := cfg.walk_speed * float(TowerGrid.CELL_W) * game_min_per_s
	var cps := float(c.get("walk_cycles_per_s", 0.0))
	if cps > 0.0:
		anim_walk_cycle_px = maxf(px_per_s / cps, ANIM_WALK_CYCLE_PX_DEFAULT)
	if float(c.get("flip_s", 0.0)) > 0.0:
		anim_flip_minutes = float(c["flip_s"]) * game_min_per_s
	if float(c.get("home_segment_s", 0.0)) > 0.0:
		home_segment_mean_min = float(c["home_segment_s"]) * game_min_per_s
		home_segment_jitter_min = minf(float(c.get("home_jitter_s", 0.0)) * game_min_per_s, home_segment_mean_min * 0.8)
	var free_s := float(cfg.home_day.get("free_segment_s", 0.0))
	if free_s > 0.0:  # home_day replaces home_segment_s for the random free blocks
		home_segment_mean_min = free_s * game_min_per_s
		home_segment_jitter_min = minf(float(c.get("home_jitter_s", 0.0)) * game_min_per_s, home_segment_mean_min * 0.8)


## Loads (or resets to the defaults when `hd` is empty) the home_day sleep window, midday start and the three chains.
static func _apply_home_day(hd: Dictionary) -> void:
	_chains_ready = true
	home_day_active = not hd.is_empty()
	home_wake_min = float(hd.get("wake_minute", SLEEP_WAKE_MIN))
	home_bed_min = float(hd.get("bed_minute", SLEEP_BED_MIN))
	home_offset_min = float(hd.get("offset_minutes", SLEEP_OFFSET_MIN))
	home_midday_at = float(hd.get("midday_at", 720.0))
	_set_chain(Chain.MORNING, hd.get("morning", HOME_DAY_DEFAULT_MORNING) as Array)
	_set_chain(Chain.MIDDAY, hd.get("midday", HOME_DAY_DEFAULT_MIDDAY) as Array)
	_set_chain(Chain.EVENING, hd.get("evening", HOME_DAY_DEFAULT_EVENING) as Array)


static func _set_chain(kind: int, steps: Array) -> void:
	var acts := PackedInt32Array()
	var mins := PackedFloat32Array()
	for st: Variant in steps:
		var pair := st as Array
		if pair.size() >= 2 and CHAIN_ACT_NAMES.has(str(pair[0])) and float(pair[1]) > 0.0:
			acts.append(int(CHAIN_ACT_NAMES[str(pair[0])]))
			mins.append(float(pair[1]))
	_chain_acts[kind] = acts
	_chain_mins[kind] = mins


## Sleep-window setting (`bed_minute`, `wake_minute`, `offset_minutes`): simulation.json "home_day" when present, else the
## room_variants.json "sleep" block, else `fallback`. Every consumer of the window (people, glow, details) reads it here.
static func sleep_setting(rv: RoomVariants, key: String, fallback: float) -> float:
	if home_day_active:
		match key:
			"bed_minute":
				return home_bed_min
			"wake_minute":
				return home_wake_min
			"offset_minutes":
				return home_offset_min
	return rv.sleep_value(key, fallback)


## Walk frame (0..7) of the AR-018 sheet from travelled distance in world px.
static func anim_walk_frame(travel_px: float, uid: int = 0) -> int:
	return int(floorf(fposmod(travel_px + walk_phase_offset_px(uid), anim_walk_cycle_px) / anim_walk_cycle_px * float(A_WALK_FRAMES))) % A_WALK_FRAMES


## 0 or 1: the slow two-frame alternation at `clock_minutes` (game clock, frozen when paused), offset per uid.
static func anim_flip(clock_minutes: float, uid: int) -> int:
	var offset := ((absi(uid) * 2654435761) >> 16) & 1
	return (int(floorf(clock_minutes / anim_flip_minutes)) + offset) & 1


## Cell of the AR-018 anim sheet for a person, or -1 when the old sheet must be used (USING with unknown/rest activity).
## WALKING/CLIMBING walk by distance; QUEUING/LIFT_WAIT wait (10-11); USING work (12-13) or eat (14-15); else idle (8-9).
## Work/eat/rest cells are seated poses: `seated` false (no seat anchor under the person) gives standing idle (8-9) instead.
static func anim_cell(state: Person.State, activity: int, travel_px: float, clock_minutes: float, uid: int,
		seated: bool = true) -> int:
	var flip := anim_flip(clock_minutes, uid)
	match state:
		Person.State.WALKING, Person.State.CLIMBING:
			return A_WALK_FIRST + anim_walk_frame(travel_px, uid)
		Person.State.QUEUING, Person.State.LIFT_WAIT:
			return A_WAIT_FIRST + flip
		Person.State.USING:
			if not seated:
				return A_IDLE_FIRST + flip
			if activity == ACT_WORK:
				return A_WORK_FIRST + flip
			if activity == ACT_EAT:
				return A_EAT_FIRST + flip
			return -1
	return A_IDLE_FIRST + flip


## Cell (0..3) of the desk-back sheet: typing (0-1, alternating with anim_flip) most of the time, a thinking pair
## (2-3) for about 1 interval in 4. Deterministic from uid and game clock.
static func deskback_cell(uid: int, game_minutes: float) -> int:
	var interval := int(floorf(game_minutes / (anim_flip_minutes * float(DESKBACK_INTERVAL_FLIPS))))
	var h := (absi(uid) * 2654435761 + interval * 2246822519) & 0xFFFFFFFF
	h = ((h ^ (h >> 15)) * 2246822519) & 0xFFFFFFFF
	var thinking := ((h >> 13) & 3) == 0
	return (DESKBACK_THINK_FIRST if thinking else DESKBACK_TYPING_FIRST) + anim_flip(game_minutes, uid)


## Desk-back sheet path for an old sheet path (`..._sheet_96x128.png` -> `..._deskback_sheet_96x128.png`).
static func deskback_path_for(path: String) -> String:
	return path.replace("_sheet_96x128.png", DESKBACK_SUFFIX)


## Home sheet path for an old sheet path (`..._sheet_96x128.png` -> `..._home_sheet_96x128.png`).
static func home_path_for(path: String) -> String:
	return path.replace("_sheet_96x128.png", HOME_SUFFIX)


## Home2 sheet path for an old sheet path (`..._sheet_96x128.png` -> `..._home2_sheet_96x128.png`).
static func bath_path_for(path: String) -> String:
	return path.replace("_sheet_96x128.png", BATH_SUFFIX)


## Couch sheet path for an old sheet path (`..._sheet_96x128.png` -> `..._couch_sheet_96x128.png`).
static func couch_path_for(path: String) -> String:
	return path.replace("_sheet_96x128.png", COUCH_SUFFIX)


## Couch activity (HomeAct.COUCH_*) that replaces home activity `act` at a couch seat, or -1 when `act` stays as is.
static func couch_act_for(act: int) -> int:
	match act:
		HomeAct.TV:
			return HomeAct.COUCH_TV
		HomeAct.REST_SIT:
			return HomeAct.COUCH_LEAN_DRINK
		HomeAct.READ:
			return HomeAct.COUCH_READ
		HomeAct.PHONE:
			return HomeAct.COUCH_PHONE
	return -1


## Cell (0-11) of couch activity `act` for a uid at `game_minutes`; pure.
static func couch_cell(act: int, game_minutes: float, uid: int) -> int:
	var step := floori(game_minutes / anim_flip_minutes) + absi(uid)
	var base := (act - HomeAct.COUCH_TV) * COUCH_CELL_STEP
	var key := "tv"
	match act:
		HomeAct.COUCH_LEAN_DRINK:
			key = "drink"
		HomeAct.COUCH_READ:
			key = "read"
			step = int(step / COUCH_READ_SLOWDOWN)
		HomeAct.COUCH_PHONE:
			key = "phone"
	var seq: Array = COUCH_PLAYBACK[key]
	return base + int(seq[posmod(step, seq.size())])


static func home2_path_for(path: String) -> String:
	return path.replace("_sheet_96x128.png", HOME2_SUFFIX)


## True for the facility ids whose household chores and hobbies (cook, dishes, laundry, dusting, guitar) are allowed.
static func is_household_room(def_id: String) -> bool:
	return def_id == "apartment" or def_id == "condo"


## True for the wave-2 activities that need a kitchen or living space (apartment/condo only).
static func home_act_needs_household(act: int) -> bool:
	return act == HomeAct.COOK or act == HomeAct.DISHES or act == HomeAct.LAUNDRY or act == HomeAct.DUSTING or act == HomeAct.GUITAR


## True for roles that never get the home-life schedule (People audit fix 3): cleaners and guards are at work in a
## room, the critic is an inspector, not a resident. Hotel guests keep it (minus chores, see home_effective_act).
static func role_skips_home_life(role: String) -> bool:
	return role == "staff" or role == "guard" or role == "critic"


## True for roles that never take a room's seat anchors: cleaners and guards are standing at work, not sitting on the
## guest's chair.
static func role_skips_seats(role: String) -> bool:
	return role == "staff" or role == "guard"


## Per-uid offset (px) added to the walk-cycle distance so two people at the same x are not in the same frame.
static func walk_phase_offset_px(uid: int) -> float:
	var h := ((absi(uid) * WALK_PHASE_SALT) ^ (absi(uid) >> 3)) & 0xFFFF
	return float(h % 1024) / 1024.0 * anim_walk_cycle_px


## True for the facility ids whose residents get the home-life schedule.
static func is_home_room(def_id: String) -> bool:
	return HOME_RESIDENTIAL.has(def_id)


## Deterministic hash in [0, 1) of (uid, segment index, salt).
static func _home_hf(uid: int, k: int, salt: int) -> float:
	var h := (absi(uid) * 2654435761 + (k & 0xFFFFFFFF) * 2246822519 + salt * 3266489917) & 0xFFFFFFFF
	h = ((h ^ (h >> 15)) * 2246822519) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 3266489917) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777216.0


## Start (game minutes) of schedule segment k of a uid. Strictly increasing in k; segments last 2-5 minutes.
static func home_segment_start(uid: int, k: int) -> float:
	var phase := _home_hf(uid, -1, 0) * home_segment_mean_min
	return phase + float(k) * home_segment_mean_min + (_home_hf(uid, k, 1) - 0.5) * home_segment_jitter_min


## Activity (HomeAct) of schedule segment k of a uid.
static func home_segment_act(uid: int, k: int) -> int:
	var r := _home_hf(uid, k, 2)
	if r < HOME_REST_WEIGHT:
		return HomeAct.REST_SIT
	var kinds := int(HomeAct.LAPTOP)
	return HomeAct.IDLE + mini(int((r - HOME_REST_WEIGHT) / (1.0 - HOME_REST_WEIGHT) * float(kinds)), kinds - 1)


## Activity of segment k once seats are known: a REST_SIT in a room with no seat anchor is a standing IDLE instead.
## A wave-2 activity without a home2 sheet, or in a room it does not suit, becomes a wave-1 activity (TEA..STRETCH).
static func home_effective_act(uid: int, k: int, anchors: PackedFloat32Array, household: bool = true,
		has_home2: bool = false) -> int:
	var res := _home_effective_act_raw(uid, k, anchors, household, has_home2)
	if not household and (res == HomeAct.STRETCH or res == HomeAct.YOGA or res == HomeAct.TOWEL \
			or res == HomeAct.FACE or res == HomeAct.TEETH):
		# Hotel rule: no towel/face/teeth away from the shower zone (those come only from the chain) and no stretch/yoga.
		return HomeAct.REST_SIT if not anchors.is_empty() else HomeAct.IDLE
	return res


static func _home_effective_act_raw(uid: int, k: int, anchors: PackedFloat32Array, household: bool,
		has_home2: bool) -> int:
	var act := home_segment_act(uid, k)
	if act == HomeAct.REST_SIT and anchors.is_empty():
		return HomeAct.IDLE
	if not household and (act == HomeAct.SWEEP or act == HomeAct.WATER_PLANTS):
		return [HomeAct.TEA, HomeAct.READ, HomeAct.STRETCH][mini(int(_home_hf(uid, k, 7) * 3.0), 2)]  # a hotel guest does not do the room's chores
	if act >= HomeAct.COOK and (not has_home2 or (home_act_needs_household(act) and not household)):
		if not household:  # same no-chores rule for the fallback pick (SWEEP/WATER_PLANTS sit inside TEA..STRETCH)
			return [HomeAct.TEA, HomeAct.READ, HomeAct.STRETCH][mini(int(_home_hf(uid, k, 7) * 3.0), 2)]
		return HomeAct.TEA + mini(int(_home_hf(uid, k, 7) * 5.0), 4)
	if not household and (act == HomeAct.TV or act == HomeAct.LAPTOP):  # no floor cushion in a hotel room: sit in the chair
		return HomeAct.REST_SIT if not anchors.is_empty() else HomeAct.READ
	return act


## True when the zones `zones` (RoomVariants.zone_pack) supply what `act` needs (couch = `has_couch`).
static func zone_has(act: int, zones: PackedFloat32Array, has_couch: bool) -> bool:
	match act:
		HomeAct.COOK, HomeAct.DISHES:
			return zones[0] >= 0.0
		HomeAct.SHOWER:
			return zones[1] >= 0.0
		HomeAct.TOWEL:
			return zones[1] >= 0.0 and zones[2] >= 0.0
		HomeAct.TEETH, HomeAct.FACE:
			return zones[2] >= 0.0
		HomeAct.REST_SIT, HomeAct.TV, HomeAct.READ, HomeAct.LAPTOP, HomeAct.PHONE:
			return has_couch
	return true


## True when chain step `act` can happen in this room: its zone exists (and cook/dishes need a household). TV is always
## valid: with no couch it is a standing TV, in a hotel room it becomes the chair (see chain_step_act).
static func chain_step_ok(act: int, zones: PackedFloat32Array, has_couch: bool, household: bool) -> bool:
	if act == HomeAct.TV:
		return true
	if not household and home_act_needs_household(act):
		return false
	return zone_has(act, zones, has_couch)


## HomeAct actually drawn for chain step `act`: a hotel guest's TV is the chair (REST_SIT, or a read with no seat).
static func chain_step_act(act: int, household: bool, has_couch: bool) -> int:
	if act == HomeAct.TV and not household:
		return HomeAct.REST_SIT if has_couch else HomeAct.READ
	return act


## Length (game minutes) of step `i` of chain `kind`, 0 when the step is absent or dropped. `remain` is the minutes between
## a late arrival and bed (HOME_NO_BOUND: nominal chain): dishes drop below EVENING_DISHES_MIN_REMAIN, TV shrinks to the
## time left (floor EVENING_TV_FLOOR_MIN, cap its nominal length); teeth and every other step stay.
static func _chain_step_len(kind: int, i: int, zones: PackedFloat32Array, has_couch: bool, household: bool, remain: float) -> float:
	var acts := _chain_acts[kind]
	var mins := _chain_mins[kind]
	var act := acts[i]
	if not chain_step_ok(act, zones, has_couch, household):
		return 0.0
	if kind != Chain.EVENING or remain >= HOME_NO_BOUND:
		return mins[i]
	if act == HomeAct.DISHES:
		return mins[i] if remain >= EVENING_DISHES_MIN_REMAIN else 0.0
	if act == HomeAct.TV:
		var others := 0.0
		for j in acts.size():
			if j != i and acts[j] != HomeAct.TV and chain_step_ok(acts[j], zones, has_couch, household) \
					and not (acts[j] == HomeAct.DISHES and remain < EVENING_DISHES_MIN_REMAIN):
				others += mins[j]
		return clampf(remain - others, EVENING_TV_FLOOR_MIN, mins[i])
	return mins[i]


static func _chain_total(kind: int, zones: PackedFloat32Array, has_couch: bool, household: bool, remain: float) -> float:
	var total := 0.0
	for i in _chain_acts[kind].size():
		total += _chain_step_len(kind, i, zones, has_couch, household, remain)
	return total


## Minutes between a late arrival (`arrive_m`, minute of day, < 0 unknown) and bed when the evening chain would already
## have started, else HOME_NO_BOUND.
static func _evening_remain(bed: float, zones: PackedFloat32Array, has_couch: bool, household: bool, arrive_m: float) -> float:
	if arrive_m < 0.0:
		return HOME_NO_BOUND
	var full := _chain_total(Chain.EVENING, zones, has_couch, household, HOME_NO_BOUND)
	if arrive_m > bed - full and arrive_m < bed:
		return bed - arrive_m
	return HOME_NO_BOUND


## Day-relative window [start, end) of chain `kind` of a uid: morning from the wake time, midday from midday_at, evening
## ENDING at the bed time. Start == end when no step applies. `arrive_m` (minute of day, < 0 unknown) shrinks the evening.
static func home_chain_window(uid: int, kind: int, zones: PackedFloat32Array, rhythm: PackedFloat32Array, has_couch: bool,
		household: bool = true, arrive_m: float = -1.0) -> Vector2:
	if not _chains_ready:
		_apply_home_day({})
	var offset := rhythm[3]
	match kind:
		Chain.MORNING:
			var w := sleep_wake_minute(uid, rhythm[2], offset)
			return Vector2(w, w + _chain_total(kind, zones, has_couch, household, HOME_NO_BOUND))
		Chain.MIDDAY:
			var at := rhythm[4] if rhythm.size() > 4 else home_midday_at
			var m := at + (_home_hf(uid, -2, 23) * 2.0 - 1.0) * offset
			return Vector2(m, m + _chain_total(kind, zones, has_couch, household, HOME_NO_BOUND))
	var bed := sleep_bed_minute(uid, rhythm[1], offset)
	var remain := _evening_remain(bed, zones, has_couch, household, arrive_m)
	return Vector2(bed - _chain_total(kind, zones, has_couch, household, remain), bed)


## Vector3(step index, start offset, length) of the chain step running `local` minutes after the chain start; index -1 past the end.
static func _chain_step_at(kind: int, local: float, zones: PackedFloat32Array, has_couch: bool, household: bool, remain: float) -> Vector3:
	var at := 0.0
	for i in _chain_acts[kind].size():
		var len := _chain_step_len(kind, i, zones, has_couch, household, remain)
		if len > 0.0 and local < at + len:
			return Vector3(float(i), at, len)
		at += len
	return Vector3(-1.0, at, 0.0)


## Index of the last present step of chain `kind` before step `i` (pass the step count for the last one), -1 for none.
static func _chain_prev_step(kind: int, i: int, zones: PackedFloat32Array, has_couch: bool, household: bool, remain: float) -> int:
	for j in range(i - 1, -1, -1):
		if _chain_step_len(kind, j, zones, has_couch, household, remain) > 0.0:
			return j
	return -1


static func _chain_key(day: int, kind: int, i: int) -> int:
	return HOME_CHAIN_KEY_BASE + day * 32 + kind * 8 + i


## Spot (px) of step `i` of chain `kind` on day `day`.
static func _chain_spot(uid: int, day: int, kind: int, i: int, lo: float, span: float, origin: float,
		anchors: PackedFloat32Array, zones: PackedFloat32Array, household: bool) -> float:
	var act := chain_step_act(_chain_acts[kind][i], household, not anchors.is_empty())
	return _home_zone_spot(uid, _chain_key(day, kind, i), act, lo, span, origin, anchors, zones)


## Act of the random free routine for segment k: zone-less rooms use the plain routine, otherwise an activity whose zone is
## absent is swapped for a wave-1 one (TEA..STRETCH).
static func _free_act(uid: int, k: int, anchors: PackedFloat32Array, household: bool, has_home2: bool, zones: PackedFloat32Array) -> int:
	var act := home_effective_act(uid, k, anchors, household, has_home2)
	if not zones.is_empty() and act >= HomeAct.COOK and act <= HomeAct.LAPTOP and not zone_has(act, zones, not anchors.is_empty()):
		return HomeAct.TEA + mini(int(_home_hf(uid, k, 7) * 5.0), 4)
	return act


## Act of random free segment k (kept for the QA probes): the free routine; the chains are no longer segment based.
static func home_zone_act(uid: int, k: int, anchors: PackedFloat32Array, household: bool, has_home2: bool,
		zones: PackedFloat32Array, _unused_rhythm: PackedFloat32Array = PackedFloat32Array()) -> int:
	return _free_act(uid, k, anchors, household, has_home2, zones)


static func _free_spot(uid: int, k: int, act: int, lo: float, span: float, origin: float, anchors: PackedFloat32Array,
		zones: PackedFloat32Array) -> float:
	if zones.is_empty():
		return _home_spot(uid, k, lo, span, origin, anchors)
	return _home_zone_spot(uid, k, act, lo, span, origin, anchors, zones)


static func _free_end_spot(uid: int, k: int, act: int, lo: float, span: float, origin: float, anchors: PackedFloat32Array,
		zones: PackedFloat32Array) -> float:
	if zones.is_empty():
		return _home_end_spot(uid, k, lo, span, origin, anchors)
	return _home_zone_end_spot(uid, k, act, lo, span, origin, anchors, zones)


## Position along one segment: Vector3(x, 1 when facing left, 1 when walking). `a` the spot it starts from, `b` its activity
## spot, `c` where a WANDER ends; `u` minutes since the segment start, `seg_len` its length. Pure.
static func _seg_pos(uid: int, k: int, act: int, a: float, b: float, c: float, u: float, seg_len: float, walk: float) -> Vector3:
	var x := b
	var left := b < a
	var walking := false
	var tw1 := absf(b - a) / walk
	if u < tw1:
		x = a + signf(b - a) * walk * u
		walking = true
	elif act == HomeAct.WANDER:
		var ts := maxf(tw1 + 0.2, seg_len * 0.4)
		var tw2 := absf(c - b) / walk
		if u >= ts + tw2:
			x = c
			left = c < b
		elif u >= ts:
			x = b + signf(c - b) * walk * (u - ts)
			left = c < b
			walking = true
	elif a == b:
		left = _home_hf(uid, k, 5) < 0.5
	return Vector3(x, 1.0 if left else 0.0, 1.0 if walking else 0.0)


## Pose of the random free routine at game minute `t`, with every segment clamped to the free interval [lo_t, hi_t) between
## two chains (HOME_NO_BOUND: unbounded). `px` is where the preceding chain ended: the first segment walks from there, and a
## segment cut at lo_t is walked only as far as its shortened length allows. Sets _fp_act / _fp_k (the segment's act and index).
static func _free_pose(uid: int, t: float, lo_t: float, hi_t: float, px: float, lo: float, span: float, origin: float,
		anchors: PackedFloat32Array, household: bool, has_home2: bool, zones: PackedFloat32Array, walk: float) -> Vector3:
	var phase := _home_hf(uid, -1, 0) * home_segment_mean_min
	var k := floori((t - phase) / home_segment_mean_min) + 1
	while k > -0x7FFFFFFF and home_segment_start(uid, k) > t:
		k -= 1
	var t0 := home_segment_start(uid, k)
	var t1 := home_segment_start(uid, k + 1)
	var act := _free_act(uid, k, anchors, household, has_home2, zones)
	var a := px
	if t0 > lo_t:
		var pk := k - 1
		var pact := _free_act(uid, pk, anchors, household, has_home2, zones)
		var pc := _free_end_spot(uid, pk, pact, lo, span, origin, anchors, zones)
		a = pc
		var pt0 := home_segment_start(uid, pk)
		if pt0 <= lo_t:  # the previous segment was cut at lo_t: where it got to by t0
			var pb := _free_spot(uid, pk, pact, lo, span, origin, anchors, zones)
			a = _seg_pos(uid, pk, pact, px, pb, pc, t0 - lo_t, t0 - lo_t, walk).x
	var b := _free_spot(uid, k, act, lo, span, origin, anchors, zones)
	var c := _free_end_spot(uid, k, act, lo, span, origin, anchors, zones)
	var s0 := maxf(t0, lo_t)
	var s1 := minf(t1, hi_t)
	_fp_act = act
	_fp_k = k
	return _seg_pos(uid, k, act, a, b, c, t - s0, s1 - s0, walk)


## Spot of a zone-aware segment: the zone x for zone activities, a couch seat for couch ones, else free space.
static func _home_zone_spot(uid: int, k: int, act: int, lo: float, span: float, origin: float,
		anchors: PackedFloat32Array, zones: PackedFloat32Array) -> float:
	match act:
		HomeAct.COOK, HomeAct.DISHES:
			return origin + zones[0]
		HomeAct.SHOWER:
			return origin + zones[1]
		HomeAct.TOWEL, HomeAct.TEETH, HomeAct.FACE:
			return origin + zones[2]
		HomeAct.REST_SIT, HomeAct.TV, HomeAct.READ, HomeAct.LAPTOP, HomeAct.PHONE:
			if not anchors.is_empty():
				return origin + anchors[home_seat_index(uid, k, anchors.size())]
	return lo + _home_hf(uid, k, 3) * span


## Spot where zone-aware segment k ends (WANDER: a second spot at least a quarter of the span away).
static func _home_zone_end_spot(uid: int, k: int, act: int, lo: float, span: float, origin: float,
		anchors: PackedFloat32Array, zones: PackedFloat32Array) -> float:
	var p := _home_zone_spot(uid, k, act, lo, span, origin, anchors, zones)
	if act != HomeAct.WANDER:
		return p
	var e := lo + _home_hf(uid, k, 4) * span
	if absf(e - p) < span * 0.25:
		e = p + span * 0.25 if p - lo < span * 0.5 else p - span * 0.25
	return e


## Index into `anchors` of the seat used by the REST_SIT segment k of a uid.
static func home_seat_index(uid: int, k: int, anchor_count: int) -> int:
	return mini(int(_home_hf(uid, k, 6) * float(anchor_count)), anchor_count - 1) if anchor_count > 0 else 0


## Spot (x px) where segment k's activity happens. `lo`/`span` bound the allowed x range; a REST_SIT spot is exactly
## its seat anchor (`origin` + anchor px), so the person walks to the furniture and sits on it.
static func _home_spot(uid: int, k: int, lo: float, span: float, origin: float = 0.0,
		anchors: PackedFloat32Array = PackedFloat32Array()) -> float:
	if not anchors.is_empty() and home_segment_act(uid, k) == HomeAct.REST_SIT:
		return origin + anchors[home_seat_index(uid, k, anchors.size())]
	var x := lo + _home_hf(uid, k, 3) * span
	var act := home_segment_act(uid, k)
	if (act == HomeAct.TV or act == HomeAct.LAPTOP) and not anchors.is_empty():
		# own cushion: never over a seat anchor. Push out of each anchor's clear zone, then re-clamp; two passes.
		for _pass in 2:
			for a in anchors:
				var ax := origin + a
				if absf(x - ax) < HOME_SEAT_CLEAR_PX:
					x = ax - HOME_SEAT_CLEAR_PX if (ax - HOME_SEAT_CLEAR_PX >= lo and (x < ax or ax + HOME_SEAT_CLEAR_PX > lo + span)) else ax + HOME_SEAT_CLEAR_PX
					x = clampf(x, lo, lo + span)
	return x


## Spot where segment k ends: its activity spot, or for WANDER a second spot at least a quarter of the span away.
static func _home_end_spot(uid: int, k: int, lo: float, span: float, origin: float = 0.0,
		anchors: PackedFloat32Array = PackedFloat32Array()) -> float:
	var p := _home_spot(uid, k, lo, span, origin, anchors)
	if home_segment_act(uid, k) != HomeAct.WANDER:
		return p
	var e := lo + _home_hf(uid, k, 4) * span
	if absf(e - p) < span * 0.25:
		e = p + span * 0.25 if p - lo < span * 0.5 else p - span * 0.25
	return e


## Pose (as _seg_pos) of a resident of a zoned room: the chain step running at `game_minutes`, else the random free routine
## clamped between the neighbouring chains. Sets _fp_act / _fp_k. O(1): five windows, a few segments, no allocation.
static func _chain_or_free_pose(uid: int, t: float, lo: float, span: float, origin: float, anchors: PackedFloat32Array,
		household: bool, has_home2: bool, zones: PackedFloat32Array, rhythm: PackedFloat32Array, walk: float, arrive_min: float) -> Vector3:
	var mpd := rhythm[0]
	var d_idx := floori(t / mpd)
	var d0 := float(d_idx) * mpd
	var m := t - d0
	var has_couch := not anchors.is_empty()
	var arrive_m := arrive_min - d0 if arrive_min >= 0.0 else -1.0
	# windows in time order: yesterday's evening, today's morning, midday, evening, tomorrow's morning
	var w := home_chain_window(uid, Chain.EVENING, zones, rhythm, has_couch, household)
	_win[0] = w.x - mpd
	_win[1] = w.y - mpd
	w = home_chain_window(uid, Chain.MORNING, zones, rhythm, has_couch, household)
	_win[2] = w.x
	_win[3] = w.y
	_win[8] = w.x + mpd
	_win[9] = w.y + mpd
	w = home_chain_window(uid, Chain.MIDDAY, zones, rhythm, has_couch, household)
	_win[4] = w.x
	_win[5] = w.y
	w = home_chain_window(uid, Chain.EVENING, zones, rhythm, has_couch, household, arrive_m)
	_win[6] = w.x
	_win[7] = w.y
	var cur := -1
	var prev := -1
	var next := -1
	for j in 5:
		if _win[2 * j + 1] <= _win[2 * j]:
			continue
		if m >= _win[2 * j] and m < _win[2 * j + 1]:
			cur = j
			break
		if _win[2 * j + 1] <= m:
			prev = j
		elif next < 0:
			next = j
	if cur < 0:
		var lo_t := -HOME_NO_BOUND
		var px := 0.0
		if prev >= 0:
			lo_t = d0 + _win[2 * prev + 1]
			px = _window_last_spot(uid, d_idx, prev, lo, span, origin, anchors, zones, household)
		var hi_t := d0 + _win[2 * next] if next >= 0 else HOME_NO_BOUND
		return _free_pose(uid, t, lo_t, hi_t, px, lo, span, origin, anchors, household, has_home2, zones, walk)
	var kind := _win_kind(cur)
	var day := d_idx + _win_day(cur)
	var remain := HOME_NO_BOUND
	if cur == 3:
		remain = _evening_remain(sleep_bed_minute(uid, rhythm[1], rhythm[3]), zones, has_couch, household, arrive_m)
	var local := m - _win[2 * cur]
	var step := _chain_step_at(kind, local, zones, has_couch, household, remain)
	var i := int(step.x)
	if i < 0:  # float rounding at the very end of the window: the last step
		i = _chain_prev_step(kind, _chain_acts[kind].size(), zones, has_couch, household, remain)
		step = Vector3(float(i), step.y - _chain_step_len(kind, i, zones, has_couch, household, remain),
				_chain_step_len(kind, i, zones, has_couch, household, remain))
	var act := chain_step_act(_chain_acts[kind][i], household, has_couch)
	var b := _chain_spot(uid, day, kind, i, lo, span, origin, anchors, zones, household)
	var pi := _chain_prev_step(kind, i, zones, has_couch, household, remain)
	var a := 0.0
	if pi >= 0:
		a = _chain_spot(uid, day, kind, pi, lo, span, origin, anchors, zones, household)
	else:
		var before := -1
		for j in range(cur - 1, -1, -1):
			if _win[2 * j + 1] > _win[2 * j]:
				before = j
				break
		var lo_t := -HOME_NO_BOUND
		var px := 0.0
		if before >= 0:
			lo_t = d0 + _win[2 * before + 1]
			px = _window_last_spot(uid, d_idx, before, lo, span, origin, anchors, zones, household)
		var hi_t := d0 + _win[2 * cur]
		if hi_t - 0.001 <= lo_t:
			a = px
		else:
			a = _free_pose(uid, hi_t - 0.001, lo_t, hi_t, px, lo, span, origin, anchors, household, has_home2, zones, walk).x
	var kk := _chain_key(day, kind, i)
	_fp_act = act
	_fp_k = kk
	return _seg_pos(uid, kk, act, a, b, b, local - step.y, step.z, walk)


static func _win_kind(j: int) -> int:
	return Chain.EVENING if j == 0 or j == 3 else (Chain.MIDDAY if j == 2 else Chain.MORNING)


static func _win_day(j: int) -> int:
	return -1 if j == 0 else (1 if j == 4 else 0)


## Spot where window `j` (index in _win, relative to day `d_idx`) ends: the last present step of its chain.
static func _window_last_spot(uid: int, d_idx: int, j: int, lo: float, span: float, origin: float,
		anchors: PackedFloat32Array, zones: PackedFloat32Array, household: bool) -> float:
	var kind := _win_kind(j)
	var last := _chain_prev_step(kind, _chain_acts[kind].size(), zones, not anchors.is_empty(), household, HOME_NO_BOUND)
	return _chain_spot(uid, d_idx + _win_day(j), kind, last, lo, span, origin, anchors, zones, household)


## Writes the home-life pose of a resident into `out` (PackedFloat64Array, resized to 5):
## [x px, HomeKind, frame in that kind's sheet, flip (1 = faces left), seat anchor index or -1]. Pure and allocation-free; `has_home_sheet` false
## replaces the five home activities with anim idle cells 8-9. Not residential: centred standing idle.
## `anchors`/`facings` are the variant's seat anchors (px from the room's left edge) and facings (1 right, -1 left):
## the seated pose is drawn only at an anchor; with no anchors a REST_SIT segment is a standing idle instead.
static func home_life(uid: int, game_minutes: float, origin_px: float, width_px: float, residential: bool,
		has_home_sheet: bool, out: PackedFloat64Array, walk_px_per_min: float = HOME_WALK_PX_PER_MIN,
		anchors: PackedFloat32Array = PackedFloat32Array(), facings: PackedInt32Array = PackedInt32Array(),
		household: bool = true, has_home2: bool = false, zones: PackedFloat32Array = PackedFloat32Array(),
		rhythm: PackedFloat32Array = PackedFloat32Array(), has_bath: bool = false, arrive_min: float = -1.0,
		has_couch: bool = false) -> void:
	out.resize(5)
	out[4] = -1.0
	if not residential:
		out[0] = origin_px + width_px * 0.5
		out[1] = HomeKind.ANIM_SHEET
		out[2] = A_IDLE_FIRST + anim_flip(game_minutes, uid)
		out[3] = 0.0
		return
	if not _chains_ready:
		_apply_home_day({})
	var margin := minf(HOME_MARGIN_PX, width_px * 0.3)
	var lo := origin_px + margin
	var span := width_px - 2.0 * margin
	var k := 0
	var act := 0
	var pos := Vector3.ZERO
	if zones.is_empty() or rhythm.size() < 4:
		pos = _free_pose(uid, game_minutes, -HOME_NO_BOUND, HOME_NO_BOUND, 0.0, lo, span, origin_px, anchors, household, has_home2, zones, walk_px_per_min)
		act = _fp_act
		k = _fp_k
	else:
		pos = _chain_or_free_pose(uid, game_minutes, lo, span, origin_px, anchors, household, has_home2, zones, rhythm, walk_px_per_min, arrive_min)
		act = _fp_act
		k = _fp_k
	var x := pos.x
	var left := pos.y > 0.5
	var walking := pos.z > 0.5
	var couch_si := -1
	if has_couch and not walking and not anchors.is_empty() and couch_act_for(act) >= 0:
		# AR-029: only when the figure really is at its couch seat; otherwise the old pose stays.
		var csi := home_seat_index(uid, k, anchors.size())
		if absf(x - (origin_px + anchors[csi])) < 1.0:
			couch_si = csi
			act = couch_act_for(act)
	last_act = act
	out[0] = x
	out[3] = 1.0 if left else 0.0
	var flip := anim_flip(game_minutes, uid)
	if walking:
		out[1] = HomeKind.ANIM_SHEET
		out[2] = A_WALK_FIRST + anim_walk_frame(x, uid)
		return
	match act:
		HomeAct.COUCH_TV, HomeAct.COUCH_LEAN_DRINK, HomeAct.COUCH_READ, HomeAct.COUCH_PHONE:
			out[1] = HomeKind.COUCH_SHEET
			out[2] = couch_cell(act, game_minutes, uid)
			out[4] = float(couch_si)
			if RoomVariants.has_seat_facing(facings, couch_si):
				out[3] = 1.0 if RoomVariants.seat_faces_left(facings, couch_si) else 0.0
			else:
				out[3] = 0.0
		HomeAct.SHOWER, HomeAct.TOWEL, HomeAct.TEETH, HomeAct.FACE:
			if has_bath:
				out[1] = HomeKind.BATH_SHEET
				out[2] = (act - HomeAct.SHOWER) * BATH_CELL_STEP + flip
			else:
				out[1] = HomeKind.ANIM_SHEET
				out[2] = A_IDLE_FIRST + flip
		HomeAct.REST_SIT:
			out[1] = HomeKind.OLD_SHEET
			out[2] = F_SIT
			var si := home_seat_index(uid, k, anchors.size())
			out[4] = float(si)
			if RoomVariants.has_seat_facing(facings, si):
				out[3] = 1.0 if RoomVariants.seat_faces_left(facings, si) else 0.0
		HomeAct.TEA, HomeAct.READ, HomeAct.WATER_PLANTS, HomeAct.STRETCH, HomeAct.SWEEP:
			if has_home_sheet:
				out[1] = HomeKind.HOME_SHEET
				match act:
					HomeAct.TEA:
						out[2] = HOME_CELL_TEA + flip
					HomeAct.READ:
						out[2] = HOME_CELL_READ + flip
					HomeAct.WATER_PLANTS:
						out[2] = HOME_CELL_WATER + flip
					HomeAct.STRETCH:
						out[2] = HOME_CELL_STRETCH + flip
					_:
						out[2] = HOME_CELL_SWEEP + (floori(game_minutes / anim_flip_minutes) + absi(uid)) % HOME_SWEEP_FRAMES
			else:
				out[1] = HomeKind.ANIM_SHEET
				out[2] = A_IDLE_FIRST + flip
		HomeAct.COOK, HomeAct.DISHES, HomeAct.PHONE, HomeAct.TV, HomeAct.YOGA, HomeAct.LAUNDRY, HomeAct.DUSTING,\
		HomeAct.WINDOW_GAZE, HomeAct.GUITAR, HomeAct.LAPTOP:
			if has_home2:
				out[1] = HomeKind.HOME2_SHEET
				out[2] = (act - HomeAct.COOK) * HOME2_CELL_STEP + flip
			else:  # only a rhythm act can get here without the sheet: idle at its zone spot
				out[1] = HomeKind.ANIM_SHEET
				out[2] = A_IDLE_FIRST + flip
		_:
			out[1] = HomeKind.ANIM_SHEET
			out[2] = A_IDLE_FIRST + flip


## Bed time (minute of day) of a uid: `bed` plus a deterministic offset in +-`offset`.
static func sleep_bed_minute(uid: int, bed: float = SLEEP_BED_MIN, offset: float = SLEEP_OFFSET_MIN) -> float:
	return bed + (_home_hf(uid, -2, 21) * 2.0 - 1.0) * offset


## Wake time (minute of day) of a uid: `wake` plus a deterministic offset in +-`offset`.
static func sleep_wake_minute(uid: int, wake: float = SLEEP_WAKE_MIN, offset: float = SLEEP_OFFSET_MIN) -> float:
	return wake + (_home_hf(uid, -2, 22) * 2.0 - 1.0) * offset


## True when a uid is inside its night window at `game_minutes` (absolute clock, `minutes_per_day` long days).
## The window runs from the bed time past midnight to the wake time (both stay inside one day's range).
static func is_asleep_time(uid: int, game_minutes: float, minutes_per_day: float, bed: float = SLEEP_BED_MIN,
		wake: float = SLEEP_WAKE_MIN, offset: float = SLEEP_OFFSET_MIN) -> bool:
	var m := fposmod(game_minutes, minutes_per_day)
	return m >= sleep_bed_minute(uid, bed, offset) or m < sleep_wake_minute(uid, wake, offset)


## Shared sleep decision (people and room lights): true when `uids` is non-empty and EVERY resident is inside its night
## window at `game_minutes`. GlowModel calls this so a home's main lights go off exactly when its residents lie down.
static func all_asleep_time(uids: PackedInt32Array, game_minutes: float, minutes_per_day: float, bed: float = SLEEP_BED_MIN,
		wake: float = SLEEP_WAKE_MIN, offset: float = SLEEP_OFFSET_MIN) -> bool:
	if uids.is_empty():
		return false
	for uid in uids:
		if not is_asleep_time(uid, game_minutes, minutes_per_day, bed, wake, offset):
			return false
	return true


## Bed minute at which the LAST resident of `uids` lies down (when all are asleep); -1 for no residents.
static func all_asleep_start_minute(uids: PackedInt32Array, bed: float = SLEEP_BED_MIN, offset: float = SLEEP_OFFSET_MIN) -> float:
	if uids.is_empty():
		return -1.0
	var latest := -1.0e9
	for uid in uids:
		latest = maxf(latest, sleep_bed_minute(uid, bed, offset))
	return latest


## Night pose of a home resident. Writes `out` (resized to 2): [x px, flip (1 = head on the right)] and returns the SleepMode.
## `bed_x` is the bed centre in px from the room's left edge (< 0 = no floor bed). Allocation-free.
static func sleep_life(uid: int, game_minutes: float, minutes_per_day: float, origin_px: float, width_px: float,
		bed_x: float, head_dir: int, out: PackedFloat64Array, bed: float = SLEEP_BED_MIN, wake: float = SLEEP_WAKE_MIN,
		offset: float = SLEEP_OFFSET_MIN) -> int:
	out.resize(2)
	if not is_asleep_time(uid, game_minutes, minutes_per_day, bed, wake, offset):
		return SleepMode.AWAKE
	out[1] = 1.0 if head_dir > 0 else 0.0
	if bed_x < 0.0:
		out[0] = origin_px + width_px * 0.5
		return SleepMode.STANDING
	out[0] = origin_px + bed_x
	return SleepMode.IN_BED


## Sleep sheet path for an old sheet path (`..._sheet_96x128.png` -> `..._sleep_sheet_160x64.png`).
static func sleep_path_for(path: String) -> String:
	return path.replace("_sheet_96x128.png", SLEEP_SUFFIX)


## Breathing cell (0 or 1) of a sleeper at real time `msec`, staggered by uid.
static func sleep_cell(msec: int, uid: int) -> int:
	return (msec / SLEEP_BREATH_MSEC + absi(uid)) & 1


## Dictionary form of home_life: {x, cell_kind (HomeKind), frame, flip (bool)}. Convenient for tests; _draw uses home_life.
static func home_pose(uid: int, game_minutes: float, origin_px: float, width_px: float, residential: bool,
		has_home_sheet: bool = true, walk_px_per_min: float = HOME_WALK_PX_PER_MIN,
		anchors: PackedFloat32Array = PackedFloat32Array(), facings: PackedInt32Array = PackedInt32Array(),
		household: bool = true, has_home2: bool = false, zones: PackedFloat32Array = PackedFloat32Array(),
		rhythm: PackedFloat32Array = PackedFloat32Array(), has_bath: bool = false) -> Dictionary:
	var out := PackedFloat64Array()
	home_life(uid, game_minutes, origin_px, width_px, residential, has_home_sheet, out, walk_px_per_min, anchors, facings,
			household, has_home2, zones, rhythm, has_bath)
	return {"x": out[0], "cell_kind": int(out[1]), "frame": int(out[2]), "flip": out[3] > 0.5}


## Anim sheet path for an old sheet path (`..._sheet_96x128.png` -> `..._anim_sheet_96x128.png`).
static func anim_path_for(path: String) -> String:
	return path.replace("_sheet_96x128.png", ANIM_SUFFIX)


## First row (0-based) in each of the 8 cells of a sheet image that has alpha above ALPHA_THRESHOLD.
## A cell with no ink falls back to the HEAD_TOP constant. Pure, so it is unit-testable with a built Image.
static func head_top_rows(img: Image) -> PackedInt32Array:
	var out := PackedInt32Array()
	var cw := int(CELL_SIZE.x)
	var ch := mini(int(CELL_SIZE.y), img.get_height())
	for cell in HEAD_TOP.size():
		var top := HEAD_TOP[cell]
		var found := false
		for y in ch:
			for x in cw:
				var px := cell * cw + x
				if px < img.get_width() and img.get_pixel(px, y).a8 > ALPHA_THRESHOLD:
					top = y
					found = true
					break
			if found:
				break
		out.append(top)
	return out


## Number of fully transparent rows below the lowest ink row of an image (0 for an empty image).
static func bottom_padding(img: Image) -> int:
	for y in range(img.get_height() - 1, -1, -1):
		for x in img.get_width():
			if img.get_pixel(x, y).a8 > ALPHA_THRESHOLD:
				return img.get_height() - 1 - y
	return 0


## Head-top row of a cell on the given sheet, measured from the texture (cached), else the constant.
func _head_top(index: int, tex: Texture2D, frame: int) -> int:
	if not _head_tops.has(index):
		var img := tex.get_image()
		if img != null and img.is_compressed():
			img.decompress()
		_head_tops[index] = head_top_rows(img) if img != null else HEAD_TOP
	return (_head_tops[index] as PackedInt32Array)[frame]


## Role string of a uid (cached; "" when the person is gone).
func _role_for(uid: int) -> String:
	if not _role_of.has(uid):
		var pr: Person = sim.person(uid)
		_role_of[uid] = pr.role if pr != null else ""
	return _role_of[uid] as String


## Sheet index to draw for a uid: its role sheet when that file loads, else the pool sheet.
func _index_for_uid(uid: int) -> int:
	if debug_force_sheet >= 0:
		return debug_force_sheet
	if not _role_of.has(uid):
		var pr: Person = sim.person(uid)
		_role_of[uid] = pr.role if pr != null else ""
	var idx := sheet_index_for(_role_of[uid], uid)
	if _role_of[uid] == "clerk":
		var cp: Person = sim.person(uid)
		var cpl: TowerModel.Placement = sim.model.placement(cp.home_uid) if cp != null and sim.model != null else null
		if cpl != null:
			idx = clerk_sheet_index(clerk_sheet_for(cpl.def_id))
		if _anim_sheet(idx) != null:
			return idx
		return ROLE_SHEET_FIRST + absi(uid) % 2  # no clerk art: cleaner sheet
	if idx >= ROLE_SHEET_FIRST and _sheet(idx) == null:
		return sheet_index(uid)
	return idx


func _sheet(index: int) -> Texture2D:
	if not _sheets.has(index):
		var path := sheet_path_for_index(index)
		_sheets[index] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _sheets[index] as Texture2D


func _anim_sheet(index: int) -> Texture2D:
	if not _anim_sheets.has(index):
		var path := anim_path_for(sheet_path_for_index(index))
		_anim_sheets[index] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _anim_sheets[index] as Texture2D


func _deskback_sheet(index: int) -> Texture2D:
	if not _deskback_sheets.has(index):
		var path := deskback_path_for(sheet_path_for_index(index))
		_deskback_sheets[index] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _deskback_sheets[index] as Texture2D


func _bath_sheet(index: int) -> Texture2D:
	if not _bath_sheets.has(index):
		var path := bath_path_for(sheet_path_for_index(index))
		_bath_sheets[index] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _bath_sheets[index] as Texture2D


func _couch_sheet(index: int) -> Texture2D:
	if not _couch_sheets.has(index):
		var path := couch_path_for(sheet_path_for_index(index))
		_couch_sheets[index] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _couch_sheets[index] as Texture2D


func _home2_sheet(index: int) -> Texture2D:
	if not _home2_sheets.has(index):
		var path := home2_path_for(sheet_path_for_index(index))
		_home2_sheets[index] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _home2_sheets[index] as Texture2D


func _sleep_sheet(index: int) -> Texture2D:
	if not _sleep_sheets.has(index):
		var path := sleep_path_for(sheet_path_for_index(index))
		_sleep_sheets[index] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _sleep_sheets[index] as Texture2D


## Game minute the resident `uid` arrived home (seen away, then at home), -1 when never seen arriving. View-side, O(1).
func _note_home_arrival(uid: int, clock_min: float) -> float:
	if _was_away.has(uid):
		_home_arrive[uid] = clock_min
		_was_away.erase(uid)
	return float(_home_arrive.get(uid, -1.0))


func _home_sheet(index: int) -> Texture2D:
	if not _home_sheets.has(index):
		var path := home_path_for(sheet_path_for_index(index))
		_home_sheets[index] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _home_sheets[index] as Texture2D


## Placement of a row living at home (USING, rest activity, residential room), or null. Presentation only.
func _home_placement(ro: int, act: int) -> TowerModel.Placement:
	if act != ACT_REST or int(_rows[ro + 4]) != Person.State.USING or sim.model == null:
		return null
	if role_skips_home_life(_role_for(int(_rows[ro + 5]))):
		return null
	var pl := sim.model.placement_at(Vector2i(floori(_rows[ro]), roundi(_rows[ro + 1])))
	if pl == null or not is_home_room(pl.def_id):
		return null
	return pl


func _overlay(level: int) -> Texture2D:
	if not _overlays.has(level):
		var path := OVERLAY_PATH % level
		_overlays[level] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _overlays[level] as Texture2D


func _visible_rect() -> Rect2:
	if camera != null:
		return camera.get_visible_world_rect()
	return get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()


func _draw() -> void:
	_redraw_pending = false
	_last_redraw_msec = Time.get_ticks_msec()
	if sim == null:
		return
	var vis := _visible_rect().grow(float(TowerGrid.CELL_W))
	var cfg := sim.config
	# Visible world rect -> cell space (x cells, y floors up), one floor and one cell of margin.
	var cells := cull_rect_cells(vis)
	var n := sim.people_view_rows(cells, _rows)
	_pend_foot.clear()
	_pend_info.clear()
	_zzz_pts.clear()
	# Order rows far lane first (nearer lanes overlap them), and within a lane group by sheet so same-texture
	# sprites are drawn consecutively and the canvas batches them. Sheet order inside one lane is only visible
	# where two figures of the same lane overlap; that order was arbitrary (sim dictionary order) before.
	var lc := cfg.lane_count
	_lane_of.resize(n)
	_sheet_of.resize(n)
	_cell_of.resize(n)
	_seat_x.resize(n)
	_lane_q.resize(n)
	_seat_left.resize(n)
	_seat_lift.resize(n)
	_stand.resize(n)
	_assign_seats(n)
	_assign_queue(n)
	var clock_min := sim.clock.time_minutes()
	_update_serves(n)
	var has_activity := Simulation.VIEW_ROW_STRIDE > 6
	for i in n:
		var ro := i * Simulation.VIEW_ROW_STRIDE
		if _lane_of[i] < 0:
			_lane_of[i] = int(_rows[ro + 2]) % lc
		var sidx := _index_for_uid(int(_rows[ro + 5]))
		var cell := -1
		if stress_level(int(_rows[ro + 3]) as StressModel.Tint) < 3:
			var act := int(_rows[ro + 6]) if has_activity else 0
			if act == ACT_WORK and _lane_of[i] >= lc and _deskback_sheet(sidx) != null:
				_cell_of[i] = deskback_cell(int(_rows[ro + 5]), clock_min)
				_sheet_of[i] = sidx + DESKBACK_KEY_OFFSET
				continue
		if stress_level(int(_rows[ro + 3]) as StressModel.Tint) < 3 and _anim_sheet(sidx) != null:
			var act := int(_rows[ro + 6]) if has_activity else 0
			var hp := _home_placement(ro, act)
			if hp != null:
				# At home: a pure schedule pose. Same lane as seated people (drawn first, behind walkers).
				var huid := int(_rows[ro + 5])
				var hsheet := _home_sheet(sidx)
				var h2sheet := _home2_sheet(sidx)
				var bsheet := _bath_sheet(sidx)
				var smode := _night_pose(hp, huid, clock_min, sidx)
				if smode != SleepMode.AWAKE:
					_seat_x[i] = float(_sleep_out[0]) / float(TowerGrid.CELL_W)
					_seat_left[i] = int(_sleep_out[1])
					_lane_of[i] = lc
					_cell_of[i] = smode
					_sheet_of[i] = sidx + SLEEP_KEY_OFFSET
					continue
				home_life(huid, clock_min, float(hp.cell.x * TowerGrid.CELL_W), float(hp.width * TowerGrid.CELL_W), true,
						hsheet != null, _home_out, sim.config.walk_speed * float(TowerGrid.CELL_W),
						sim.model.variants.zone_couch(hp.def_id, hp.variant), sim.model.variants.zone_couch_facing(hp.def_id, hp.variant),
						is_household_room(hp.def_id), h2sheet != null, sim.model.variants.zone_pack(hp.def_id, hp.variant),
						_rhythm_for(sim.model.variants), bsheet != null,
						float(_rows[ro + 7]) if Simulation.VIEW_ROW_STRIDE > 7 else -1.0,
						sim.model.variants.has_couch_pose(hp.def_id) and _couch_sheet(sidx) != null)
				_seat_x[i] = float(_home_out[0]) / float(TowerGrid.CELL_W)
				_seat_left[i] = int(_home_out[3])
				_seat_lift[i] = 0.0
				if int(_home_out[4]) >= 0:
					_seat_lift[i] = sim.model.variants.seat_lift(hp.def_id, hp.variant, int(_home_out[4]))
				if int(_home_out[1]) == HomeKind.COUCH_SHEET:
					_seat_lift[i] = sim.model.variants.couch_lift(hp.def_id)  # room floor vs couch floor; hips are baked in
				_lane_of[i] = lc
				var hkind := int(_home_out[1])
				_cell_of[i] = int(_home_out[2]) if hkind != HomeKind.OLD_SHEET else -1
				_sheet_of[i] = sidx + (0 if hkind == HomeKind.OLD_SHEET else (ANIM_KEY_OFFSET if hkind == HomeKind.ANIM_SHEET else (HOME2_KEY_OFFSET if hkind == HomeKind.HOME2_SHEET else (BATH_KEY_OFFSET if hkind == HomeKind.BATH_SHEET else (COUCH_KEY_OFFSET if hkind == HomeKind.COUCH_SHEET else HOME_KEY_OFFSET)))))
				continue
			var trv := _rows[ro] * float(TowerGrid.CELL_W) + _rows[ro + 1] * float(TowerGrid.FLOOR_H)
			cell = anim_cell(int(_rows[ro + 4]) as Person.State, act, trv, clock_min, int(_rows[ro + 5]), _lane_of[i] >= lc)
		if _stand[i] == 2 and cell >= 0:  # strolling between stand spots: walk cycle
			cell = A_WALK_FIRST + anim_walk_frame(_seat_x[i] * float(TowerGrid.CELL_W), int(_rows[ro + 5]))
		if cell >= 0 and sidx >= CLERK_SHEET_FIRST:
			cell = _clerk_cell_for(ro, cell)
		_cell_of[i] = cell
		_sheet_of[i] = sidx + (ANIM_KEY_OFFSET if cell >= 0 else 0)
	_ease_rows(n)
	group_order(_lane_of, _sheet_of, n, lc + 1, ROLE_SHEET_TOTAL * 8, _order, _lane_start)
	var dots := use_dots(_screen_scale(), n)
	_draw_calls = 0
	_sleepers_drawn = false
	for k in n:
		var o := _order[k] * Simulation.VIEW_ROW_STRIDE
		var seated := _lane_of[_order[k]] >= lc
		var lane := 0 if seated else int(_rows[o + 2])
		if _lane_q[_order[k]] >= 0:
			lane = _lane_q[_order[k]]
		var li := lane % lc
		var foot := foot_position(_seat_x[_order[k]], _rows[o + 1], lane, cfg.band_height_frac, lc)
		foot.y += ground_drop_px(sim.model, _seat_x[_order[k]], _rows[o + 1])
		if not vis.has_point(foot):
			continue
		var tint := int(_rows[o + 3]) as StressModel.Tint
		var uid := int(_rows[o + 5])
		var x := _seat_x[_order[k]]  # drawn x (equals the sim x for walkers), so eased figures face their motion
		if _last_x.has(uid) and _lane_q[_order[k]] < 0:
			var dx: float = x - float(_last_x[uid])
			if absf(dx) > 0.0001:
				_facing_left[uid] = dx < 0.0
		_last_x[uid] = x
		if dots:
			_draw_dot(foot, tint_color(tint), li)
			continue
		var cell := _cell_of[_order[k]]
		var key := _sheet_of[_order[k]]
		if key >= SLEEP_KEY_OFFSET and key < BATH_KEY_OFFSET:
			_draw_sleeper(key - SLEEP_KEY_OFFSET, cell, foot, uid, _seat_left[_order[k]], li)
			continue
		var couch := key >= COUCH_KEY_OFFSET
		var bath := not couch and key >= BATH_KEY_OFFSET
		var home2 := not bath and not couch and key >= HOME2_KEY_OFFSET
		var home := not home2 and not bath and not couch and key >= HOME_KEY_OFFSET
		var deskback := not home and not home2 and not bath and not couch and key >= DESKBACK_KEY_OFFSET
		var sidx := key - (COUCH_KEY_OFFSET if couch else BATH_KEY_OFFSET if bath else (HOME2_KEY_OFFSET if home2 else (HOME_KEY_OFFSET if home else (DESKBACK_KEY_OFFSET if deskback else (ANIM_KEY_OFFSET if cell >= 0 else 0)))))
		var tex := _couch_sheet(sidx) if couch else _bath_sheet(sidx) if bath else _home2_sheet(sidx) if home2 else _home_sheet(sidx) if home else (_deskback_sheet(sidx) if deskback else (_anim_sheet(sidx) if cell >= 0 else _sheet(sidx)))
		if tex == null:
			_draw_figure(foot, tint_color(tint), li)
			continue
		var travel := foot.x + _rows[o + 1] * float(TowerGrid.FLOOR_H)
		var level := stress_level(tint)
		var fstate := Person.State.WALKING if _stand[_order[k]] == 2 else int(_rows[o + 4]) as Person.State
		var frame := cell if cell >= 0 else frame_index(fstate, level, travel, seated)
		var flip := bool(_facing_left.get(uid, false))
		if _seat_left[_order[k]] >= 0:
			flip = _seat_left[_order[k]] == 1  # seated: face the chair's direction, not the last walk direction
		var drawn := Vector2(foot.x, foot.y - _seat_lift[_order[k]])  # hips on the stool/bench seat, not on the floor
		if deskback:
			_draw_sprite(tex, Vector2(drawn.x, drawn.y - DESKBACK_LIFT_PX), frame, false, li)  # back view: never mirrored
		else:
			_draw_sprite(tex, drawn, frame, flip, li)
		if level >= 3 and cell < 0:
			_pend_foot.append(drawn)
			_pend_info.append(_head_top(sidx, tex, frame))
			_pend_info.append(level)
	# Second pass: every stress overlay after all sprites, so a nearer figure never hides another's overlay.
	for j in _pend_foot.size():
		_draw_overlay(_pend_foot[j], _pend_info[j * 2], _pend_info[j * 2 + 1])
	# Third pass: Zzz bubbles over everything.
	for j in _zzz_pts.size():
		_draw_zzz(_zzz_pts[j])


## Zone rhythm scratch [minutes per day, bed minute, wake minute, offset] from the sleep settings (no allocation after the first call).
func _rhythm_for(rv: RoomVariants) -> PackedFloat32Array:
	_rhythm.resize(5)
	_rhythm[0] = float(sim.config.minutes_per_day)
	_rhythm[1] = sleep_setting(rv, "bed_minute", SLEEP_BED_MIN)
	_rhythm[2] = sleep_setting(rv, "wake_minute", SLEEP_WAKE_MIN)
	_rhythm[3] = sleep_setting(rv, "offset_minutes", SLEEP_OFFSET_MIN)
	_rhythm[4] = home_midday_at
	return _rhythm


## Night pose of the home resident of placement `hp`: fills `_sleep_out` ([x px, flip]) and returns the SleepMode.
## Without a sleep sheet a bed sleeper stands beside the bed instead (flip then means nothing). Presentation only.
func _night_pose(hp: TowerModel.Placement, uid: int, clock_min: float, sidx: int) -> int:
	var rv: RoomVariants = sim.model.variants
	var bed_x := rv.bed_anchor(hp.def_id, hp.variant)
	var head := rv.bed_head_dir(hp.def_id, hp.variant)
	var origin := float(hp.cell.x * TowerGrid.CELL_W)
	var width := float(hp.width * TowerGrid.CELL_W)
	var mode := sleep_life(uid, clock_min, float(sim.config.minutes_per_day), origin, width, bed_x, head, _sleep_out,
			sleep_setting(rv, "bed_minute", SLEEP_BED_MIN), sleep_setting(rv, "wake_minute", SLEEP_WAKE_MIN),
			sleep_setting(rv, "offset_minutes", SLEEP_OFFSET_MIN))
	_sleep_lift[uid] = rv.bed_lift(hp.def_id, hp.variant, SLEEP_LIFT_PX)
	if mode == SleepMode.IN_BED and _sleep_sheet(sidx) == null:
		_sleep_out[0] = clampf(_sleep_out[0] - float(head) * rv.sleep_value("bed_side_px", SLEEP_SIDE_PX), origin + 24.0, origin + width - 24.0)
		_sleep_out[1] = 0.0
	elif mode == SleepMode.IN_BED:
		_sleep_out[0] = clampf(_sleep_out[0], origin + SLEEP_CELL.x * 0.3, origin + width - SLEEP_CELL.x * 0.3)  ## the lying sprite stays inside its room
	return mode


## Draws one sleeper at `foot` (the bed centre / standing spot). `mode` is the SleepMode: IN_BED shows the lying sheet
## (or the standing idle cell beside the bed when the sheet is missing) plus the Zzz bubble; STANDING is a plain idle.
func _draw_sleeper(sidx: int, mode: int, foot: Vector2, uid: int, head_right: int, lane: int) -> void:
	var lying := _sleep_sheet(sidx) if mode == SleepMode.IN_BED else null
	if lying != null:
		var lift := float(_sleep_lift.get(uid, sim.model.variants.sleep_value("bed_lift_px", SLEEP_LIFT_PX)))
		var shade := 1.0 - 0.06 * float(lane)
		var src := Rect2(SLEEP_CELL.x * float(sleep_cell(Time.get_ticks_msec(), uid)), 0.0, SLEEP_CELL.x, SLEEP_CELL.y)
		var top := foot.y - lift - SLEEP_CELL.y
		if head_right == 1:
			draw_set_transform(Vector2(foot.x, 0.0), 0.0, Vector2(-1.0, 1.0))  ## mirror about the bed centre
			draw_texture_rect_region(lying, Rect2(-SLEEP_CELL.x * 0.5, top, SLEEP_CELL.x, SLEEP_CELL.y), src, Color(shade, shade, shade))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_rect_region(lying, Rect2(foot.x - SLEEP_CELL.x * 0.5, top, SLEEP_CELL.x, SLEEP_CELL.y), src, Color(shade, shade, shade))
		_draw_calls += 1
		_zzz_pts.append(Vector2(foot.x + (SLEEP_CELL.x * 0.3 if head_right == 1 else -SLEEP_CELL.x * 0.3), foot.y - lift - SLEEP_CELL.y - 6.0))
	else:
		var tex := _anim_sheet(sidx)
		if tex == null:
			_draw_figure(foot, tint_color(StressModel.Tint.CALM), lane)
		else:
			_draw_sprite(tex, foot, A_IDLE_FIRST, false, lane)
		if mode == SleepMode.IN_BED:
			_zzz_pts.append(Vector2(foot.x, foot.y - float(TowerGrid.PERSON_H) - 6.0))
	if mode == SleepMode.IN_BED:
		_sleepers_drawn = true


## Speech bubble with three Z glyphs rising and fading in a ZZZ_CYCLE_MSEC loop. `at` is the bubble's tail tip (just above
## the head). World-space, so it scales with the figure. No allocation: the style box and tail polygon are reused.
func _draw_zzz(at: Vector2) -> void:
	if _zzz_box == null:
		_zzz_box = StyleBoxFlat.new()
		_zzz_box.bg_color = Color(0.97, 0.97, 0.99, 0.95)
		_zzz_box.set_corner_radius_all(14)
		_zzz_box.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
		_zzz_box.shadow_size = 4
		_zzz_box.shadow_offset = Vector2(1.0, 2.0)
	var box := Rect2(at.x - 32.0, at.y - 8.0 - 40.0, 64.0, 40.0)
	draw_style_box(_zzz_box, box)
	_zzz_tail[0] = Vector2(at.x - 8.0, box.end.y - 1.0)
	_zzz_tail[1] = Vector2(at.x + 4.0, box.end.y - 1.0)
	_zzz_tail[2] = Vector2(at.x, at.y)
	draw_colored_polygon(_zzz_tail, _zzz_box.bg_color)
	var font := ThemeBuilder.ui_font()
	var phase := float(Time.get_ticks_msec() % ZZZ_CYCLE_MSEC) / float(ZZZ_CYCLE_MSEC)
	for g in 3:
		var p := fposmod(phase + float(g) / 3.0, 1.0)
		var size := 14 + g * 4
		var pos := Vector2(box.position.x + 9.0 + float(g) * 17.0, box.end.y - 9.0 - p * 10.0)
		draw_string(font, pos, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.25, 0.32, 0.6, sin(PI * p)))


## Seat lift (px) a figure is drawn with: the chair's lift only while seated; a figure still easing toward its chair
## walks on the floor (B4: it was drawn lifted, so it looked seated in mid-air between chairs). Pure.
static func eased_seat_lift(lift: float, easing: bool) -> float:
	return 0.0 if easing else lift


## Ease pass (People audit fix 1): a USING person's drawn x is the seat anchor or home-life spot, which can be far from
## the sim x the trip ends at. Instead of popping there (and back at departure) the drawn x travels at EASE_SPEED_MULT
## times walk speed, in the walk pose, toward `_seat_x`. State lives in `_ease_px` only while a figure is displaced from
## its sim x. A figure first seen already seated (camera pan, load) starts as far along as its stay has lasted.
## Runs after the seat, queue and home passes; queue rows have their own easing. Presentation only.
func _ease_rows(n: int) -> void:
	var stride := Simulation.VIEW_ROW_STRIDE
	var t := sim.clock.time_minutes()
	var dt := t - _e_t if _e_t >= 0.0 else QUEUE_JUMP_MIN + 1.0
	var snap := dt < 0.0 or dt > QUEUE_JUMP_MIN
	_e_t = t
	var px_per_min := sim.config.walk_speed * float(TowerGrid.CELL_W) * EASE_SPEED_MULT
	var step_px := px_per_min * maxf(dt, 0.0)
	var keep: Dictionary = {}
	var lc := sim.config.lane_count
	for i in n:
		if _lane_q[i] >= 0:
			continue
		var ro := i * stride
		var uid := int(_rows[ro + 5])
		var true_px := float(_rows[ro]) * float(TowerGrid.CELL_W)
		var target := float(_seat_x[i]) * float(TowerGrid.CELL_W)
		var known := _ease_px.has(uid)
		if not known and (int(_rows[ro + 4]) != Person.State.USING or absf(target - true_px) < EASE_EPS_PX):
			continue
		var cur: float
		if known:
			cur = target if snap else move_toward(float(_ease_px[uid]), target, step_px)
		else:
			var elapsed_px := INF
			var pr := sim.person(uid)
			if not snap and pr != null and pr.trip != null:
				elapsed_px = maxf(t - pr.trip.segment_at(t).t0, 0.0) * px_per_min
			cur = move_toward(true_px, target, elapsed_px)
		var easing := absf(cur - target) >= EASE_EPS_PX
		if easing or absf(cur - true_px) >= EASE_EPS_PX:
			keep[uid] = cur
		if not easing:
			continue
		_seat_x[i] = cur / float(TowerGrid.CELL_W)
		_seat_left[i] = -1  # face the direction of motion
		_seat_lift[i] = eased_seat_lift(_seat_lift[i], easing)  # walking: feet on the floor, not hips on the chair height
		_lane_of[i] = int(_rows[ro + 2]) % lc  # a walker's lane, not the seated layer
		var sidx := _index_for_uid(uid)
		if stress_level(int(_rows[ro + 3]) as StressModel.Tint) < 3 and _anim_sheet(sidx) != null:
			_cell_of[i] = A_WALK_FIRST + anim_walk_frame(cur + float(_rows[ro + 1]) * float(TowerGrid.FLOOR_H), uid)
			_sheet_of[i] = sidx + ANIM_KEY_OFFSET
		else:
			_cell_of[i] = -1
			_sheet_of[i] = sidx
	_ease_px = keep


## Seat pass: fills `_seat_x` (drawn x per row) and marks seated rows of anchored rooms with lane `lane_count`
## (other rows get -1 in `_lane_of`, resolved by the caller). People of one room are ranked by uid so up to
## n of them take distinct chairs (RoomVariants.seat_index). Presentation only; reuses scratch buffers.
func _assign_seats(n: int) -> void:
	var stride := Simulation.VIEW_ROW_STRIDE
	_seat_keys.clear()
	_seat_rank.clear()
	for i in n:
		_lane_of[i] = -1
		_seat_left[i] = -1
		_seat_lift[i] = 0.0
		_stand[i] = 0
		_seat_x[i] = _rows[i * stride]
		if _clerk_placement(i * stride) != null:
			continue  # clerks stand at the counter end, never take a customer chair
		if _browse_placement(i * stride) != null:
			continue  # browsing visitors take browse spots, not chairs
		var pl := _seat_placement(i * stride)
		if pl != null:
			_seat_keys.append((pl.uid << 32) | int(_rows[i * stride + 5]))
	_seat_keys.sort()
	var prev := -1
	var rank := 0
	for key in _seat_keys:
		var pu := key >> 32
		rank = rank + 1 if pu == prev else 0
		prev = pu
		_seat_rank[key & 0xFFFFFFFF] = rank
	var lc := sim.config.lane_count
	_clerk_rank.clear()
	for i in n:
		var ro := i * stride
		var cpl := _clerk_placement(ro)
		if cpl != null:  # shop clerk: stands near the room's left edge, one slot per clerk, facing into the room
			var cr := int(_clerk_rank.get(cpl.uid, 0))
			_clerk_rank[cpl.uid] = cr + 1
			var cplan := clerk_plan(cr, cpl.cell.x, cpl.width, sim.model.variants.staff_anchors(cpl.def_id, cpl.variant), sim.model.variants.staff_facings(cpl.def_id, cpl.variant))
			_seat_x[i] = float(cplan["x"])
			_stand[i] = 1
			_seat_left[i] = 1 if bool(cplan["faces_left"]) else 0
			continue  # _lane_of stays -1: resolved to the row lane, so the clerk is drawn standing (not seated)
		var bpl := _browse_placement(ro)
		if bpl != null:  # visitor in a shop that lists browse spots: stands at one, ranked by uid
			var br := int(_clerk_rank.get(-1 - bpl.uid, 0))
			_clerk_rank[-1 - bpl.uid] = br + 1
			var bplan := browse_plan(br, bpl.cell.x, bpl.width, sim.model.variants.browse_spots(bpl.def_id, bpl.variant))
			_seat_x[i] = float(bplan["x"])
			_stand[i] = 1
			_seat_left[i] = 1 if bool(bplan["faces_left"]) else 0
			continue
		var pl := _seat_placement(ro)
		if pl == null:
			var spl := _stand_placement(ro)
			if spl != null:  # chairless room (clinic, security, plant, recycling, cinema lobby): stand and stroll between spots
				var rvs := sim.model.variants
				var splan := RoomVariants.stand_plan(int(_rows[ro + 5]), sim.clock.time_minutes(), rvs.stand_spots(spl.def_id, spl.variant), rvs.stand_segment_min, rvs.stand_travel_frac)
				_seat_x[i] = float(spl.cell.x) + float(splan["x"]) / float(TowerGrid.CELL_W)
				_stand[i] = 2 if bool(splan["moving"]) else 1
				_seat_left[i] = 1 if bool(splan["faces_left"]) else 0
			continue
		var anchors := sim.model.variants.seat_anchors(pl.def_id, pl.variant)
		var plan := RoomVariants.seat_plan(int(_seat_rank.get(int(_rows[ro + 5]), 0)), pl.uid, pl.cell.x, pl.width, anchors)
		_seat_x[i] = float(plan["x"])
		if bool(plan["standing"]):
			_stand[i] = 1
			_seat_left[i] = 1 if bool(plan["faces_left"]) else 0
			continue  # overflow stands at the room: `_lane_of` stays -1 (row lane), so no seated pose without a seat
		else:
			var facings := sim.model.variants.seat_facings(pl.def_id, pl.variant)
			var idx := int(plan["index"])
			_seat_lift[i] = sim.model.variants.seat_lift(pl.def_id, pl.variant, idx)
			if RoomVariants.has_seat_facing(facings, idx):
				_seat_left[i] = 1 if RoomVariants.seat_faces_left(facings, idx) else 0
		_lane_of[i] = lc


## Queue pass: places LIFT_WAIT rows in lines beside their shaft door. Rank = wait start (segment t0), then uid,
## per (shaft, floor) group, so it is deterministic and stable when someone ahead leaves. Drawn x eases toward the
## slot at walk speed, starting from the door x where the walker arrived. Fills `_seat_x` and `_lane_q`.
func _assign_queue(n: int) -> void:
	var stride := Simulation.VIEW_ROW_STRIDE
	_q_scratch.clear()
	var t := sim.clock.time_minutes()
	for i in n:
		_lane_q[i] = -1
		if int(_rows[i * stride + 4]) != Person.State.LIFT_WAIT:
			continue
		var uid := int(_rows[i * stride + 5])
		var pr := sim.person(uid)
		if pr == null or pr.trip == null:
			continue
		var sg := pr.trip.segment_at(t)
		var key := (sg.fac_uid << 16) | (roundi(_rows[i * stride + 1]) & 0xFFFF)
		if not _q_scratch.has(key):
			_q_scratch[key] = []
		(_q_scratch[key] as Array).append([sg.t0, uid, i, sg.fac_uid])
	var dt := t - _q_t if _q_t >= 0.0 else QUEUE_JUMP_MIN + 1.0
	var snap := dt < 0.0 or dt > QUEUE_JUMP_MIN
	_q_t = t
	var step_px := sim.config.walk_speed * float(TowerGrid.CELL_W) * maxf(dt, 0.0)
	var keep: Dictionary = {}
	var lc := sim.config.lane_count
	for key in _q_scratch:
		var grp: Array = _q_scratch[key]
		grp.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		var door_x: float = _rows[int(grp[0][2]) * stride]
		var pl := sim.model.placement(int(grp[0][3])) if sim.model != null else null
		var left_edge := float(pl.cell.x) if pl != null else door_x
		var right_edge := float(pl.cell.x + pl.width) if pl != null else door_x
		var dir := queue_direction(left_edge, right_edge)
		var edge := right_edge if dir > 0.0 else left_edge
		var gap := absf(edge - door_x) * float(TowerGrid.CELL_W)  # door x to the shaft edge the queue starts from
		var room := (float(TowerGrid.LOT_CELLS) - edge if dir > 0.0 else edge) * float(TowerGrid.CELL_W)
		var slots := queue_slot_count(room, sim.config.lifts.queue_draw_max)
		for r in grp.size():
			var i: int = grp[r][2]
			var uid: int = grp[r][1]
			var slot := queue_slot(r, slots)
			var target := (gap + queue_slot_px(slot, slots)) * dir
			var cur: float = float(_q_off.get(uid, 0.0))
			cur = target if snap else queue_step(cur, target, step_px)
			keep[uid] = cur
			# Walking to the slot: face away from the door; settled: face the door.
			_facing_left[uid] = (dir > 0.0) == (cur == target)
			_seat_x[i] = door_x + cur / float(TowerGrid.CELL_W)
			_lane_q[i] = queue_lane(slot, slots, lc)
	_q_off = keep


## Which way a queue extends from a shaft spanning [left_edge, right_edge) cells: toward the side with more floor (+1 right).
static func queue_direction(left_edge: float, right_edge: float) -> float:
	return 1.0 if float(TowerGrid.LOT_CELLS) - right_edge >= left_edge else -1.0


## Slots that fit: per-row capacity from `room_px` of floor beside the door (>= 1, <= QUEUE_MAX_PER_ROW),
## times QUEUE_ROWS, capped by `draw_max` (SimConfig lifts.queue_draw_max, 0 = no cap).
static func queue_slot_count(room_px: float, draw_max: int) -> int:
	var per_row := clampi(floori((room_px - QUEUE_START_PX - QUEUE_EDGE_MARGIN_PX) / QUEUE_SPACING_PX) + 1, 1, QUEUE_MAX_PER_ROW)
	var total := per_row * QUEUE_ROWS
	return mini(total, draw_max) if draw_max > 0 else total


## Slot of the person with queue rank `rank`: its own slot, or the last one when the queue outgrew `slots`.
static func queue_slot(rank: int, slots: int) -> int:
	return mini(rank, maxi(slots - 1, 0))


## Distance from the door of a slot (px, unsigned). Serpentine over rows of `slots / QUEUE_ROWS` (rounded up).
static func queue_slot_px(slot: int, slots: int) -> float:
	var per_row := maxi(ceili(float(slots) / float(QUEUE_ROWS)), 1)
	var row := slot / per_row
	var c := slot % per_row
	var col := c if row % 2 == 0 else per_row - 1 - c
	return QUEUE_START_PX + float(col) * QUEUE_SPACING_PX


## Lane (depth) of a slot: row and column parity zigzag so neighbours do not sit on one line.
static func queue_lane(slot: int, slots: int, lane_count: int) -> int:
	var per_row := maxi(ceili(float(slots) / float(QUEUE_ROWS)), 1)
	return ((slot / per_row) * 2 + (slot % per_row) % 2) % maxi(lane_count, 1)


## Moves `cur` toward `target` by at most `max_step` px (smooth, never overshoots).
static func queue_step(cur: float, target: float, max_step: float) -> float:
	return move_toward(cur, target, maxf(max_step, 0.0))


## Clerk cell for row `ro` (view only): idle at a spot, serve once when a new visitor row appeared in the room.
func _clerk_cell_for(ro: int, base_cell: int) -> int:
	var now := float(Time.get_ticks_msec()) / 1000.0
	var cpl := _clerk_placement(ro)
	if debug_clerk_cell >= 0 and cpl != null:
		return debug_clerk_cell
	var age := -1.0
	if cpl != null and _serve_start.has(cpl.uid):
		age = now - float(_serve_start[cpl.uid])
	return clerk_cell(base_cell < A_IDLE_FIRST or cpl == null, base_cell, now, age, int(_rows[ro + 5]))


## Visitor uids in `cur` that are not in `prev` (view only). Nothing counts as new before `primed` (first frame).
## A room absent last frame has an empty `prev`, so the first visitor into an empty shop is new.
static func new_arrivals(prev: Dictionary, cur: Dictionary, primed: bool) -> Array:
	var out: Array = []
	if not primed:
		return out
	for vuid in cur:
		if not prev.has(vuid):
			out.append(vuid)
	return out


## Records, per room, when a visitor row newly appeared (USING in a room that has a clerk sheet shop type): the serve trigger.
func _update_serves(n: int) -> void:
	if sim.model == null:
		return
	var stride := Simulation.VIEW_ROW_STRIDE
	var now := float(Time.get_ticks_msec()) / 1000.0
	var cur: Dictionary = {}
	for i in n:
		var ro := i * stride
		if int(_rows[ro + 4]) != Person.State.USING or _role_for(int(_rows[ro + 5])) != "visitor":
			continue
		var pl := sim.model.placement_at(Vector2i(floori(_rows[ro]), roundi(_rows[ro + 1])))
		if pl == null or not CLERK_SHEET_BY_DEF.has(pl.def_id):
			continue
		if not cur.has(pl.uid):
			cur[pl.uid] = {}
		cur[pl.uid][int(_rows[ro + 5])] = true
	for room in cur:
		if not new_arrivals(_room_visitors.get(room, {}), cur[room], _serve_primed).is_empty():
			_serve_start[room] = now
			if debug_log_serves:
				print("[serve] room %d serve start at %.2f" % [room, now])
	_room_visitors = cur
	_serve_primed = true


## The room a USING row's person works in as a shop clerk, or null (not a clerk, not USING, no room). Presentation only.
func _clerk_placement(ro: int) -> TowerModel.Placement:
	if int(_rows[ro + 4]) != Person.State.USING or sim.model == null:
		return null
	var pr := sim.person(int(_rows[ro + 5]))
	if pr == null or pr.role != "clerk":
		return null
	return sim.model.placement_at(Vector2i(floori(_rows[ro]), roundi(_rows[ro + 1])))


## Placement of a USING visitor row whose room variant lists browse spots, or null. Presentation only.
func _browse_placement(ro: int) -> TowerModel.Placement:
	if int(_rows[ro + 4]) != Person.State.USING or sim.model == null:
		return null
	if _role_for(int(_rows[ro + 5])) != "visitor":
		return null
	var pl := sim.model.placement_at(Vector2i(floori(_rows[ro]), roundi(_rows[ro + 1])))
	if pl == null or sim.model.variants.browse_spots(pl.def_id, pl.variant).is_empty():
		return null
	return pl


## Where the `rank`-th clerk of a room stands: x in cells and facing. Rank N takes staff anchor N (px from the room
## left edge, converted like seat anchors) facing per `facings` (1 right, -1 left; missing = right); with no anchor
## for that rank it falls back to the CLERK_OFFSET_CELLS/CLERK_SPACING_CELLS slots facing right.
## Returns {x: float, faces_left: bool, anchored: bool}. Pure.
static func clerk_plan(rank: int, origin_cell_x: int, width_cells: int, anchors: PackedFloat32Array, facings: PackedInt32Array) -> Dictionary:
	if rank >= 0 and rank < anchors.size():
		return {"x": RoomVariants.seat_x_at(origin_cell_x, width_cells, anchors, rank), "faces_left": RoomVariants.has_seat_facing(facings, rank) and RoomVariants.seat_faces_left(facings, rank), "anchored": true}
	return {"x": float(origin_cell_x) + CLERK_OFFSET_CELLS + float(rank) * CLERK_SPACING_CELLS, "faces_left": false, "anchored": false}


## Where the `rank`-th browsing visitor of a room stands: browse spot rank (wrapping when more visitors than
## spots), facing the room centre. Returns {x: float (cells), faces_left: bool}. Pure.
static func browse_plan(rank: int, origin_cell_x: int, width_cells: int, spots: PackedFloat32Array) -> Dictionary:
	var x := RoomVariants.seat_x_at(origin_cell_x, width_cells, spots, rank)
	return {"x": x, "faces_left": x > float(origin_cell_x) + float(width_cells) * 0.5}


## Placement of a USING row in a chairless room variant that lists stand spots, or null. Presentation only.
func _stand_placement(ro: int) -> TowerModel.Placement:
	if int(_rows[ro + 4]) != Person.State.USING or sim.model == null:
		return null
	var pl := sim.model.placement_at(Vector2i(floori(_rows[ro]), roundi(_rows[ro + 1])))
	if pl == null or sim.model.variants.stand_spots(pl.def_id, pl.variant).is_empty():
		return null
	return pl


## The anchored placement a row is seated in, or null (not USING, no room, or room without chair anchors).
func _seat_placement(ro: int) -> TowerModel.Placement:
	if int(_rows[ro + 4]) != Person.State.USING or sim.model == null:
		return null
	if role_skips_seats(_role_for(int(_rows[ro + 5]))):
		return null
	var pl := sim.model.placement_at(Vector2i(floori(_rows[ro]), roundi(_rows[ro + 1])))
	if pl == null or sim.model.variants.seat_anchors(pl.def_id, pl.variant).is_empty():
		return null
	return pl


## Translation that makes a (-1, 1) scale mirror about the vertical line x = `foot_x`: x' = offset - x. Pure.
static func mirror_offset_x(foot_x: float) -> float:
	return foot_x * 2.0


func _draw_sprite(tex: Texture2D, foot: Vector2, frame: int, flip: bool, lane: int) -> void:
	var shade := 1.0 - 0.06 * float(lane)
	# No draw_set_transform: a flip is a negative-width destination rect, so the transform state never changes
	# between sprites and consecutive same-texture draws batch.
	var src := Rect2(CELL_SIZE.x * float(frame), 0.0, CELL_SIZE.x, CELL_SIZE.y)
	var dst := Rect2(foot.x - CELL_SIZE.x * 0.5, foot.y - FEET_Y, CELL_SIZE.x, CELL_SIZE.y)
	if flip:  # mirror about the foot x with a transform: a negative-width rect is not reliable in 4.8 (figure drew a cell to the right)
		draw_set_transform(Vector2(mirror_offset_x(foot.x), 0.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect_region(tex, dst, src, Color(shade, shade, shade))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect_region(tex, dst, src, Color(shade, shade, shade))
	_draw_calls += 1


## Tiny-figure LOD: a stress-coloured bar the size of the figure's body, used when a person is a few px tall.
func _draw_dot(foot: Vector2, col: Color, lane: int) -> void:
	var shade := 1.0 - 0.06 * float(lane)
	var h := float(TowerGrid.PERSON_H)
	draw_rect(Rect2(foot.x - h * 0.12, foot.y - h * 0.8, h * 0.24, h * 0.8), Color(col.r * shade, col.g * shade, col.b * shade))
	_draw_calls += 1


func _screen_scale() -> float:
	if camera != null:
		return camera.zoom.x
	return get_viewport().get_canvas_transform().get_scale().x


## True when a person is drawn under DOT_MAX_PX tall on screen (zoom is the screen px per world px)
## AND the crowd is big (visible_count > DOT_CROWD_MIN). Small crowds keep real sprites at any zoom.
## Stress overlay size multiplier: 1 at zoom 1 and above, growing as 1/zoom (capped) so the cue stays at least about
## OVERLAY_MIN_SCREEN_PX wide on screen at the 0.5 tablet zoom (People audit fix 7).
static func overlay_scale(zoom: float) -> float:
	if zoom <= 0.0:
		return OVERLAY_MAX_SCALE
	return clampf(OVERLAY_MIN_SCREEN_PX / (OVERLAY_SIZE.x * zoom), 1.0, OVERLAY_MAX_SCALE)


static func use_dots(zoom: float, visible_count: int) -> bool:
	return float(TowerGrid.PERSON_H) * zoom < DOT_MAX_PX and visible_count > DOT_CROWD_MIN


## Cell-space query rect (x cells, y floors up) for a visible world rect, with one floor and one cell of margin.
## The view only ever asks the sim for this culled rect (A5 regime); it never calls the full row scan.
static func cull_rect_cells(vis: Rect2) -> Rect2:
	var cw := float(TowerGrid.CELL_W)
	var fh := float(TowerGrid.FLOOR_H)
	return Rect2(vis.position.x / cw - 1.0, -vis.end.y / fh - 1.0, vis.size.x / cw + 2.0, vis.size.y / fh + 2.0)


## Fills `order` with row indices sorted by lane bucket (far lane, i.e. highest lane index, first) and then by sheet
## index (counting sort, stable, no allocation once the buffers are sized). `lanes` are 0..lane_count-1, `sheets`
## 0..sheet_total-1, `starts` is scratch. Same-lane same-sheet rows keep their input order.
static func group_order(lanes: PackedInt32Array, sheets: PackedInt32Array, n: int, lane_count: int, sheet_total: int,
		order: PackedInt32Array, starts: PackedInt32Array) -> void:
	var keys := lane_count * sheet_total
	starts.resize(keys + 1)
	starts.fill(0)
	order.resize(n)
	for i in n:
		starts[(lane_count - 1 - lanes[i]) * sheet_total + sheets[i] + 1] += 1
	for b in keys:
		starts[b + 1] += starts[b]
	for i in n:
		var key := (lane_count - 1 - lanes[i]) * sheet_total + sheets[i]
		order[starts[key]] = i
		starts[key] += 1


## Overlay above the head; its lowest ink sits OVERLAY_GAP px over the head top (transparent art padding is skipped).
func _draw_overlay(foot: Vector2, head_top: int, level: int) -> void:
	var osc := overlay_scale(_screen_scale())
	var ov := _overlay(level)
	if ov == null:
		return
	var top := foot.y - FEET_Y + float(head_top) - OVERLAY_GAP - OVERLAY_SIZE.y * osc + float(_overlay_padding(level, ov)) * osc
	draw_texture_rect(ov, Rect2(foot.x - OVERLAY_SIZE.x * 0.5 * osc, top, OVERLAY_SIZE.x * osc, OVERLAY_SIZE.y * osc), false)


func _overlay_padding(level: int, ov: Texture2D) -> int:
	if not _overlay_pad.has(level):
		var img := ov.get_image()
		if img != null and img.is_compressed():
			img.decompress()
		_overlay_pad[level] = bottom_padding(img) if img != null else 0
	return _overlay_pad[level]


func _draw_figure(foot: Vector2, col: Color, lane: int) -> void:
	var shade := 1.0 - 0.06 * float(lane)
	var c := Color(col.r * shade, col.g * shade, col.b * shade)
	var body := Rect2(foot.x - BODY_W * 0.5, foot.y - BODY_H, BODY_W, BODY_H)
	draw_rect(body.grow(TowerGrid.LEGACY_SCALE), OUTLINE)
	draw_rect(body, c)
	var head := Vector2(foot.x, foot.y - BODY_H - HEAD_R + TowerGrid.LEGACY_SCALE)
	draw_circle(head, HEAD_R + TowerGrid.LEGACY_SCALE, OUTLINE)
	draw_circle(head, HEAD_R, Color("#E8C9A0"))
