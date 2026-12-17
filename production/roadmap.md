# OpenTower — Milestone Roadmap (draft v0.2, for director review)

> **Current design lives in [the GDD](../design/GDD.md).** If this file disagrees with the GDD, the GDD wins.

Rule: build only what the current milestone needs. Each milestone ends at a **playtest gate**:
a short report in `production/milestones/m<N>-report.md` (what was built, how to launch,
controls, tests, known issues), screenshots in `production/qa/evidence/`, a devlog post, and
**the director's playtest sign-off before the next milestone starts**.
Exit criterion: the milestone's devlog post is merged in `devlog/posts/` (checklist in
`devlog/README.md`); a milestone without one is not closed.

| # | Goal | Done when | Automated tests | Playtest gate |
|---|---|---|---|---|
| 0 | Studio, Godot 4.8, tests, CI, devlog, art pipeline; brief, GDD, roadmap | CI green; brief and GDD approved | Boot tests | Director approves GDD v0.2 |
| 1 | Tower view and building: lot, camera, lobby, floors, place and bulldoze tier I facilities, stairs, funds, top bar and build bar | A 10-floor tower of offices, apartments and snack bars can be built and edited | Grid ↔ world; placement and neighbour-gap rules; cost and refund | Does building feel good on its own? |
| 2 | People and time: clock, days and quarters, schedules, walking and stairs, stress, evaluations, quarterly income | Office workers commute and lunch; evaluations change with layout | Schedules; floor path planning; stress math; quarter settlement | Can you read where people go and why they are unhappy? |
| 3 | Lifts: standard lifts, cars, stops, waiting, dispatch, lift editor, lift overlay | A 25-floor tower runs with lifts; tuning stops visibly fixes queues | Dispatch; capacity; queue times | Is lift planning the fun puzzle? (kill check) |
| 4 | Prestige and tier II: population tiers, hotel rooms, Cleaning Crew, service lift, Security Post, Tower report, finance report | Reach tier III in a normal session | Tier gates; hotel stay cycle; cleaning | 30-minute session pacing |
| 5 | Tier III: sky lobbies, express lifts, escalators, bistro, boutique, event hall, cinema, clinic, recycling, car park, neighbour likes and dislikes, rent levels | A 60-floor tower with sky lobbies works | Transfer routing; neighbour effects; rent vs stress | Do players rearrange for neighbours and transfers? |
| 6 | Events: fire, pests, security scare, critic visit, power cut, time capsule; problem feed | Each event can be handled or lost | Event triggers and outcomes | Are events tense but fair? |
| 7 | Tier IV–V and endgame: underground floors, Transit Hub, Sky Garden, Landmark status, 100 floors performance | A full run reaches Landmark | Population scale test (10k+ people at 60 fps target) | Full run playtest |
| 8 | Save/load, autosave, options, main menu, sandbox mode, web build | Save → load is identical; web build saves and loads in the browser | Save round-trip; version migration | Fresh-browser save/load |
| 9 | Final art from Codex, audio, UI polish, tutorial goals | Playtest list cleared | Regression suite | Outside playtesters |

**Art forecast for Codex** (queued ahead of the code once GDD §12 is approved): M1 floor slab,
lobby, office, apartment, snack bar, stairs, build-bar icons; M2 people sprite sheet (walk, wait,
stress tints); M3 lift shaft and car; M4 hotel rooms, cleaning, security; M5 tier III facilities;
M6 event effects (fire, pests); M7 transit hub, Sky Garden, skyline backdrop.

Risks: simulation cost at 10,000+ people (agents must be cheap: schedule-driven, no per-frame
pathfinding); readability of a busy cross-section; session pacing (the genre's classic weakness
is long waits to save money).
