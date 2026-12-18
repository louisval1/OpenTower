# OpenTower — Milestone Roadmap (v0.3, refreshed 2026-12-17 ET after M7 and playtest 1)

> **Current design lives in [the GDD](../design/GDD.md).** If this file disagrees with the GDD, the GDD wins.

Rule: build only what the current milestone needs. Each milestone ends at a **playtest gate**: a report in
`production/milestones/m<N>-report.md`, screenshots in `production/qa/evidence/`, a devlog post, and the
director's sign-off before the next starts. A milestone without its devlog post is not closed.
Constraints: **web only** (no Windows client, PR 33); **tablet touch and PC** both first-class; names and art
are **our own** (SimTower-inspired, nothing copied).

## Status as built (main at PR 140)

Sign-off boxes in reports M2-M7 are all unticked in the repo; director sign-offs are not recorded here.

| # | Goal | Status | Report | Open |
|---|---|---|---|---|
| 0 | Studio, Godot 4.8, tests, CI, devlog, art pipeline; brief, GDD | Done (PR 1-2); CI runs gdUnit4, exports web, deploys Pages + devlog | n/a | — |
| 1 | Tower view and building, tier I rooms, funds, bars | Done (PR 3-4) | **missing** | Write a short retro report |
| 2 | People and time: schedules, stairs, stress, evaluations | Done (PR 7, 16) | m2 | — |
| 3 | Lifts: cars, stops, dispatch, editor, overlay | Done (PR 14); timing rebuilt in R2 | m3 | — |
| 4 | Prestige, tier II, hotel, cleaning, security | Done (PR 24) | m4 | Security guards never spawn (`facility_sim.gd` skips role "guard") |
| 5 | Tier III, sky lobbies, express, neighbours, rent | Done (PR 62, 70, 71) | m5 | — |
| 6 | Events and problem feed | Done (PR 88) | m6 | Power-cut capture carried |
| 7 | Underground, Transit Hub, Sky Garden, Landmark, 100 floors | Built (PR 96-108); Landmark gate now 1,900 | m7 | Landmark run to the end **not proven** at the new numbers; `endgame_session_test` absent |
| 8 | Save/load, autosave, options, main menu, sandbox, web build | **Mostly done early**: saves, autosave, settings, keys (PR 47, 57, 106); menu (PR 37); web on Pages (PR 33, CI) | none | **Sandbox mode not built** (GDD 11 lists it); v1 saves refused, not migrated |
| 9 | Final art, audio, UI polish, tutorial, regression, outside playtest | **Mostly done early**: Glossy 3D art waves (AR-005..020), audio (PR 39), tutorial (PR 38-89), UI rework (PR 116-124, 135) | none | Regression suite **in progress**; no outside-playtester build; pending glossy icons |

## After playtest 1 (Tsuda), PR 116-140

- **Real time at 1x** (option A, spec `design/quick-specs/realtime-pace-architecture.md`, PR 127): R1 tick engine
  (PR 129), R2 lift fixed-point motion 2.5 s/floor, 0.8 s express, 4 s doors (PR 133); speeds 1/5/20/60/240x,
  quarter = 2 days, density and gates (PR 136); render clock and arrival fixes (PR 138); walk stride (PR 140).
- **Lower density**: office 3 workers (was 6), other rooms thinned. Gates **60 / 250 / 800 / 1,700**, Landmark **1,900** (was 9,500).
- **Characters**: AR-018 animation sheets for 38 characters (PR 125, 128); seat anchors and facing (PR 130-132);
  seated workers from behind, AR-020 (PR 137, 139).
- **Art**: one continuous glossy lobby (PR 118); corporate offices, 8 variants with night glow (PR 121).
- **UI**: slim three-zone top bar (PR 119), slide-up build tray (PR 120, 122), folded Attention dock (PR 116), touch fixes (PR 135).

## Known open items

| Item | Owner | Source |
|---|---|---|
| Real-tablet speed test of the new pace | Tsuda (waiting) | unverified in repo |
| Balance re-run at the new pace (spec R7); runs 005-010 are pre-pace; L2 bot skips clinic and recycling | economy-designer, qa | `production/balance/run-010.md` |
| Landmark reachable at 1,900 with real throughput | systems-designer | m7 report section 7 |
| Narrow/portrait touch top bar: centre cluster 3.6-4.6% off (limit 3%), stray "Nothing here." label | ui-programmer | `production/qa/playtest2-results.md` |
| Tab height at touch sizes ~47-48 px, not pixel-measured; touch layout only after first tap | qa-tester | same |
| Security guards not spawned | gameplay-programmer | `src/sim/facility_sim.gd` |
| Office art draws 4-6 desks for 3 workers | art-director | realtime-pace devlog post |
| Stride and animation cycle not observed on screen; bistro seating, queue pose, express 0.8 s, 5x/240x unverified | qa-tester | playtest2-results |
| Perf: audit and tablet pass predate the pace change; 240x = 4 game min/s vs ~3.7 measured on 4x-throttled browser (est.) | performance-analyst | `production/perf/tablet-m5.md` |
| Midnight spike ~160 ms; draw cost on real GPU unmeasured | performance-analyst | m7 report section 6 |
| Missing reports: M1; no M8/M9 reports (work landed outside milestones) | producer | `production/milestones/` |
| Playtest-1 notes not filed in `production/playtest/` | producer | unverified |

## Next milestones — PROPOSED, pending Tsuda's choice

| Rank | Milestone | Size | Why |
|---|---|---|---|
| 1 | Regression and QA suite (**in progress**, other thread) | M | Locks the pace rebuild before anything else moves. |
| 2 | Balance re-run at real-time pace (R7) | M | Every rate and gate was tuned for the old clock; nothing else can be judged until it is redone. |
| 3 | Tablet and web perf at the new pace | S-M | Tablet is a hard target; 240x on a throttled tablet sits at the edge (est.). |
| 4 | Landmark proof run + `endgame_session_test` | S-M | M7 cannot close until a full run is shown to reach Landmark. |
| 5 | Outside-playtester build | S | Fresh eyes after 1-4; needs a stable build and a short guide. |
| 6 | Polish batch: guards, desk count, top bar, touch, M1 report | S | Small visible fixes from playtest 2. |
| 7 | Sandbox mode | S-M | GDD promises it; low risk, good for playtesters and tuning. |
| 8 | Content (new rooms, events) | L | Only after balance holds. |

Recommended order: 1 → 2 → 3 → 4 → 5, with 6 slotted alongside; 7 and 8 after the outside playtest.

Risks: balance drift at the new pace (biggest); 10k-people perf on real tablets; save breaks while pre-release.
