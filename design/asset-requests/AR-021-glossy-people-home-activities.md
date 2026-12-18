# AR-021: Glossy 3D people at home: tea, reading, cleaning, plants, stretching

- **Status:** delivered (pilot and batches 1 and 2 approved)
- **Batch 3:** char_guest_luggage1 and char_guest_luggage2 delivered without luggage. All 24 cells measure 112 px at baseline 124 with clear edges. Slight face and clothing shading differences from movement sheets. Sweep stance shifted left for broom clearance. See `production/qa/evidence/home_batch3_check.png`.
- **Batch 2:** char_var01–12 delivered. All 144 cells have clear edges and baseline 124. Heights match movement sheets (107 px for var01, 119 for var02, 112 otherwise). Slight face and proportion differences, sweep stance shifted left for clearance. See `production/qa/evidence/home_batch2_check.png`.
- **Batch 1:** Bodies 1–4 cw1–3 including unchanged pilot. All 144 cells measure 112 px at baseline 124 with clear edges. See `production/qa/evidence/home_batch1_check.png`. Generated recolours show minor face, pose and prop variation, especially body 1. Sweep stance shifted left for clearance.
- **Pilot:** char_body1_cw1 sheet and production/qa/evidence/home_pilot_body1_cw1.png delivered. All 12 cells measure 112 px at baseline 124. Generated likeness varies slightly from the approved sheets. Sweep stance shifts left for broom clearance.
- **Why:** playtest feedback (Tsuda, 2026-12-18): tenants at home just sit there, which breaks immersion. They should move around and do things: drink tea, read a book, clean the floor, and so on, with some resting. The game will move residents between spots in their apartment, condo or hotel room and play these activities in between.
- **Deliverable per character:** `assets/sprites/glossy/people/<character>_home_sheet_96x128.png`, 12 cells of 96 x 128 (1152 x 128), same character (hair, clothes, colours, proportions) as `<character>_sheet_96x128.png`, same scale, lighting and 124 px baseline, side profile facing RIGHT, fully transparent background, no clipping. Walking and standing use the existing sheets.
- **Cells (all standing, in profile, loopable pairs/quads):**
  - 0-1: **drink tea**: holding a cup and saucer at chest height, then raising the cup to the mouth for a sip (A-B-A-B).
  - 2-3: **read a book**: standing, an open book held in both hands at chest height, eyes down; frame B turns a page (hand moves across the book).
  - 4-7: **sweep the floor**: a broom held in both hands, 4-frame back-and-forth sweeping loop (the broom head sweeps along the floor in front of the feet, body leans slightly).
  - 8-9: **water the plants**: a small watering can held out at chest height tilting then straightening.
  - 10-11: **stretch / look around**: arms raised in a relaxed stretch, then lowered with a deep breath (A-B-A-B).
  Props (cup, book, broom, watering can) are part of the sprite, drawn in the Glossy style with brass/wood/ceramic highlights and a matching palette; the figure stays recognisable as the same character.
- **Pilot first:** `char_body1_cw1` only (`char_body1_cw1_home_sheet_96x128.png`), plus a preview `production/qa/evidence/home_pilot_body1_cw1.png` showing all 12 cells on a light apartment backdrop (`assets/sprites/glossy/rooms/env_apartment_l1p1_256.png` or the room image of your choice) so I can judge scale. Report and wait for my go-ahead.
- **Then the other characters** (all 12 bodies x colourways, `char_var01..12`, and the 2 hotel guest sheets `char_guest_luggage1/2` WITHOUT the luggage) in batches, pushing and messaging after each. Skip cleaners, guards and visitors.
- **Deliver to:** `assets/sprites/glossy/people/` on branch `codex/glossy-home`.
