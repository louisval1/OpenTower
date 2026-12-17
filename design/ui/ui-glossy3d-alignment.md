# UI Alignment to "Glossy 3D-Rendered": Neutral Panel Look v0.2

Status: DECIDED by Tsuda (2026-12-17): the **neutral** look is the single UI direction. Charcoal and brass panels, cream plates, small jewel accents, glossy filled icons with brass rims. The art bible (`design/art-bible.md`) wins on world rules; this doc covers chrome only. Supersedes `ui-visual-direction.md`, `world-art-direction.md`, `premium-look-brief.md`. Hexes marked (AB) come from the art bible; the rest are UI-only and should be eyedropper-checked in-engine before tokens freeze.

## 1. Principle
The world carries the colour (props, accents, lit rooms). The chrome stays calm so it never competes: dark charcoal frames the cutaway, brass gives it a finished edge, cream holds dense text, and colour appears only as small jewel accents with a meaning. No frosted glass, no saturated panel fills, no `backdrop-filter`. Keep: layout, minimal default HUD, tabular numerals, 1px discipline, elevation stacks.

## 2. Palette tokens (reconciled with the art bible)
| Token | Hex | Use / source |
|---|---|---|
| charcoal-hi / charcoal / charcoal-lo | `#4A5262` / `#3B4250` (AB slab) / `#2B303B` (AB slab cut) | panel body gradient, top to bottom |
| brass-hi / brass / brass-lo | `#E3C56F` / `#C9A24A` (AB lobby brass) / `#7A5F22` | rims, rails, primary action |
| cream / cream-shade | `#F4EFE6` (AB skirting) / `#DDD2BC` (AB lobby wainscot) | plates, content wells, toast body |
| ink | `#2E2A24` | text on cream; never pure black |
| text-on-charcoal | `#F4EFE6` | headers, numbers, labels |
| jewel-teal | `#2FA7A0` (AB office accent) | info, neutral status |
| jewel-green | `#3F9E6B` | success, income |
| jewel-burgundy | `#7A2E3A` (AB lobby) | secondary category mark |
| jewel-navy | `#2F4A7A` (AB office chairs) | category mark |
| signal-amber | `#F2B33D` (AB reserved) | selection only, plus warning glyph fill |
| alert-red | `#D9534F` (AB reserved) | problems and destructive only |

Reconciliation: the art bible reserves amber for selection and red for problems, so both keep exactly those jobs in the UI. Retired from v0.1: lacquer-blue/red/green panel fills, `#FF4A2E`, `#FFC93C`, `#3FBF7F`, `#343A47` stage, warm-brown ink `#3A2418`. Screen background behind panels is charcoal-lo. Jewel accents are never panel fills: they live on badges, gem tags, top-edge category stripes (max 4px) and icon discs. Gold rule: brass only on rims, primary action, display numbers and the selected state.

## 3. Panel recipe: "charcoal and brass"
```
background:
  linear-gradient(180deg, rgba(255,255,255,.14) 0, rgba(255,255,255,0) 34%) top/100% 100% no-repeat, /* soft sheen */
  linear-gradient(180deg, #4A5262 0%, #3B4250 45%, #2B303B 100%);
border: 2px solid; border-image via padding-box/border-box stack: linear-gradient(180deg,#E3C56F,#C9A24A 50%,#7A5F22)
box-shadow:
  inset 0 1px 0 #F2DE9C,               /* brass lip highlight */
  inset 0 0 0 1px rgba(20,14,4,.6),    /* keyline under brass */
  inset 0 -12px 18px -10px rgba(0,0,0,.45),
  0 2px 0 #4A3A12, 0 8px 14px rgba(0,0,0,.40);
```
- Radius 10-12px, kept via the two stacked backgrounds. One 2-3px specular strip (`::before`, 80% width, top only, white 45% peak). Max one soft light-pool per panel.
- Content wells (lists, stats, info bodies) are **cream plates**: `#F4EFE6` to `#DDD2BC`, `inset 0 2px 4px rgba(60,40,10,.25)`, ink text. Light-on-charcoal for headers, numbers and buttons.
- Top bar: wide charcoal bar with a continuous brass rail on its bottom edge. Tool column: same material, shorter. Floor ruler: brass rail with engraved ticks. Optional brass corner caps on large panels only.

