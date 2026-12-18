class_name GlowBloom
extends RefCounted
## Pure helpers that turn a glow mask Image into a small, soft BLOOM image (gl_compatibility friendly:
## no post-process pass). Built once per mask on the CPU at load, drawn stretched with linear filtering
## under additive blend so lamp pools and window light bleed onto nearby walls and floor.

## Defaults, overridden by the `bloom` block of assets/data/day_night.json.
const DEFAULT_CONFIG := {"strength": 0.5, "scale": 1.08, "blur_passes": 3, "divisor": 4, "radius": 2, "gain": 1.6, "night_floor": 0.35, "ref_luma": 0.05, "min_norm": 0.35, "night_gain": 4.0, "night_alpha": 1.0}


## Merges the `bloom` dictionary from day_night.json over DEFAULT_CONFIG.
static func config_from(data: Dictionary) -> Dictionary:
	var cfg: Dictionary = DEFAULT_CONFIG.duplicate()
	var b: Variant = data.get("bloom", {})
	if b is Dictionary:
		for k: String in cfg:
			if (b as Dictionary).has(k):
				cfg[k] = (b as Dictionary)[k]
	return cfg


## Halo alpha for a room: `level` (0..1 lit level) x strength, scaled by darkness so it is subtle at
## dusk (`night_floor` of full at darkness 0) and full at deep night. Example: halo_alpha(1, 1, 0.5, 0.35) = 0.175.
static func halo_alpha(level: float, darkness: float, strength: float, night_floor: float) -> float:
	return level * strength * lerpf(night_floor, 1.0, clampf(darkness, 0.0, 1.0))


## Separable box blur of one channel (w*h floats), `radius` px each side, edges clamped.
static func box_blur(ch: PackedFloat32Array, w: int, h: int, radius: int) -> PackedFloat32Array:
	if radius <= 0 or w <= 0 or h <= 0:
		return ch
	var tmp := PackedFloat32Array()
	tmp.resize(w * h)
	var inv: float = 1.0 / float(2 * radius + 1)
	for y in h:
		var row: int = y * w
		var acc: float = 0.0
		for k in range(-radius, radius + 1):
			acc += ch[row + clampi(k, 0, w - 1)]
		for x in w:
			tmp[row + x] = acc * inv
			acc += ch[row + mini(x + radius + 1, w - 1)] - ch[row + maxi(x - radius, 0)]
	var out := PackedFloat32Array()
	out.resize(w * h)
	for x in w:
		var acc2: float = 0.0
		for k in range(-radius, radius + 1):
			acc2 += tmp[clampi(k, 0, h - 1) * w + x]
		for y in h:
			out[y * w + x] = acc2 * inv
			acc2 += tmp[mini(y + radius + 1, h - 1) * w + x] - tmp[maxi(y - radius, 0) * w + x]
	return out


## Bloom image: bilinear downscale by `divisor`, premultiply alpha, black `pad` px border (room for the halo
## to bleed outside the mask rect), `passes` box blurs of `radius`, then `gain` (clamped). Opaque RGBA8.
static func build(src: Image, divisor: int, passes: int, radius: int, pad: int, gain: float) -> Image:
	var img: Image = src.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var sw: int = maxi(1, img.get_width() / maxi(1, divisor))
	var sh: int = maxi(1, img.get_height() / maxi(1, divisor))
	img.resize(sw, sh, Image.INTERPOLATE_BILINEAR)
	var w: int = sw + 2 * pad
	var h: int = sh + 2 * pad
	var chans: Array[PackedFloat32Array] = []
	for c in 3:
		var a := PackedFloat32Array()
		a.resize(w * h)
		chans.append(a)
	var data: PackedByteArray = img.get_data()
	for y in sh:
		for x in sw:
			var i: int = (y * sw + x) * 4
			var al: float = float(data[i + 3]) / 255.0 / 255.0
			var o: int = (y + pad) * w + x + pad
			chans[0][o] = float(data[i]) * al
			chans[1][o] = float(data[i + 1]) * al
			chans[2][o] = float(data[i + 2]) * al
	for c in 3:
		for p in passes:
			chans[c] = box_blur(chans[c], w, h, radius)
	var out := PackedByteArray()
	out.resize(w * h * 4)
	for i in w * h:
		out[i * 4] = clampi(roundi(chans[0][i] * gain * 255.0), 0, 255)
		out[i * 4 + 1] = clampi(roundi(chans[1][i] * gain * 255.0), 0, 255)
		out[i * 4 + 2] = clampi(roundi(chans[2][i] * gain * 255.0), 0, 255)
		out[i * 4 + 3] = 255
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)


## Padding (small-image px) used for room blooms: the blur reach.
static func pad_for(passes: int, radius: int) -> int:
	return passes * radius


## Mean Rec.709 luminance (0..1) of a mask image, alpha-weighted. Used to normalise bloom strength.
static func mean_luminance(src: Image) -> float:
	var img: Image = src.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(maxi(1, img.get_width() / 8), maxi(1, img.get_height() / 8), Image.INTERPOLATE_BILINEAR)
	var d: PackedByteArray = img.get_data()
	var n: int = d.size() / 4
	if n == 0:
		return 0.0
	var acc: float = 0.0
	for i in n:
		acc += (0.2126 * d[i * 4] + 0.7152 * d[i * 4 + 1] + 0.0722 * d[i * 4 + 2]) * d[i * 4 + 3]
	return acc / (255.0 * 255.0 * float(n))


## Bloom strength factor: 1 for masks at or under `ref_luma`, else ref/mean, never below `min_norm`.
## Example: norm_factor(0.4, 0.2, 0.35) = 0.5.
static func norm_factor(mean: float, ref_luma: float, min_norm: float) -> float:
	if mean <= ref_luma or mean <= 0.0:
		return 1.0
	return clampf(ref_luma / mean, min_norm, 1.0)
