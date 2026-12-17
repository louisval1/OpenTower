# Asset requests

Shared queue between Claude, Codex ("Jarvis") and the game director. One file per asset
(or tight set), named `AR-###-short-name.md`, copied from [_template.md](_template.md).

"Assets" means visual art only: concept art, sprites, textures, models, animation, icons, UI art.
Code, data files and grey placeholder geometry stay with Claude and need no request.

**Status flow:** `requested` → `in progress` → `delivered` → `approved` (game director)
— or `changes requested` with a note.

Deliver files to the request's `Deliver to` path, on a `codex/<topic>` branch.

| ID | Asset | Milestone | Status |
|---|---|---|---|
| AR-001 | Floor slab, empty floor and lobby | M1 | delivered |
| AR-002 | Tier I facilities: Office Suite, Apartment, Snack Bar | M1 | delivered |
| AR-003 | Stairs and escalator | M1 / M5 | delivered |
| AR-004 | Build bar and tool icons (set 1) | M1 | delivered |
| AR-005 | Glossy 3D M1 rooms: 22 variants plus icons | M1 | in progress |
| AR-006 | Glossy 3D people sheets | M2 | delivered |
| AR-007 | Glossy 3D lift set | M3 | delivered |
| AR-008 | Glossy 3D people variety sheets | M2 | delivered |
| AR-009 | Glossy 3D M4: hotel, services, staff | M4 | delivered |
| AR-010 | Glossy 3D M5: tier III, sky lobby, express lift, visitors | M5 | delivered |
| AR-012 | Glossy 3D condo (4 variants, glow masks, icons) | M5 | requested |
