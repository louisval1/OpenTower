class_name LayoutMetrics
extends RefCounted
## Pure touch layout maths: safe area insets and the non-overlapping rects of bars, card and cluster.
##
## Implements: design/ui/touch-controls-spec.md section 6 (safe areas, landscape and portrait).
## No node access: Hud feeds it measured sizes and applies the returned rects, tests feed it numbers.

const MARGIN: float = 16.0
const BOTTOM_MARGIN: float = 24.0
const GAP: float = 8.0
## Top bar height, desktop (design/ui/topbar-buildbar-redesign.md 2.1); touch uses TOP_BAR_TOUCH.
const TOP_BAR_MIN: float = 48.0
const TOP_BAR_TOUCH: float = 56.0
## Height of the stat plates and buttons inside the top bar.
const TOP_CONTROL_H: float = 36.0
## World-space area the inspect card may never shrink below.
const CARD_MIN_H: float = 96.0


## Physical touch target the spec wants (px on screen).
const TOUCH_TARGET_PX: float = 48.0


## Stretch scale of a canvas_items / expand window: window px per virtual px (the smaller axis wins).
## Unknown (zero) sizes give 1.0.
static func stretch_scale(window_size: Vector2, virtual_size: Vector2) -> float:
	if window_size.x <= 0.0 or window_size.y <= 0.0 or virtual_size.x <= 0.0 or virtual_size.y <= 0.0:
		return 1.0
	return minf(window_size.x / virtual_size.x, window_size.y / virtual_size.y)


## Narrowest and widest virtual width the Auto UI scale aims for on the web (CSS px of the device).
const AUTO_MIN_W: float = 960.0
const AUTO_MAX_W: float = 1280.0


## Auto content_scale_factor for a web canvas. The canvas backing store is in physical px
## (CSS px * devicePixelRatio) and the canvas_items stretch already scales the 1280 px base layout to it,
## so multiplying by the device pixel ratio again (the desktop Auto rule) renders the HUD dpr times too
## large. Aim instead for about one virtual px per CSS px: virtual width = CSS width clamped to
## [AUTO_MIN_W, AUTO_MAX_W]. `window_px` is the canvas size in physical px; the stretch is width-limited
## for portrait and normal landscape windows. Unknown input gives 1.0.
static func web_auto_factor(window_px: Vector2, dpr: float, base_w: float = 1280.0) -> float:
	if window_px.x <= 0.0 or dpr <= 0.0:
		return 1.0
	var css_w := window_px.x / dpr
	return base_w / clampf(css_w, AUTO_MIN_W, AUTO_MAX_W)


## Physical px a touch target must cover so it is `css_px` CSS px on screen (dpr 1 on desktop).
static func target_px_for(css_px: float, dpr: float) -> float:
	return css_px * maxf(dpr, 1.0)


## Virtual-px minimum size that renders as at least `target_px` on screen under `scale`.
static func min_touch_size(scale: float, target_px: float = TOUCH_TARGET_PX) -> float:
	return target_px / maxf(scale, 0.01)


## Bar rect offsets for a full-width bar: {left, right} offsets from anchors 0 and 1 (right is negative).
static func bar_offsets(insets: Dictionary) -> Dictionary:
	return {"left": float(insets["left"]), "right": -float(insets["right"])}


## Insets {left, top, right, bottom} in px. `screen_safe` is DisplayServer.get_display_safe_area() and
## `screen_size` the screen size; an empty rect or size means unknown. Real insets are only trusted when
## `trust_real` (fullscreen or a mobile/web build), because on a desktop window the rect only excludes
## taskbars. Result is never below the 16 px (24 px bottom) defaults.
static func insets_from(screen_safe: Rect2i, screen_size: Vector2i, trust_real: bool) -> Dictionary:
	var ins := {"left": MARGIN, "top": MARGIN, "right": MARGIN, "bottom": BOTTOM_MARGIN}
	if not trust_real or screen_safe.size.x <= 0 or screen_safe.size.y <= 0 or screen_size.x <= 0 or screen_size.y <= 0:
		return ins
	ins["left"] = maxf(MARGIN, float(screen_safe.position.x))
	ins["top"] = maxf(MARGIN, float(screen_safe.position.y))
	ins["right"] = maxf(MARGIN, float(screen_size.x - screen_safe.end.x))
	ins["bottom"] = maxf(BOTTOM_MARGIN, float(screen_size.y - screen_safe.end.y))
	return ins


