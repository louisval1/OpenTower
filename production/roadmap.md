# OpenTower — Milestone Roadmap (draft v0.1, for director review)

> **Current design lives in [the GDD](../design/GDD.md).** If this file disagrees with the GDD, the GDD wins.

Rule: build only what the current milestone needs. Each milestone ends at a **playtest gate**:
a short report in `production/milestones/m<N>-report.md` (what was built, how to launch,
controls, tests, known issues), screenshots in `production/qa/evidence/`, a devlog post, and
**the director's playtest sign-off before the next milestone starts**.

| # | Goal | Done when (acceptance) | Automated tests | Playtest gate |
|---|---|---|---|---|
| 0 | Studio, Godot 4.8, tests, CI, devlog, art pipeline; brief, GDD and roadmap drafted | Project opens; tests pass in CI; brief and GDD approved | gdUnit4 boot tests | Director approves brief and GDD |
| 1 | Tower view: lot, camera (pan, zoom), build empty floors bottom-up, place and remove units by click and drag with validation and costs | A 10-floor shell with units can be built and edited; money changes correctly | Grid ↔ world; placement rules; cost and refund math | Does building feel good on its own? |
| 2 | People and stairs: tenants move in, daily schedules, walking and stairs, stress from long trips | Tenants commute between home, work and shops over stairs | Schedules; path planning across floors; stress math | Can you read where people are going? |
| 3 | Lifts: shafts, cars, stop zoning, queues, dispatch | A 20-floor tower with 2 shafts runs without permanent jams | Dispatch rules; capacity; queue times | Is lift planning the fun puzzle we want? (kill check) |
| 4 | Economy and rating: rent, sales, upkeep, rating unlocks, tenants leaving | A session has a clear money curve and unlocks | Rent and upkeep ticks; rating formula; move-out rule | Is a 30-minute session readable and tense enough? |
| 5 | Neighbour effects and overlays: noise, smell, footfall, dirt; cleaning and plant rooms | Layout choices visibly change satisfaction | Effect propagation; overlay data | Do players rearrange because of neighbours? |
| 6 | Save/load, settings, Windows build polish | Save → quit → load is identical; `.exe` runs on a clean PC | Save round-trip; version migration | Fresh-PC install |
| 7 | Final art from Codex, audio, UI polish, tutorial goals | Playtest list cleared | Regression suite | Outside playtesters |

Art forecast for Codex (queued ahead of code): M1 floor slab and unit shells, build toolbar icons;
M2 tenant characters and stairs; M3 lift shaft and car; M4 money and rating UI; M5 overlay icons.
Requests are written once the art direction (GDD §10) is approved.

Risks: lift simulation cost with many people; readability of a busy cross-section; scope growth.
