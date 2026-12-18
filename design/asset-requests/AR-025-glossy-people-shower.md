# AR-025: Glossy 3D people showering and getting ready

- **Status**: requested 2026-12-18 (tenants interact with the bathroom zone of their home).
- **Deliverable**: per character `assets/sprites/glossy/people/<name>_bath_sheet_96x128.png`, 8 cells of 96x128 px, transparent background, same 26 characters, scale and lighting as the home sheets. Cells: 0-1 showering (hair wet, arms raised washing, water drops or soft steam; clothes replaced by a plain white towel wrapped at the waist/chest and bare shoulders, skin tone as the character), 2-3 drying with a towel (towel around the shoulders, rubbing head), 4-5 brushing teeth (toothbrush at mouth, slight lean), 6-7 combing/washing face at the sink (hands to face, then to hair).
- Cells 0-1 are drawn standing in front of a shower, so draw a few water streams but NOT the cabin, glass or curtain (the room art provides them; the game draws the figure behind the glass layer).
- No text. Keep faces, hair, hats off (hats come off, glasses stay) consistent with the existing sleep and home sheets.
- Pilot first (`char_body1_cw1`), preview at 1x and 3x, branch `codex/glossy-bath`, wait for approval before the rest. No PR.
