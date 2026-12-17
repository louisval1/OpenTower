# OpenTower Art Style Test: BRIEF (60 images, 5 styles x 12)

Drafted by the art director agent. Style blocks were rebuilt from the style names; the director compares the results before any style is chosen.

## Sample format (all styles)
- Scale is 64 px/m. A floor is 4 m = 256 px tall. The view is straight-on orthographic side cutaway, no perspective, no people.
- Rooms and stairs have a transparent background. Show a cut-away back wall, floor slab and ceiling slab, with the cut edges flush to the image border.
- Lobby and empty floor are opaque, full-bleed strips.
- No text, letters, numbers or readable signs. Use blank frames and abstract marks.
- Interior view: every room is seen from inside, as if the viewer stood in the room and its front wall were removed. The back wall is an interior wall: wallpaper or paint, skirting board, wainscot or dado, shelving, framed art. The room shows no building exterior, facade, street-level storefront, outward-facing awning, sign or door seen from outside. A window is set into the back wall and seen from inside, with frame depth, a sill and optional interior curtains or blinds. It shows only a small, simple outdoor view, never the building's outside. Doors are interior doors, seen from the room side.

## Files: assets/art_styletest/<slug>/<room>_<variant>.png
Slugs: gouache, vector, diorama, inkwash, print.

| Room | Size | Files |
|---|---|---|
| Office Suite | 576x256 | office_openplan, office_executive, office_studio |
| Apartment | 896x256 | apartment_studio, apartment_family, apartment_loft |
| Snack Bar | 768x256 | snackbar_coffee, snackbar_noodle, snackbar_bakery |
| Lobby (opaque) | 768x256 | lobby_main |
| Empty floor (opaque) | 512x256 | floor_empty |
| Stairs | 384x256 | stairs_main |

## Prompt template
```
Original 2D game asset for a tower-sim cutaway. {style_block}
Room: {room}. Output exactly {size} px, PNG. Straight-on orthographic side view, 64 px per metre, floor height 256 px.
Scene: {scene}
HARD RULES: INTERIOR VIEW ONLY: we look into the room from inside, never at its outside; the back wall is an interior wall (paint or wallpaper, skirting, wainscot, shelving, art); no building exterior, facade, street-level storefront, exterior awning, exterior sign or door seen from outside; windows are small, set in the back wall and seen from inside (frame depth, sill) showing only a small outdoor view; exact pixel size; original design, do not copy or imitate any existing game or franchise; no text, letters, numbers or readable signage; no people or animals; no perspective; no border or frame outside the room; transparent background for rooms and stairs, opaque full-bleed for lobby and floor strips.
```

## Style blocks (paste verbatim as {style_block})

**1 gouache**: STYLE: Painted Gouache Cutaway. Opaque matte gouache with visible dry-brush strokes and soft paper grain. Shapes are simplified and slightly wobbly. No black outlines; edges come from value contrast and a slightly darker hue of each shape. Light is a soft overhead glow, flat and shadow-light. SWATCH: cream #F2E6CC, terracotta #C8643C, sage #8FA67A, ochre #D9A441, dusty blue #5F8CA8, plum #6B4A5E, ink brown #3B2A22. DO: chalky texture, warm paper-toned shadows. DON'T: gradients, glossy highlights, hard vector edges.

**2 vector**: STYLE: Crisp Vector Gloss. Clean geometric vector shapes, smooth gradients and one soft glossy highlight per object. 2 px uniform dark outline in a deeper shade of the fill, with rounded corners. Light comes from the top left, with a subtle drop shadow under objects. SWATCH: white #FFFFFF, mint #3CC8A0, coral #FF6B5E, sun yellow #FFC93C, sky #46A6FF, violet #7A5CFF, navy #1E2A44. DO: saturated candy colours, tidy shapes. DON'T: texture, grain, sketchy lines, realism.

