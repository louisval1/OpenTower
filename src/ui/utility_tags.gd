class_name UtilityTags
extends RefCounted
## Pure mapping from a room's utility state to its map tag and inspector row (design/utilities/04-ux.md s3.2,
## s3.3, s9). Every state carries a glyph, a hatch pattern and a short label, so colour is never the only cue.
## The drawing lives in LinesOverlay; this class has no nodes and reads text through TranslationServer.

enum Kind { SERVED, UNCONNECTED, SHED, DEAD }

const GLYPH_TICK := "tick"
const GLYPH_PLUG_CROSS := "plug_cross"
const GLYPH_TRIANGLE := "triangle"
const GLYPH_SLASH := "slash"

const PATTERN_NONE := "none"
const PATTERN_HATCH_FWD := "hatch_fwd"
const PATTERN_HATCH_BACK := "hatch_back"
const PATTERN_HATCH_DENSE := "hatch_dense"

const COLOR_SERVED := Color("#4FA66A")
const COLOR_UNCONNECTED := Color("#D8453C")
const COLOR_SHED := Color("#E69F00")
const COLOR_DEAD := Color("#8C909A")


static func _t(key: String) -> String:
	return TranslationServer.translate(key)


## Tags show only when the utilities rules are enforced or a utility overlay (the Lines tool) is armed, so a
## tower with enforce off looks unchanged.
static func should_show(enforce: bool, overlay_on: bool) -> bool:
	return enforce or overlay_on


## Kind of tag for a UtilityService state constant.
static func kind_of(state: int) -> Kind:
	match state:
		UtilityService.OK, UtilityService.STRAINED:
			return Kind.SERVED
		UtilityService.SHED:
			return Kind.SHED
		UtilityService.DEAD, UtilityService.FAULT:
			return Kind.DEAD
		_:
			return Kind.UNCONNECTED


## Map tag for `state` of `utility`: {kind, glyph, pattern, color, label}. The served tag has no label text on
## the map (the tick alone), so `label` is "" there; `a11y` is the full phrase for screen readers and tooltips.
static func tag(state: int, utility: String) -> Dictionary:
	var k: Kind = kind_of(state)
	match k:
		Kind.SERVED:
			return {"kind": k, "glyph": GLYPH_TICK, "pattern": PATTERN_NONE, "color": COLOR_SERVED,
					"label": "", "a11y": _t("util.tag.served")}
		Kind.SHED:
			var shed_lbl: String = _t("util.tag.shed.%s" % utility)
			return {"kind": k, "glyph": GLYPH_TRIANGLE, "pattern": PATTERN_HATCH_BACK, "color": COLOR_SHED,
					"label": shed_lbl, "a11y": shed_lbl}
		Kind.DEAD:
			return {"kind": k, "glyph": GLYPH_SLASH, "pattern": PATTERN_HATCH_DENSE, "color": COLOR_DEAD,
					"label": _t("util.tag.dead"), "a11y": _t("util.tag.dead")}
	var lbl: String = _t("util.tag.none.%s" % utility)
	return {"kind": k, "glyph": GLYPH_PLUG_CROSS, "pattern": PATTERN_HATCH_FWD, "color": COLOR_UNCONNECTED,
			"label": lbl, "a11y": lbl}


## Inspector row for a room that draws `utility`: {id, label, value}.
static func room_row(state: int, utility: String) -> Dictionary:
	var value: String
	match kind_of(state):
		Kind.SERVED:
			value = _t("util.row.connected")
		Kind.SHED:
			value = _t("util.row.overloaded.%s" % utility)
		Kind.DEAD:
			value = _t("util.row.line_cut")
		_:
			value = _t("util.row.not_connected")
	return {"id": utility, "label": _t("util.row.%s" % utility), "value": value}


## Plant inspector text, e.g. "Power Station: 214 of 400".
static func plant_text(plant_name: String, load_pts: int, capacity: int) -> String:
	return _t("util.plant.load") % [plant_name, load_pts, capacity]


## Hatch segments (pairs of points) across `rect`, 45 degrees, `spacing` apart. `back` mirrors the slant.
## Used for the hatched outline; the segments are clipped to the rect.
static func hatch_segments(rect: Rect2, spacing: float, back: bool = false) -> PackedVector2Array:
	var out := PackedVector2Array()
	if spacing <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return out
	var w: float = rect.size.x
	var h: float = rect.size.y
	var o: Vector2 = rect.position
	var k: float = 0.0
	while k < w + h:
		# Line x + y = k in local coords (slants "/" in screen space since y grows down), clipped to the rect.
		var x0: float = clampf(k - h, 0.0, w)
		var y0: float = k - x0
		var x1: float = clampf(k, 0.0, w)
		var y1: float = k - x1
		var a := Vector2(x0, y0)
		var b := Vector2(x1, y1)
		if back:
			a.x = w - a.x
			b.x = w - b.x
		out.append(o + a)
		out.append(o + b)
		k += spacing
	return out


## Spacing in px for a pattern (denser for DEAD), 0 for none.
static func spacing_of(pattern: String) -> float:
	match pattern:
		PATTERN_HATCH_FWD, PATTERN_HATCH_BACK:
			return 10.0
		PATTERN_HATCH_DENSE:
			return 6.0
	return 0.0
