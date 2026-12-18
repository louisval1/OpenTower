# Balance run 016 - Event stress at the doubled frequency (seed 20261217, data hash f3dd849b)

**Status: proposal, not applied.** No value in `assets/data/events.json` was changed.

Main with PR 159 and PR 174 (quarter-length fix: fires, scares and power cuts about twice as frequent). `rate_q` in `assets/data/events.json`: fire 0.08, security_scare 0.06, power_cut 0.03. Mixed bot, ended at the Landmark (q18). New bot columns `ev_*` are cumulative event counts per quarter.

| Event | Count (19 quarters) | Notes |
|---|---|---|
| Fire | 2 | first at q12 |
| Critic visit | 1 | |
| Pests | 1 | |
| Security scare | 0 | expected about 0.9 |
| Power cut | 0 | expected about 0.4 |
| **Total** | **6 started, 5 ended** | 0 lost, 0 rooms destroyed |

Scope: tiers II to V, 76 to 990 people. First event at q6 (a tier III tower, 227 people).

## Findings
1. **Event stress is light at the doubled frequency.** Six events in 19 quarters, none lost, no room destroyed.
2. **Fires arrive late.** The first fire came at q12, with the tower already in tier IV or V territory.
3. **Scares and power cuts are untested.** Neither fired. Expected counts over about 15 eligible quarters are scare about 0.9 and power cut about 0.4, before size and ramp multipliers. Zero is a likely outcome, not evidence the rates are safe.

## Caveats
- One seed.
- The mixed bot stops at the Landmark (q18), so late-game exposure is cut off.
- The office bot runs past q22 and will add eligible quarters.

## Tuning proposal
None. No `rate_q` change is proposed: no lost event, no destroyed room.

Stage B of the utilities build plan can proceed from this balance gate unless Tsuda wants more seeds.
