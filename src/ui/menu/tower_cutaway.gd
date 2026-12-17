class_name TowerCutaway
extends Control
## Code-drawn tower cross-section for the menu and save card, built from the real room art.
## Anchored bottom-centre: the tower grows from the bottom of its rect. Static (no motion).

const ROOM_DIR := "res://assets/sprites/glossy/rooms/"
const LIFT_DIR := "res://assets/sprites/glossy/lift/"
const FLOOR_W := 1536.0   ## art units of room width per floor (shaft excluded)
const SHAFT_W := 256.0
const FLOOR_H := 256.0
const FRAME := 24.0        ## art units of gold frame each side
const GOLD := Color("#E2A93A")
const GOLD_HI := Color("#F8DD94")
const GOLD_DEEP := Color("#8F6118")

## Bottom to top. Each floor: Array of [file, units of width to show].
const FLOORS: Array = [
	[["env_lobby_main_768.png", 768], ["env_emptyfloor_t1_512.png", 384], ["env_stairs_main_384.png", 384]],
	[["env_snackbar_l1p1_768.png", 768], ["env_snackbar_l2p1_768.png", 768]],
	[["env_apartment_l2p1_896.png", 896], ["env_hotel_double_l2p1_384.png", 384], ["env_hotel_single_l1p1_256.png", 256]],
	[["env_office_l1p1_576.png", 576], ["env_office_l2p2_576.png", 576], ["env_office_l3p1_576.png", 384]],
]
const LABELS: Array[String] = ["G", "1", "2", "3"]

var floors_shown: int = 4
## Textures loaded in _ready: a load() inside _draw yields a blank white texture on the first frame.
var _tex: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	for fl in FLOORS:
		for part in fl:
			_tex[ROOM_DIR + String(part[0])] = load(ROOM_DIR + String(part[0]))
	for f in ["env_lift_shaft_256x256.png", "env_lift_door_closed_256x256.png"]:
		_tex[LIFT_DIR + f] = load(LIFT_DIR + f)
	queue_redraw()


func _draw() -> void:
	var n := clampi(floors_shown, 1, FLOORS.size())
	var total_w := FLOOR_W + SHAFT_W + FRAME * 2.0
	var total_h := FLOOR_H * n + FRAME * 2.0 + 60.0   # roof beam and antenna
	var s := minf(size.x / total_w, size.y / total_h)
	var origin := Vector2((size.x - total_w * s) / 2.0, size.y - total_h * s)
	draw_set_transform(origin, 0.0, Vector2(s, s))
	var top := 60.0
	var left := FRAME
	# Interior backdrop, then the floors from the top down.
	draw_rect(Rect2(left, top + FRAME, FLOOR_W + SHAFT_W, FLOOR_H * n), Color("#2B2F45"))
	for fi in n:
		var y := top + FRAME + FLOOR_H * (n - 1 - fi)
		var x := left
		for part in FLOORS[fi]:
			var tex := _tex.get(ROOM_DIR + String(part[0])) as Texture2D
			var w := float(part[1])
			if tex != null:
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(0, 0, minf(w, tex.get_width()), FLOOR_H)
				draw_texture_rect(at, Rect2(x, y, w, FLOOR_H), false)
			x += w
		var shaft := _tex.get(LIFT_DIR + "env_lift_shaft_256x256.png") as Texture2D
		if shaft != null:
			draw_texture_rect(shaft, Rect2(left + FLOOR_W, y, SHAFT_W, FLOOR_H), false)
		var door := _tex.get(LIFT_DIR + "env_lift_door_closed_256x256.png") as Texture2D
		if door != null:
			draw_texture_rect(door, Rect2(left + FLOOR_W, y, SHAFT_W, FLOOR_H), false)
		# Floor beam under the room.
		draw_rect(Rect2(left - 8, y + FLOOR_H - 10, FLOOR_W + SHAFT_W + 16, 22), GOLD)
		draw_rect(Rect2(left - 8, y + FLOOR_H - 10, FLOOR_W + SHAFT_W + 16, 7), GOLD_HI)
		_badge(Vector2(left + FLOOR_W + SHAFT_W / 2.0, y + 26.0), LABELS[fi])
	# Side columns, roof beam, antenna.
	var h := FLOOR_H * n + FRAME
	draw_rect(Rect2(0, top, FRAME, h + 12), GOLD)
	draw_rect(Rect2(0, top, 7, h + 12), GOLD_HI)
	draw_rect(Rect2(total_w - FRAME, top, FRAME, h + 12), GOLD)
	draw_rect(Rect2(0, top - 4, total_w, FRAME + 4), GOLD)
	draw_rect(Rect2(0, top - 4, total_w, 9), GOLD_HI)
	draw_rect(Rect2(-20, top - 24, total_w + 40, 20), GOLD_DEEP)
	draw_rect(Rect2(-20, top - 24, total_w + 40, 8), GOLD)
	draw_line(Vector2(total_w / 2.0, top - 24), Vector2(total_w / 2.0, 12), GOLD_DEEP, 8.0)
	draw_circle(Vector2(total_w / 2.0, 12), 14.0, GOLD_HI)
	# Foundation slab.
	draw_rect(Rect2(-30, top + h + 10, total_w + 60, 26), Color("#C5733C"))
	draw_rect(Rect2(-30, top + h + 10, total_w + 60, 8), Color("#F2E4C6"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _badge(c: Vector2, text: String) -> void:
	draw_circle(c, 30.0, Color("#241C14"))
	draw_arc(c, 28.0, 0.0, TAU, 32, GOLD_HI, 5.0, true)
	var font := ThemeBuilder.display_font(700)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	draw_string(font, c + Vector2(-tw / 2.0, 13.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color("#F8E7B8"))
