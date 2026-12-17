// Author: technical-artist. Purpose: vertical sky gradient for the day/night backdrop
// (design/quick-specs/day-night-lighting.md sections 3 and 4).
// Target: Godot 4.8 gl_compatibility (web). Budget: 1 draw, 0 texture reads, 0 screen reads,
// no branching, 2 mix operands. Variants: none. Apply to one full-rect ColorRect on a CanvasLayer.
shader_type canvas_item;

group_uniforms sky;
/** Colour at the top of the screen. */
uniform vec4 sky_top : source_color = vec4(0.498, 0.714, 0.902, 1.0);
/** Colour at and below the horizon line. */
uniform vec4 sky_horizon : source_color = vec4(0.612, 0.788, 0.910, 1.0);
/** Horizon height as a fraction of the rect height, from the top (spec: about 0.68). */
uniform float horizon_y : hint_range(0.05, 1.0) = 0.68;

void fragment() {
	// Clamp keeps everything below the horizon at the horizon colour.
	float t = clamp(UV.y / horizon_y, 0.0, 1.0);
	COLOR = vec4(mix(sky_top.rgb, sky_horizon.rgb, t), 1.0);
}
