class_name SkyBackdrop
extends CanvasLayer
## Sky behind the tower: gradient shader rect plus optional stars, sun, moon and skyline layers.
##
## Implements design/quick-specs/day-night-lighting.md sections 1 and 4. Sits on CanvasLayer -10 so
## it ignores camera zoom. The gradient needs no art. Every other piece is drawn only when its texture
## exists under assets/sprites/glossy/sky/ (AR-011 names); a missing file is a silent no-op, so the
## backdrop works before Codex delivers art. Presentation only: the colours come from DayNight.

const SKY_DIR := "res://assets/sprites/glossy/sky/"
const SHADER_PATH := "res://assets/shaders/canvas_env_sky_gradient.gdshader"
const TEX_STARS_A := "env_stars_a_1024x512.png"
const TEX_STARS_B := "env_stars_b_1024x512.png"
const TEX_SUN := "env_sun_disc_128.png"
const TEX_SUN_GLOW := "env_sun_glow_512.png"
const TEX_MOON := "env_moon_disc_128.png"
const TEX_MOON_HALO := "env_moon_halo_256.png"
const TEX_FAR := "env_skyline_far_1024x192.png"
const TEX_NEAR := "env_skyline_near_1024x256.png"
const TEX_FAR_LIT_A := "env_skyline_far_litA_1024x192.png"
const TEX_FAR_LIT_B := "env_skyline_far_litB_1024x192.png"
const TEX_NEAR_LIT_A := "env_skyline_near_litA_1024x256.png"
const TEX_NEAR_LIT_B := "env_skyline_near_litB_1024x256.png"
const BODY_OFFSET_LIMIT := 0.25  ## max parallax shift of sun/moon, fraction of viewport height


## Node2D that forwards `_draw` to a callable (keeps the drawing code in this class).
class Painter extends Node2D:
	var draw_fn: Callable

	func _draw() -> void:
		if draw_fn.is_valid():
			draw_fn.call(self)


var _dn: DayNight
var _camera: Camera2D
var _sample: DayNight.Sample
var _minute: float = 0.0
var _textures: Dictionary = {}
var _rect: ColorRect
var _material: ShaderMaterial
var _normal: Painter
var _additive: Painter


## Builds the nodes. `camera` (may be null) drives skyline scroll and the sun/moon parallax.
func setup(day_night: DayNight, camera: Camera2D) -> void:
	_dn = day_night
	_camera = camera
	layer = -10
	_rect = ColorRect.new()
	_rect.name = "SkyGradient"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(SHADER_PATH):
		_material = ShaderMaterial.new()
		_material.shader = load(SHADER_PATH) as Shader
		_material.set_shader_parameter("horizon_y", _dn.horizon_y())
		_rect.material = _material
	add_child(_rect)
	_normal = Painter.new()
	_normal.name = "SkyPieces"
	_normal.draw_fn = _draw_normal
	add_child(_normal)
	_additive = Painter.new()
	_additive.name = "SkyGlow"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_additive.material = add
	_additive.draw_fn = _draw_additive
	add_child(_additive)
	if _camera is CameraRig:
		(_camera as CameraRig).moved.connect(_redraw)


## Applies a sample: gradient uniforms now, painted pieces on the next draw. Call on quantised steps.
func apply(sample: DayNight.Sample, minute: float) -> void:
	_sample = sample
	_minute = minute
	if _material != null:
		_material.set_shader_parameter("sky_top", sample.sky_top)
		_material.set_shader_parameter("sky_horizon", sample.sky_horizon)
	else:
		_rect.color = sample.sky_horizon  # shader missing: flat horizon colour
	_redraw()


func _redraw() -> void:
	if _normal != null:
		_normal.queue_redraw()
		_additive.queue_redraw()


## Loads a sky texture once; null when the file does not exist.
func _tex(file: String) -> Texture2D:
	if not _textures.has(file):
		var path := SKY_DIR + file
		_textures[file] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[file]


func _vp() -> Vector2:
	return get_viewport().get_visible_rect().size


func _zoom() -> float:
	return _camera.zoom.x if _camera != null else 1.0


## Skyline and stars scale by a fixed fraction of the camera zoom (spec: zoom 3 must not blow up softness).
func _art_scale() -> float:
	return lerpf(1.0, _zoom(), _dn.zoom_factor())