## Insets for the running display (fallback 16/24 px when the platform reports nothing).
static func display_insets() -> Dictionary:
	var trust := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN \
			or OS.has_feature("mobile") or OS.has_feature("web")
	return insets_from(DisplayServer.get_display_safe_area(), DisplayServer.screen_get_size(), trust)


## Computes rects. `p` keys (all optional): top_h (bar height), bottom_h (bar height), cluster (Vector2 size),
## card (Vector2 wanted size), left_handed (bool), rail_w (left tool rail width, card never sits there).
## Returns {safe, top_bar, bottom_bar, cluster, card, world}; card is an empty Rect2 when `card` is absent.
## Bars span the safe rect horizontally. Cluster sits just above the bottom bar on its corner side, the card
## on the opposite side of the screen's right edge above the cluster when they share a side, so the three
## never overlap and all lie inside the safe rect.
static func compute(viewport_size: Vector2, insets: Dictionary, p: Dictionary = {}) -> Dictionary:
	var safe := Rect2(Vector2(float(insets["left"]), float(insets["top"])), Vector2.ZERO)
	safe.end = viewport_size - Vector2(float(insets["right"]), float(insets["bottom"]))
	var top_h: float = maxf(float(p.get("top_h", TOP_BAR_MIN)), TOP_BAR_MIN)
	var bottom_h: float = float(p.get("bottom_h", 0.0))
	var left_handed: bool = bool(p.get("left_handed", false))
	var top_bar := Rect2(safe.position, Vector2(safe.size.x, top_h))
	var bottom_bar := Rect2(Vector2(safe.position.x, safe.end.y - bottom_h), Vector2(safe.size.x, bottom_h))
	var free_top := top_bar.end.y + GAP
	var free_bottom := bottom_bar.position.y - GAP
	var out := {"safe": safe, "top_bar": top_bar, "bottom_bar": bottom_bar, "cluster": Rect2(), "card": Rect2()}
	var cs: Vector2 = p.get("cluster", Vector2.ZERO)
	cs.x = minf(cs.x, safe.size.x)
	cs.y = minf(cs.y, maxf(0.0, free_bottom - free_top))
	var cluster_x := safe.position.x if left_handed else safe.end.x - cs.x
	var cluster := Rect2(Vector2(cluster_x, free_bottom - cs.y), cs)
	out["cluster"] = cluster
	# Right-edge docks (floor ruler, minimap): the cluster and card keep left of them, never under them.
	var right_limit := safe.end.x
	var reserved: Array = p.get("reserved", [])
	for rr in reserved:
		var rect: Rect2 = rr
		if rect.size.x > 0.0 and rect.size.y > 0.0 and rect.end.x > safe.end.x - safe.size.x * 0.5:
			right_limit = minf(right_limit, rect.position.x - GAP)
	if not left_handed:
		cluster.position.x = right_limit - cs.x
		out["cluster"] = cluster
	out["reserved"] = reserved
	var want: Vector2 = p.get("card", Vector2.ZERO)
	if want != Vector2.ZERO:
		var rail_w: float = float(p.get("rail_w", 0.0))
		var w := minf(want.x, right_limit - safe.position.x - rail_w - GAP)
		var card_left := right_limit - w
		var limit := free_bottom
		# The cluster owns the right corner unless left-handed; stack the card above it then.
		if not left_handed and cs.y > 0.0:
			limit = cluster.position.y - GAP
		var h := clampf(want.y, 0.0, maxf(0.0, limit - free_top))
		out["card"] = Rect2(Vector2(card_left, free_top), Vector2(w, h))
	out["world"] = Rect2(safe.position.x, free_top, safe.size.x, maxf(0.0, free_bottom - free_top))
	return out


## Virtual widths under this get the compact top bar (phones; spec: touch layout, narrow widths).
const COMPACT_W: float = 600.0
## Top edge of the left tool rail: just below the top bar (never above `RAIL_MIN_TOP`).
const RAIL_MIN_TOP: float = 60.0


## True when the top bar must use its compact form: a virtual width under COMPACT_W, or a touch portrait
## viewport no wider than the Auto UI scale's narrowest virtual width (AUTO_MIN_W), where the full bar overflows.
static func is_compact(vp: Vector2, touch: bool) -> bool:
	if vp.x <= 0.0:
		return false
	return vp.x < COMPACT_W or (touch and vp.y > vp.x and vp.x <= AUTO_MIN_W)


## Y of the left tool rail: GAP below the top bar's bottom edge, at least RAIL_MIN_TOP.
static func rail_top(top_bar_bottom: float) -> float:
	return maxf(RAIL_MIN_TOP, top_bar_bottom + GAP)