**3 diorama**: STYLE: Lit Diorama. A single flattened image of a miniature set with the lighting baked in. Soft clay-and-card materials with subtle depth. The scene is dim and cosy, lit by warm lamps (#FFC477) with pools of light and gentle falloff. Windows glow with a cool or golden view. Soft ambient occlusion in the corners. No outlines. SWATCH: lamp amber #FFC477, deep teal #1F4F5A, walnut #6B4430, plaster #D8C3A5, moss #5E7F4F, rose #C26A6A, shadow #1A1A26. DO: contrast between warm light and cool shade. DON'T: flat fills, hard outlines, uniform bright lighting.

**4 inkwash**: STYLE: Ink and Wash Sketchbook. Loose fountain-pen linework with varied line weight, hatching and slight overshoot, over transparent watercolour washes that bleed past the lines. Pale paper shows through. Light is implied by wash density only. SWATCH: paper #F4EEDF, ink #23252B, wash red #D9604C, wash blue #5E86B5, wash green #8DAA6E, wash yellow #E5C25B, grey wash #A9A8A0. DO: leave white gaps, one accent wash per object. DON'T: solid opaque fills, gradients, clean vector edges.

**5 print**: STYLE: Midcentury Print Cutaway. Flat screenprint using exactly 6 inks and no others: cream #F1E7D0, red-orange #E4572E, mustard #E8B53A, teal #1F7A7A, navy #1B2B4B, olive #7C8A3E. Halftone dots for tone, slight misregistration of inks, paper grain, geometric simplified shapes. No outlines, only colour blocks. No gradients and no lighting effects. DON'T: a 7th colour, soft shading, glow.

## Scenes (same scene text for every style; accent slots refer to each style's swatch in the order listed, A = 2nd swatch, B = 3rd, C = 4th)

**Office Suite (576x256)**
- openplan: Two rows of four low desks with monitors and chairs, a tall filing cabinet at the right and a potted plant. The back wall has accent A. A wide interior-view window in the back wall, with frame depth and sill, shows a small city skyline.
- executive: One large corner office with an L-shaped desk, a high-back chair, a low sofa, a floor lamp and a framed abstract picture. The back wall has accent B. A tall interior-view window in the back wall, with frame depth and sill, shows a small distant harbour.
- studio: A creative studio with a big central worktable, easels, hanging pendant lamps, a shelf of boxes and a pinboard of colour swatches. The back wall has accent C. A round interior-view window in the back wall, with a deep frame and sill, shows small treetops.

**Apartment (896x256)**
- studio: One open room with a bed in the left alcove, a small kitchen strip in the middle, a two-seat sofa and a TV on a low cabinet. The back wall has accent A. A small interior-view window in the back wall, with frame depth and sill and simple interior curtains, shows rooftops.
- family: A wide home with a dining table of four chairs, a kids' corner with toy blocks, a big sofa, a fridge and a wall clock without numerals. The back wall has accent B. A small interior-view window in the back wall, with frame depth and sill, shows a park.
- loft: A tall bookcase across the left third, a reading chair, a hanging-plant row, a mezzanine bed and a spiral lamp. The back wall has accent C. A big arched interior-view window in the back wall, with a deep frame and sill, shows small sunset hills.

**Snack Bar (768x256)**
- coffee: A long counter with stools, an espresso machine, hanging mugs, a pastry case and a pendant-lamp row. The back wall has accent A. A small interior-view window in the back wall, with frame depth and sill and rain on the glass, shows a rainy street. It is not a shopfront window.
- noodle: A U-shaped bar with a steaming pot, hanging lanterns, a bowl stack, small stools and a noren curtain with no writing hung in an interior kitchen doorway in the back wall. The back wall has accent B. A small interior-view window in the back wall, with frame depth and sill, shows a night alley.
- bakery: Wooden shelves of bread loaves, a glass cake case, a flour-dusted worktable, a rolling pin and a striped fabric shade hung inside over the display shelves and cake case, as interior decor and not an exterior awning. The back wall has accent C. A small interior-view window in the back wall, with frame depth and sill, shows a sunny square.

**Lobby (768x256, opaque)**: A grand lobby with a reception desk in the centre, a lift door set into the left wall, two benches, a rug, tall plants and a chandelier. The back wall has accent B. On the right wall, a pair of interior entrance doors with glass panes, seen from inside with door frames and a threshold, show a small bright street beyond. There is no exterior facade, canopy or sign.

**Empty floor (512x256, opaque)**: A calm, bare floor with an even wall, a plain floor, a baseboard and one small interior-view window with frame depth and sill. There is one low bench and one plant, and nothing else. Keep contrast and detail low. The wall is the style's quietest neutral.

**Stairs (384x256)**: A dog-leg staircase rising left to right, with a railing, a landing in the middle, a small wall lamp and open sides so it connects to floors above and below. The back wall has accent A.

## Per-variant style rules
- The three variants of a room must differ in silhouette (large shape layout) and in accent colour. Do not recolour a single layout.
- Keep each variant's palette to the style swatch only. Use props that fit the style's material rules.
- gouache: every variant keeps visible brush marks and no outlines. vector: every variant keeps outlines and one gloss highlight per object. diorama: each variant has at least two lit lamps or windows, with the rest in shade. inkwash: each variant has an ink line plus a wash, with at least 15% paper left bare. print: each variant uses at most the 6 inks, with halftone on at least one area.
- Empty floor and stairs stay at the lowest detail in every style so they work as neutral references.
