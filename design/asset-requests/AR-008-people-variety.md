# AR-008: Glossy 3D people variety sheets

- **Status:** delivered
- **Delivery note:** 12 transparent sRGB sheets, 96 poses checked at x=48 and baseline y=124. Standing heights are 112 px except var01 (107 px, cane) and var02 (119 px, tall). Checked eyes, accessories and 24 px silhouettes. Some slim builds look similar in silhouette. Walk timing has not been tested in Godot.
- **Intended use:** 12 more people so a crowd does not read as repeats of the AR-006 set.
- **Dimensions:** as AR-006: cell 96x128, sheet 768x128, 8 cells, person 112 px (1.75 m); older or tall types may differ by build as noted.
- **Grid footprint:** n/a
- **Perspective:** as AR-006 (orthographic, facing right)
- **Color palette:** at least 4 skin tones (#F1C9A5, #D9A06F, #A9714B, #6E4630 or more), varied hair colours; clothes in calm cool and earth colours. No red or amber clothing.
- **Transparency:** alpha cutout, transparent background
- **File format:** .png (sRGB)
- **Deliver to:** `assets/sprites/glossy/people/`
- **Naming:** `char_var01_sheet_96x128.png` to `char_var12_sheet_96x128.png`
- **Variants / states:** same 8 cells as AR-006: stand, sit, walk_1-4, stand_slump, sit_slump, same baseline and centring.
- **Variety rules:** skin tone and hair (style and colour) independent of body type; several hair styles; more body types (including a tall one and an older person with a cane in every standing and walking frame); accessories across the set: shoulder bag, briefcase, coffee cup, backpack, umbrella. No children. No two sheets share the same body, hair and accessory combination, and none repeats an AR-006 combination.
- **References (original only):** wooden toy figures, vinyl collectibles. No other game's characters.
- **Notes:** glossy toy-like style as AR-006, no outlines, two dot eyes, no baked shadow, no text. Silhouettes should differ at 24 px where possible.