## Top bar height for the input mode (touch gets 56 so 48 px hit-boxes fit).
static func top_bar_height(touch: bool) -> float:
	return TOP_BAR_TOUCH if touch else TOP_BAR_MIN


## Funds plate minimum width; the value label never ellipsizes, so the plate also grows with the text.
static func funds_plate_w(compact: bool) -> float:
	return 104.0 if compact else 112.0


## Top of the floor ruler: below the top bar (`top_bar_bottom`), never above `RULER_MIN_TOP`.
const RULER_MIN_TOP: float = 68.0


static func ruler_top(top_bar_bottom: float) -> float:
	return maxf(RULER_MIN_TOP, top_bar_bottom + GAP)


## Attention panel (problem feed dock) size wanted, and the icon form's size.
const ATTENTION_W: float = 320.0
const ATTENTION_H: float = 190.0
const ATTENTION_MIN_W: float = 200.0


## Attention panel rect: below the top bar, right of the tool rail (`rail_w` from the safe left edge), clear
## of every `blocked` rect (cluster, ruler, minimap, ...). Narrows to the room left of blockers that share its
## rows, shortens to stay above blockers underneath; when under ATTENTION_MIN_W wide it collapses to a
## `touch_px` square icon (min 48) at the same corner. Returns {rect: Rect2, collapsed: bool, open_rect: Rect2}.
## `open_rect` is the panel as an overlay ignoring blockers (empty when the viewport itself is too narrow):
## a blocker-forced icon unfolds into it on tap, above the blockers (EventsUi z-order), instead of doing nothing.
static func attention_rect(vp: Vector2, insets: Dictionary, top_bar_bottom: float, rail_w: float,
		blocked: Array, touch_px: float = TOUCH_TARGET_PX) -> Dictionary:
	var x := float(insets["left"]) + rail_w + GAP
	var y := maxf(top_bar_bottom + GAP, RAIL_MIN_TOP)
	var max_right := vp.x - float(insets["right"])
	var max_bottom := vp.y - float(insets["bottom"])
	var h := ATTENTION_H
	var w := minf(ATTENTION_W, max_right - x)
	var open_rect := Rect2()
	if w >= ATTENTION_MIN_W:
		open_rect = Rect2(Vector2(x, y), Vector2(w, maxf(0.0, minf(h, max_bottom - y))))
	for b in blocked:
		var r: Rect2 = b
		if r.size.x <= 0.0 or r.size.y <= 0.0 or r.end.x <= x or r.end.y <= y:
			continue
		if r.position.y < y + h:  # shares rows: keep left of it
			w = minf(w, r.position.x - GAP - x)
	var side := maxf(touch_px, TOUCH_TARGET_PX)
	if w < ATTENTION_MIN_W:
		return {"rect": Rect2(Vector2(x, y), Vector2(side, side)), "collapsed": true, "open_rect": open_rect}
	h = minf(h, max_bottom - y)
	return {"rect": Rect2(Vector2(x, y), Vector2(w, h)), "collapsed": false, "open_rect": Rect2()}


## Build strip (category tabs only) height, desktop and touch (design/ui/topbar-buildbar-redesign.md 3.1).
const STRIP_H: float = 56.0


## Build strip height: STRIP_H on desktop; in touch mode tall enough for a `touch_px` tab plus 8 px padding. Pure.
static func strip_height(touch_px: float, touch: bool) -> float:
	return maxf(STRIP_H, touch_px + 8.0) if touch else STRIP_H


## Compact top bar collapse level. `row_widths[i]` is the row's minimum width with collapse level i applied
## (0 = nothing dropped; levels drop tier bar, tier plate, population, long date, in that order). Returns the
## first level whose width fits `avail`, else the last level. Pure.
static func collapse_level(avail: float, row_widths: Array) -> int:
	for i in row_widths.size():
		if float(row_widths[i]) <= avail:
			return i
	return maxi(row_widths.size() - 1, 0)
## Strip plus tray never exceed this share of the viewport height (spec 3.2).
const TRAY_CAP: float = 0.30


## Height of the build tray: `natural` (its content), capped so strip plus tray stay within `cap` (30%) of
## the viewport height `vp_h`, and never below `floor_h` (the card row) or 0. Pure.
static func tray_height(vp_h: float, strip_h: float, natural: float, floor_h: float = 0.0, cap: float = TRAY_CAP) -> float:
	var room := cap * vp_h - strip_h
	return maxf(maxf(minf(natural, room), floor_h), 0.0)
