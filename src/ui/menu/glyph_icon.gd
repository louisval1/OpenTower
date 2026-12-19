class_name GlyphIcon
extends Control
## Code-drawn interim menu icon: a dark disc with a gold ring and a simple glyph.
## Draws the Glossy icon via UiIcons; falls back to the drawn glyph when the file is missing.

var glyph: String = "play"
var tint: Color = Color("#F6C860")
var disc: Color = Color("#2A2018")


func _init(kind: String = "play") -> void:
	glyph = kind
	custom_minimum_size = Vector2(34, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	# Glossy icon (AR-030) carries its own brass disc; the code-drawn glyph below is the fallback.
	var tex := UiIcons.texture(glyph, minf(size.x, size.y))
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
		return
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 1.0
	draw_circle(c, r, disc)
	draw_arc(c, r - 1.0, 0.0, TAU, 40, tint, 2.5, true)
	var u := r * 0.5
	match glyph:
		"play":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.5, -u), c + Vector2(-u * 0.5, u), c + Vector2(u, 0)]), tint)
		"tower":
			draw_rect(Rect2(c + Vector2(-u * 0.8, -u), Vector2(u * 1.6, u * 2.0)), tint)
			for i in 3:
				draw_rect(Rect2(c + Vector2(-u * 0.4, -u * 0.7 + i * u * 0.6), Vector2(u * 0.8, u * 0.3)), disc)
		"folder":
			draw_rect(Rect2(c + Vector2(-u, -u * 0.6), Vector2(u * 2.0, u * 1.5)), tint)
			draw_rect(Rect2(c + Vector2(-u, -u * 0.95), Vector2(u * 0.9, u * 0.5)), tint)
		"sliders":
			for i in 3:
				var y := -u * 0.7 + i * u * 0.7
				draw_line(c + Vector2(-u, y), c + Vector2(u, y), tint, 2.0)
				draw_circle(c + Vector2(-u * 0.4 + i * u * 0.5, y), u * 0.25, tint)
		"book":
			draw_rect(Rect2(c + Vector2(-u, -u * 0.8), Vector2(u * 0.95, u * 1.6)), tint)
			draw_rect(Rect2(c + Vector2(u * 0.05, -u * 0.8), Vector2(u * 0.95, u * 1.6)), tint)
			draw_line(c + Vector2(0, -u * 0.8), c + Vector2(0, u * 0.8), disc, 1.5)
		"exit":
			draw_rect(Rect2(c + Vector2(-u, -u), Vector2(u * 0.9, u * 2.0)), tint, false, 2.0)
			draw_line(c + Vector2(-u * 0.2, 0), c + Vector2(u, 0), tint, 2.5)
			draw_colored_polygon(PackedVector2Array([c + Vector2(u * 0.4, -u * 0.5), c + Vector2(u * 1.1, 0), c + Vector2(u * 0.4, u * 0.5)]), tint)