## Screen y of world y = 0 (street level).
func _ground_y() -> float:
	var cam_y := _camera.position.y if _camera != null else 0.0
	return _vp().y * 0.5 - cam_y * _zoom()


## Vertical parallax of sun and moon: they sink 5% as fast as the world when the camera climbs.
func _body_offset() -> float:
	var cam_y := _camera.position.y if _camera != null else 0.0
	var off := -cam_y * _zoom() * _dn.body_parallax()
	var lim := _vp().y * BODY_OFFSET_LIMIT
	return clampf(off, -lim, lim)


func _draw_normal(p: Node2D) -> void:
	if _sample == null:
		return
	var vp := _vp()
	var s := _art_scale()
	# Stars: two tiled sets that trade brightness.
	if _sample.star_alpha > 0.01:
		var w := _dn.star_weights(_minute)
		var horizon_h := vp.y * _dn.horizon_y()
		p.draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		var area := Rect2(0.0, 0.0, vp.x / s, horizon_h / s)
		var a := _tex(TEX_STARS_A)
		if a != null:
			p.draw_texture_rect(a, area, true, Color(1, 1, 1, _sample.star_alpha * w.x))
		var b := _tex(TEX_STARS_B)
		if b != null:
			p.draw_texture_rect(b, area, true, Color(1, 1, 1, _sample.star_alpha * w.y))
		p.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_body(p, _sample.sun_up, _sample.sun_pos, TEX_SUN, 1.0)
	_draw_body(p, _sample.moon_up, _sample.moon_pos, TEX_MOON, 1.0)
	_draw_strip(p, TEX_FAR, "far", _dn.skyline_color("far", _sample.darkness))
	_draw_strip(p, TEX_NEAR, "near", _dn.skyline_color("near", _sample.darkness))


func _draw_additive(p: Node2D) -> void:
	if _sample == null:
		return
	_draw_body(p, _sample.sun_up, _sample.sun_pos, TEX_SUN_GLOW, _sample.sun_glow_scale)
	_draw_body(p, _sample.moon_up, _sample.moon_pos, TEX_MOON_HALO, _sample.moon_glow_scale)
	var d := _sample.darkness
	var a := _dn.lit_alpha("lit_a", d)
	var b := _dn.lit_alpha("lit_b", d)
	if a > 0.02:
		_draw_strip(p, TEX_FAR_LIT_A, "far", Color(1, 1, 1, a))
		_draw_strip(p, TEX_NEAR_LIT_A, "near", Color(1, 1, 1, a))
	if b > 0.02:
		_draw_strip(p, TEX_FAR_LIT_B, "far", Color(1, 1, 1, b))
		_draw_strip(p, TEX_NEAR_LIT_B, "near", Color(1, 1, 1, b))


## Draws a disc or glow centred on a viewport-fraction position; no-op when down or no texture.
func _draw_body(p: Node2D, up: bool, frac: Vector2, file: String, glow_scale: float) -> void:
	if not up:
		return
	var tex := _tex(file)
	if tex == null:
		return
	var vp := _vp()
	var size := tex.get_size() * _art_scale() * glow_scale
	var center := Vector2(frac.x * vp.x, frac.y * vp.y + _body_offset())
	p.draw_texture_rect(tex, Rect2(center - size * 0.5, size), false)


## Draws a horizontally tiled skyline strip standing on street level, parallax-scrolled.
func _draw_strip(p: Node2D, file: String, layer_id: String, color: Color) -> void:
	var tex := _tex(file)
	if tex == null or color.a <= 0.01:
		return
	var vp := _vp()
	var s := _art_scale()
	var bottom := _ground_y()
	var th := float(tex.get_height())
	if bottom < 0.0 or bottom - th * s > vp.y:
		return  # off screen (climbed high, or camera below street)
	var cam_x := _camera.position.x if _camera != null else 0.0
	var scroll := float(_dn.skyline_layer(layer_id).get("scroll", 0.0))
	var tw := float(tex.get_width())
	var shift := fposmod(-cam_x * scroll * _zoom() / s, tw)
	p.draw_set_transform(Vector2(0.0, bottom), 0.0, Vector2(s, s))
	p.draw_texture_rect(tex, Rect2(shift - tw, -th, vp.x / s + 2.0 * tw, th), true, color)
	p.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
