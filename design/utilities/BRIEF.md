# Brief: Utilities and Maintenance design (design only, nothing is built)

Owner of the final doc: game-designer. Output folder: `design/utilities/`. Stay original (own names, art, UI).

## What the director (Tsuda) asked for, in their words
- "Utility lines": power and water up a service shaft from a basement plant, each floor needing a connection; later tiers add internet (offices) and gas (restaurants). **The player draws the lines themselves.**
- Maintenance loop: events, "not often", e.g. power out on about three floors, tenants unhappy, a maintenance worker goes up to fix it.
- **No manual dispatch.** The player places **maintenance rooms with maintenance staff** who are **dispatched automatically**. Each maintenance office pays its employees, so it brings **upkeep cost** to the owner.
- Maintenance is not only technical (electric, gas, internet, water). There is also a **cleaning variant** of the maintenance room with cleaning staff. The game already has a Cleaning Crew (tier II, hotel rooms, `assets/data/facilities.json` id `cleaning_crew`, GDD s4, s8, `design/quick-specs/m4-*`, m6 pests): say how they fit (recommend: Cleaning Crew becomes the cleaning variant, scope widened).
- Ageing lines failing more often was floated by an assistant, Tsuda did not answer: treat as an open option, not a decision.

## Hard constraints from the project
- Godot 4.8 GDScript, web only, PC and tablet touch both first class. 2D side-view cutaway, Glossy 3D art (design/art-bible.md).
- Two-clock pace: a game day = 5 real minutes at default speed; people move at the "10x look" pace (read `design/quick-specs/two-clock-pace.md`, `realtime-pace-architecture.md`). Staff must travel through the tower like people (walk, wait for lifts or use stairs/service lift), visibly, no teleporting.
- Design principle: "the game must feel real, not like a simulation"; no twitch pressure; events have a warning, a player lever and a recorded outcome (`design/quick-specs/m6-events.md`; power cut and Plant Room exist already, GDD s10 and facilities.json `plant_room`). Fixed footprint rule: every room has one fixed footprint, only lobby/sky lobby/slabs are drag-sized (GDD s4). Lifts are built per floor served.
- Data-driven numbers (`assets/data/*.json`), deterministic hashing for rolls (SimHash), quarter = 2 sim days, economy in `design/GDD.md` s9 and `design/quick-specs/`.
- Population is deliberately small (about 730 at Landmark scale) and balance was just re-run: new costs must not break reaching tier V and Landmark (see `production/balance/`).
- Do not write code. Do not edit files outside your assigned output file.

## Read first (by section, not whole files)
`design/GDD.md` (s3-s11), `design/quick-specs/m6-events.md`, `m4-prestige-tier2.md`, `two-clock-pace.md`, `design/registry/entities.yaml`, `assets/data/facilities.json`, `production/roadmap.md`, `design/art-bible.md`, `design/ui/`.

## Deliverable format
Markdown, plain sentences, numbers as tunable defaults with names, tables where useful. Mark open choices as **[D]** with 2 to 4 options and your recommendation. Keep your file under 14 KB.
