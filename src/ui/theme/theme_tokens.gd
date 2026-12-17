class_name ThemeTokens
extends RefCounted
## Design tokens from design/ui/ui-glossy3d-alignment.md (palette section). Pure constants and
## small colour helpers, so screens and tests share one source of truth.

const CHARCOAL_HI := Color("#4A5262")
const CHARCOAL := Color("#3B4250")
const CHARCOAL_LO := Color("#2B303B")
const BRASS_HI := Color("#E3C56F")
const BRASS := Color("#C9A24A")
const BRASS_LO := Color("#7A5F22")
const CREAM := Color("#F4EFE6")
const CREAM_SHADE := Color("#DDD2BC")
const INK := Color("#2E2A24")
const TEXT_ON_CHARCOAL := Color("#F4EFE6")
const JEWEL_TEAL := Color("#2FA7A0")
const JEWEL_GREEN := Color("#3F9E6B")
const JEWEL_BURGUNDY := Color("#7A2E3A")
const JEWEL_NAVY := Color("#2F4A7A")
const SIGNAL_AMBER := Color("#F2B33D")
const ALERT_RED := Color("#D9534F")

## Minimum contrast ratio for normal text (WCAG AA).
const MIN_TEXT_CONTRAST := 4.5


## WCAG relative luminance of an sRGB colour.
static func luminance(c: Color) -> float:
	var ch := [c.r, c.g, c.b]
	for i in 3:
		var v: float = ch[i]
		ch[i] = v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2]


## WCAG contrast ratio (1..21) between two colours, order independent.
static func contrast(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