## 4. Buttons, tabs, cards
All raised elements: charcoal or brass gradient, brass rim, hard lip shadow (`0 3px 0 var(--lip)`).
| Element / state | Look |
|---|---|
| Primary | brass gradient `#E3C56F` to `#C9A24A` to `#A98433`, ink text, specular strip, lip `#7A5F22` |
| Secondary | panel recipe at button scale, 1.5px brass rim, cream text |
| Destructive | secondary with an alert-red badge/glyph, not a red fill; label always spells the action |
| Hover | lift 1px, sheen +10%, lip 4px |
| Pressed | down 2px, lip 1px, inner shadow, sheen off |
| Focus | 2px cream ring plus 2px brass outer ring (visible on every surface) |
| Tabs | inactive: charcoal-lo, no rim, text 70%. Active: fuses with the tray below, brass rim open at the bottom, brass underline cap, brighter sheen |
| Build cards | charcoal top with the icon, cream nameplate bottom third (name and price in ink); category jewel is a 4px top stripe plus a shape glyph. Price chip: recessed dark pill, brass text |
| Selected card | brass rim thickens to 3px, amber outer ring (per art bible), "PLACING" brass tag |

## 5. Icons: glossy filled, brass-rimmed
Build-bar icons follow art bible section 10: 64px, glossy miniature of the room's story prop on a rounded tile, one specular, soft shadow lower right, clear at 32px. Tile colour is the room family hue at S 40%, so cards match the world for free. Utility icons (20-24px): solid filled glyph in a brass gradient with a 1px `#4A3A12` outline and top highlight, seated in a round charcoal disc with a brass rim. Fallback if scope-tight: current line glyphs filled solid brass on charcoal discs, flagged interim.

## 6. State cues: never colour alone
Every state carries colour AND at least one of shape, glyph, text, or pattern. No colour-only gem dots: every jewel is a distinct shape.
| State | Colour | Required non-colour cue |
|---|---|---|
| Selected | amber ring | thick 3px rim, "PLACING" or check tag, slight lift |
| Locked | desaturated, bronze rim `#6E5A3A` | padlock badge, one-line reason text ("Tier III"), 8% diagonal hatch, no sheen |
| Unaffordable | price chip red fill | warning triangle glyph in chip, "short $X" text; card stays lit |
| Blocked placement | red rim | prohibition badge and reason line |
| Success / income | green jewel | check glyph, "+" prefix on numbers |
| Info | teal jewel | "i" glyph |
| Warning | amber badge | triangle glyph |
| Alert | red badge | octagon or "!" glyph, pulsing rim for 2s (static under reduced motion) |
Jewel shapes: circle = info, diamond = category/neutral, triangle = warning, octagon = alert, check-circle = success. Body text on any disabled state stays at 4.5:1 or better. Acceptance includes a grayscale and colour-blind (deuteran, protan) pass over all states.

## 7. Type and toasts
- Display: warm rounded serif or soft slab for tower name, headers and big numbers (Fraunces SemiBold or Rozha One; licence check pending). Fill brass gradient, `text-shadow: 0 2px 0 #4A3A12`.
- Body: humanist sans, 500/700, tabular numerals. Cream on charcoal, ink on cream. Min 13px body, 11px caps labels at +0.06em. Contrast 4.5:1 body, 3:1 large display.
- Toasts: cream plaque with brass rim and a shaped jewel badge on the left (shape per section 6); one visible at a time; alert stays until dismissed, info 5s. Fire/danger banner: charcoal bar with alert-red badge and hazard striping, the only wide red area.

## 8. Screens
- Main menu: hero tower plate backdrop, warm-neutral vignette; title in brass display type on a charcoal marquee panel; Play = brass primary, others secondary, Quit = secondary with a labelled exit glyph.
- Build menu: charcoal tray, floor-wood strip (`#B88A5A`, AB) as the card ledge; tabs and cards per section 4; helper line on a cream strip.
- Info panels: charcoal header band with brass display title and a category stripe; cream body wells; stat bars are glossy tubes (dark recess, jewel fill plus numeric value, brass end cap); attention rows are cream rows with shaped icon discs, 2-4 words each.
- HUD: keep v3 layout and positions, swap material only. Speed control: three charcoal keys, active = brass plus a filled-triangle count.

## 9. Implementation and acceptance
- Gradients, inset shadows, one specular element per panel, shared SVG gradient defs. Tokens in the single `ui-tokens` file: `--charcoal(-hi/-lo)`, `--brass(-hi/-lo)`, `--cream`, `--ink`, `--lip`, plus jewel and signal tokens. Godot: StyleBoxFlat/texture styleboxes via a Theme resource; no per-panel blur.
- Risks: brass everywhere flattens hierarchy (follow the gold rule in section 2); jewel creep (accents stay small); icon rebuild cost (section 5 fallback).
- Acceptance: retained screenshots in `production/qa/evidence/` (top bar, tool column, build tray, info card, toast, main menu, a locked and an unaffordable card), plus the grayscale and colour-blind pass.

## 10. Open items
1. Display typeface: confirm and clear licence.
2. Eyedropper-verify UI-only hexes against art bible plates; jewel-green and ink are not in the bible.
3. Whether the art bible should adopt the jewel tokens (art-director to propose; bible edit not made here).
