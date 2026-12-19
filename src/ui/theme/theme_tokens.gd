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
## Finance graph: net below zero. Darker orange than the old #B8620E so it holds 4.5:1 on CREAM.
const GRAPH_NEG := Color("#9A520A")
## Failure message on a charcoal window (6.6:1 on CHARCOAL_LO, 5.1:1 on CHARCOAL).
const MSG_BAD_ON_CHARCOAL := Color("#F5A29D")
## Lift view: car load fill bar (4.4:1 on the car interior) and the yellow / orange wait levels.
const LIFT_CAR_FILL := Color("#4C8DB5")
const LEVEL_YELLOW := Color("#E8D44D")
const LEVEL_ORANGE := Color("#E8893A")
## Light link text on the menu backdrop and its hover colour.
const LINK_TEXT := Color("#F3EBDD")
const LINK_HOVER := Color("#FFF1B8")

## Main menu backdrop (neutral charcoal and brass, ui-glossy3d-alignment.md): sky gradient, clouds,
## skyline, trees and street. Calm on purpose; the lit windows are the only brass accents.
const MENU_SKY_TOP := CHARCOAL_LO
const MENU_SKY_MID := CHARCOAL
const MENU_SKY_LOW := Color("#6A6050")  ## warm horizon haze (desaturated brass)
const MENU_CLOUD := Color("#586070")
const MENU_CLOUD_SHADE := CHARCOAL_HI
const MENU_BUILDINGS: Array[Color] = [Color("#343A47"), Color("#3E4552"), Color("#464D5B"), Color("#2F3541"), Color("#3B4250")]
const MENU_WINDOW_LIT := BRASS
const MENU_TREE_TRUNK := BRASS_LO
const MENU_TREE_DARK := Color("#2F5A44")  ## jewel green, darkened
const MENU_TREE_LIGHT := Color("#3A6E52")
const MENU_PAVEMENT := Color("#5A5F6A")
const MENU_PAVEMENT_EDGE := Color("#757A82")
const MENU_ROAD := CHARCOAL_LO
const MENU_ROAD_DASH := BRASS_LO
const MENU_ROAD_FAR := Color("#262A33")  ## foreground gradient start
const MENU_ROAD_NEAR := Color("#1C1F27")  ## foreground gradient end (near-black charcoal, not pure black)

## Panel elevation shared by the report window, toast and Attention dock: brass rim width, drop shadow
## size and the 1 px inner sheen line along the top edge (BRASS_HI at SHEEN_ALPHA).
const ELEVATION_RIM_W := 3
const ELEVATION_SHADOW := 10
const SHEEN_ALPHA := 0.35
## Attention rows sit on CHARCOAL_LO plates: severity jewels (shape plus colour), 3:1 or better on the plate.
const SEVERITY_URGENT := ALERT_RED
const SEVERITY_WARNING := SIGNAL_AMBER
const SEVERITY_INFO := JEWEL_TEAL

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


## Jewel colour for a problem-feed severity (3 urgent, 2 warning, else info).
static func severity_color(severity: int) -> Color:
	if severity >= 3:
		return SEVERITY_URGENT
	if severity == 2:
		return SEVERITY_WARNING
	return SEVERITY_INFO
