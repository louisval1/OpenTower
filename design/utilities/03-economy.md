# Utilities and Maintenance: Costs and Economy

Status: draft for game-designer. Author: economy-designer. Every number is a tunable default (new keys in `assets/data/facilities.json` and `events.json`). Open choices are **[D]** (section 9).
**Revision 2026-12-18 (Tsuda): power and water are tier I; gas and internet stay tier IV.** Sections 1, 2, 7, 8 and 9 are updated. Everything below is an estimate; a balance re-run is required before any number is locked (section 8, item 0).
Sources: `production/balance/run-012` mixed `quarters.csv` (per-quarter ledger, 40 quarters), run-013 and run-014 summaries, `assets/data/facilities.json`, `design/quick-specs/m6-events.md` (FD1, 3.4), GDD s5 and s9.

## 1. What the data says (and what it cannot say)

- **Run-013/014 `quarters.csv` are not in the repo** (they were in `/tmp`). Their summaries give awards only (II q1, III q4, IV q14, V q18, Landmark q19, peak population 1,011) and no ledger. All margins below are **estimates from run-012 mixed rates, scaled to run-014 population**. Confidence: medium. The bot must log the ledger (section 8) before any number here is locked.
- Run-012 rates (pop about 1,000 to 2,170): recurring income (rent + hotel + sales outside build waves) is about **900 per person per quarter**; existing upkeep is about **240 to 255 per person** (12 % of income at q12, 26 % at steady state q22+). So recurring margin before construction is about 650 per person per quarter.
- **Cash is binding only early.** Closing funds: q0 83k, q3 289k, q5 403k, q7 564k, then 1.3M at q9, 2.3M at q15, 19M at q28. Construction runs 230k to 410k per quarter at q2 to q7. Tier grants: II 150k, III 400k, IV 1.2M (paid the quarter after the award). After q10 cash is not a constraint in any bot. *(Superseded 2026-12-18: the earlier rule "utility capital lands after the tier III award" no longer holds, power and water are needed from the first room. See the early-cash check below.)*
- **Early-cash check at tier I (new).** Tier I lasts about 2 quarters (II award at q1, about 4 game days). The data file `facilities.json` has `start_funds` 1,000,000 and `core-loops` C-1 proposed that; GDD s9 says 2,000,000. The run quarters above (q0 close 83k) were measured at 1,000,000, so they are the 1M case. Tier I tower assumption: 20 floors, about 60 rooms served, population 100 to 250. Capital if everything is bought (03 prices, 01 prices in brackets): plants 70k (85k), shaft and risers 3k to 7k (18k to 25k), branches 15k (30k per cell doubles it, so about 30k). Total about **90k to 130k** unaided. At 1M that is 9 to 13 % of start funds and more than the whole q0 close (83k): about 5 to 7 offices not built, about 40 to 55 workers, about 36k to 50k of recurring income per quarter, a real threat to II at q1. At 2M it is 4.5 to 6.5 % of start funds and the start is slack (C-1: "pull pacing forward about 2 quarters"), so it does not break the balance. **Conclusion: at 2M the unaided cost is tolerable; at 1M it is not. With the free starter core (section 9, D8) the tier I spend is only branches and riser extension, 17k to 35k (1.7 to 3.5 % of 1M, 0.9 to 1.8 % of 2M), which is safe at either start.** The tier II award at q1 is not endangered by cost, only by population loss if rooms are left unwired (hard rule). Both facts need the re-run.
- Run-013/014 population is about half of run-012 at the same floor count (pace change). If rent per facility is unchanged, income per person is higher than 900; if facilities also halved, it is about equal. I assume **900** (conservative for margins, so a share that passes here passes with more income).
- Tier gates in the run data differ from GDD s5 text (run-014: Landmark gate 930, tier V earned at pop about 1,000; GDD says 1,700 and 1,800). I used the run data. Landmark margin is **8 %** in population, so this design must not cost population (no hard blockers on rentable floors, section 7).

## 2. Build costs (capital)

Existing reference: floor cell 150, sky lobby cell 400, lift shaft 2,500 + 8,000 per car, Cleaning Crew 20,000, Plant Room 90,000.

| Item | Tier | Cost | Upkeep per quarter | Notes |
|---|---|---|---|---|
| Power Plant (basement) | **I** | 40,000 (first one free as the starter core) | 3,000 (waived while tier I, first plant only) | `plant_cap_floors` 50 floors served; a taller tower needs a second plant at the same price. 01 prices it at 45,000 and the Water Pumphouse at 40,000; 01 owns the final price, so the 03 figures are 15,000 low per pair |
| Water Plant (basement) | **I** | 30,000 (first one free as the starter core) | 2,000 (waived while tier I, first plant only) | cap 50 floors |
| Internet Hub (basement) | IV | 40,000 | 1,500 | cap 60 floors; offices only |
| Gas Plant (basement) | IV | 35,000 | 1,200 | cap 60 floors; restaurants only |
| Trunk line cell (one floor of shaft) | by utility | 80 | 2 per cell | per utility per floor |
| Branch line cell (one cell along a floor) | by utility | 15 | 0.5 per cell | the player draws about 25 cells per floor per utility |
| **Technical Maintenance Office** (02: `maintenance_room`) | **II** (was III) | 26,000 (02 says 25,000) | 2,800 here; 02 says 600 per active seat, so 1,200 with power and water only | one room serves all trades. The totals in section 7 keep 2,800, which is conservative until 02's seat wages are adopted |
| Cleaning Crew (existing) | II | 20,000 | 2,400 | unchanged, see D4 |
| Plant Room (existing) | III | 90,000 | 2,500 | stays the **backup generator** (m6 3.4); not renamed, not a utility plant |

Rules: no refund change (bulldoze refunds 50 % as today). Line cells are rebuilt at full price. A utility plant counts as `civic` upkeep class like the Plant Room. Demolishing a plant never destroys rented facilities; it only drops the lines' supply (spec 01).

## 3. Staff wages and upkeep: one number, two report lines

Precedent: `cleaning_crew` (2 staff, upkeep 2,400) and `security_post` (2 guards, 1,500) already carry wages **inside** `upkeep_per_quarter`. Recommendation (D2): keep that. A maintenance office's `upkeep_per_quarter` is its **entire** cost to the owner: wages plus premises. No separate payroll system, no hiring screen.

Display only: the finance report splits each staffed room's upkeep with `wage_share` 0.85 into "Staff wages" and "Premises". Technical office 2,800 = 2,380 wages (1,190 per employee) + 420 premises. Cleaning Crew 2,400 = 2,040 + 360. Security Post follows later (not in this spec).
A room with no staff present (staff not yet arrived, room unreachable) still charges upkeep; upkeep is never refunded for missed shifts (keeps the ledger deterministic and simple).

## 4. Running costs and who pays

Recommendation (D1): **the owner absorbs consumption**; there is no tenant utility bill. Reasons: tenants already pay rent that the player sets (low/normal/high); a second bill adds a UI and a stress rule for a small number, and "feel real, not a simulation" argues against a meter.

Formula **UT1** (per quarter, charged at quarter close to ledger `util_supply`, and plants/lines to `util_infra`):
`U = sum over plants (upkeep) + sum over line cells (upkeep) + sum over utilities u of rate_u * served_u`
`served_u` = number of occupied, connected facilities that need utility u at quarter close. Rates (`util_rate_per_facility_q`): power 45, water 30, internet 40 (offices only), gas 40 (restaurants, snack bar, bistro only). Vacant rooms and unrented space draw nothing. Range: 0 (empty tower) to about 50 k at 400 served facilities.
Worked: tier III tower, 220 served facilities: power 9,900 + water 6,600 = 16,500 consumption; plants 5,000; lines 1,300; total 22,800 per quarter.

An unconnected facility that needs a utility pays no consumption, but is not "served" (Content and rent effects belong to spec 01/02, not to the ledger).

## 5. Outage rebates and losses (consistent with m6)

m6 today: unmitigated power cut over 30 minutes costs `0.25 * day_income` with `day_income = last-quarter income / 4`, 1,500 plant fuel, 8,000 generator hire, `event_loss_cap` 150,000, funds floor -50,000, ledger text "Outage rebates" in `event_losses`. This spec keeps those numbers and generalises to a **local line failure** (for example three floors without power).

Formula **OR1**: `rebate = 0 if D <= handled_max_min (30); else rebate_frac * (sum over f in F of income_last_q(f) / days_per_quarter) * clamp(D / 60, 1, 4)`, then `min(rebate, event_loss_cap)`, then funds floor as m6 guard 6.
Variables: F affected facilities, D outage minutes, `rebate_frac` 0.25 (m6 `unmitigated_loss_day_frac`), `days_per_quarter`. A whole-tower 60-minute outage gives exactly the m6 FD1 result (clamp = 1). Longer outages cost up to 4x.
Worked, three floors earning 90,000 last quarter, 60 minutes, `days_per_quarter` 4: `0.25 * 22,500 * 1 = 5,625`. Same floors, 180 minutes: `0.25 * 22,500 * 3 = 16,875`. Whole tower at tier V (1.0M quarter), 60 minutes: 62,500 (6 % of one quarter).

**Flag: day length.** m6 divides by 4 (4 days per quarter; grace 4 quarters = 16 days). The brief says a quarter is 2 sim days. Both cannot hold. Make `days_per_quarter` one named constant read by m6 and this spec. With 2, every m6 loss doubles (power cut 50,000 in the m6 example) unless `rebate_frac` is halved to keep the same money. Recommendation: keep the **money** (halve nothing, change the constant, re-set `rebate_frac` to 0.125 if the quarter is 2 days). Owner: systems-designer to confirm.

**Unstaffed fallback (D5):** if no Technical Maintenance Office can reach the fault, after `contractor_after_min` 240 an outside contractor fixes it for `contractor_cost` 6,000 (ledger `event_costs`). No order button, no softlock. Cost of not having staff: the outage runs about 240 minutes (clamp 4) plus 6,000.
Break-even check: a tier III office costs 2,800 per quarter. A local failure with the 3-floor example costs 5,625 handled-late versus 0 handled, and about 22,500 + 6,000 unstaffed. So an office pays for itself if its zone suffers about 0.1 failures per quarter. Request to systems-designer: line-failure `rate_q` about 0.10 per 25-floor zone at tier III and up, which also fits "not often".
Honest note: rebates are small against income (about 0.5 % to 1 % of quarter income on average). The staffed office is bought for Content, stress and rent safety, not for cash; the cash mechanism is the feel lever, not a sink.

## 6. Finance report line items

Income (unchanged): Rent, Hotel, Sales, Visitor fees, Grants, Event bonus.
Expenses, new or changed (ledger keys):
| Line | Key | Content |
|---|---|---|
| Utilities supply | `util_supply` | consumption rates, UT1 |
| Utility plants and lines | `util_infra` | plant and line-cell upkeep |
| Maintenance staff wages | `staff_maint` | wage part of technical offices |
| Cleaning staff wages | `staff_clean` | wage part of Cleaning Crews (moved out of general upkeep) |
| Maintenance premises | `upkeep` (existing) | premises part of both offices |
| Event costs | `event_costs` | fuel, generator, contractor |
| Outage rebates | `event_losses` (text) | OR1 |
| Construction | `construction` | plants, lines, offices |
Report footer: "Utilities and maintenance: X % of recurring income" with the tier target band, section 7. Recurring income = rent + hotel + sales + visitor fees (excludes grants, event bonus, one-off apartment and condo sales).

## 7. Target share and sanity tables

Share = (`util_supply` + `util_infra` + `staff_maint` + `staff_clean` + maintenance premises + Plant Room upkeep) / recurring income. This **includes** the existing Cleaning Crew and Plant Room (they were already in upkeep, so the new money is the difference).

| Tier | Target band | Why |
|---|---|---|
| I | up to 5 % | power and water consumption plus branch upkeep; starter plants are upkeep-free |
| II | 3 to 6 % | plant upkeep starts (5,000), consumption grows, Cleaning Crew, first maintenance room |
| III | 4 to 7 % | utilities already running; second plant pair, more maintenance rooms, Plant Room |
| IV | 5 to 9 % | internet and gas added; wealthier towers |
| V | 6 to 10 % | most plants and offices; cash is not binding |
| Landmark | up to 10 % | no extra step; Sky Garden upkeep 15,000 counted elsewhere |

**Typical tower assumptions** (estimates, section 1): tier III = pop 600, 45 floors, 220 served facilities, recurring income 540,000 per quarter; tier V = pop 1,000 (run-014), 90 floors, 350 served facilities (120 offices, 25 restaurants), income 1,000,000.

| Per quarter | Tier III | Tier V |
|---|---|---|
| Power + water consumption | 16,500 | 26,250 |
| Internet + gas consumption | 0 | 4,800 + 1,000 = 5,800 |
| Plants upkeep | 5,000 (1 power, 1 water) | 14,200 (2 power 6,000, 2 water 4,000, hub 1,500 x 2 for 90 floors 3,000, gas 1,200) |
| Line cells upkeep | 1,300 | 1,500 |
| **Utilities subtotal** | **22,800 (4.2 %)** | **47,750 (4.8 %)** |
| Technical offices | 2 x 2,800 = 5,600 | 4 x 2,800 = 11,200 |
| Cleaning Crews (existing price) | 2 x 2,400 = 4,800 | 4 x 2,400 = 9,600 |
| Plant Room | 2,500 | 2,500 |
| **Total** | **35,700 = 6.6 % (band 4 to 7)** | **71,050 = 7.1 % (band 6 to 10)** |
| New money only (excl. Cleaning, Plant Room) | 28,400 = 5.3 % | 58,950 = 5.9 % |
| Capital for new items | plants 70k, lines about 41k, offices 52k = **163k** | plants 215k, lines about 122k, offices 104k = **441k cumulative** |
| Existing upkeep as % of income (run-012 rate) | about 25 % | about 25 % |
| Margin after all upkeep, before construction | about 69 % | about 68 % |

**Tier I and II worked values (new, estimates; 900 per person per quarter, 03 rates).**

| Per quarter | Tier I, pop 100 (24 rooms) | Tier I, pop 250 (60 rooms) | Tier II, pop 400 (110 rooms, 30 floors) |
|---|---|---|---|
| Recurring income | 90,000 | 225,000 | 360,000 |
| Consumption (power 45, water 30 per room) | 1,800 | 4,500 | 8,250 |
| Line cells upkeep | 600 | 580 | 900 |
| Plants upkeep | 0 (starter waiver) | 0 (starter waiver) | 5,000 (second power plant adds 1,800 near the end) |
| Cleaning Crew (existing) | 0 | 0 | 2,400 |
| Maintenance room (02 pricing, 2 active seats) | 0 | 0 | 1,200 |
| **Total** | **2,400 = 2.7 %** | **5,080 = 2.3 %** | **17,750 = 4.9 %** (5.4 % with the second plant) |
| Without the plant waiver | 7,400 = 8.2 % | 10,080 = 4.5 % | no change |
| New money only (excl. Cleaning Crew) | 2.7 % | 2.3 % | 15,350 = 4.3 % |

Reading: the plant waiver matters most in the first quarter, when the tower is small and a fixed 5,000 would be 8 % of income. Without it the tier I band (up to 5 %) fails for towers under about 200 people. From tier II the share is 4 to 5.5 %, above the old "up to 2 %" because plants now run for the whole of tier II. Cash impact at tier II is small: 17,750 is about 5 % of recurring income and the 150k grant is still paid. The tier III table below stays valid because plants and lines were already running; its capital row now reads as "cumulative since tier I" and the second power plant (40,000 to 45,000) is the main new item at tier II.

Reading (tier III): the new lines cut recurring margin by 5 to 6 points; margin stays about two thirds of income. Capex of 163k at tier III is about 40 k per quarter over the four tier III quarters (10 to 15 % of that window's build spend) and 41 % of the 400k grant. The tier V total is under a quarter of one late-game build wave (run-012 q18 construction 1.88M).

**Sink question (open, not approved as balanced):** these costs are real but small; run-012 funds reach 19M at q28 and nothing here caps that. Utilities and maintenance scale with tower size, not with wealth, so they do not drain a rich late tower. This is an existing problem the design does not worsen or solve. Sinks that can run out: the catalog (all facilities built). Decision for the director, outside this spec.

## 8. Re-balance flags and balance bot changes

Must re-balance or re-confirm:
0. **Tier I and II early cash (new, blocking).** Re-run run-011 style bots and run-014 mixed at **both** `start_funds` 1,000,000 and 2,000,000 with the starter core on and off, 3 seeds. Pass: II award within +1 quarter of the baseline for that start funds, no `negative_funds`, q3 closing funds at least 80 % of baseline, no population loss from unwired rooms (bot wires every room it places). If 1M fails with the starter core, raise the free riser from 8 floors to 12 or make branch cells free in tier I before touching prices. Also: the old baselines (II q1) were made at 1M, so a 2M start moves every award quarter (C-1), so the R7 baseline must be taken at whichever start funds is final.
1. **Tiers III to V pacing**, especially q4 to q9 cash. Pass criteria: award quarters within +1 of run-013/014 (II q1, III q4, IV q14, V q18, Landmark q19); no `negative_funds`; closing funds at q8 at least 70 % of the current value.
2. **Landmark population margin (8 %)**. Utilities must not remove rentable floors or add unrented gaps; a bot that starves a floor of power must not lose population. Re-run with at least 3 seeds (only seed 20261217 exists).
3. **m6 FD1 and `plant_fuel_cost`**: day length constant (section 5); decide if a Power Plant makes the Plant Room redundant (recommendation: Plant Room remains the only thing that prevents a whole-tower cut; the plant failing locally is a different event).
4. **Cleaning Crew scope** (D4): if the widened scope needs more crews per floor, upkeep rises; the bot's crew count must be recounted.
5. **Content/Wait gates**: stress from outages is event-flagged and excluded (m6 11), so no gate change; confirm.
6. GDD s9 ("costs: construction, upkeep, lift cars") gains utility lines; s4 table gains the rooms.

Bot changes (`tools`/balance runner, not code by me):
- Start with the starter core; from the first room add trunk and branch for each new floor automatically (a room placed unwired counts as a bot error); build the second power plant when load nears `plant_cap`; add Internet Hub and Gas Plant at tier IV; add a second plant pair when floors exceed `plant_cap_floors`.
- Place Technical Maintenance Offices at 1 per 25 floors served (rounded up, `maint_floors_per_office` 25); keep the Cleaning Crew rule.
- New `quarters.csv` columns: `recurring_income`, `util_supply`, `util_infra`, `staff_maint`, `staff_clean`, `rebates`, `contractor_fees`, `util_share_pct`, `line_failures`, `unserved_facilities`, `n_power_plant`, `n_water_plant`, `n_internet_hub`, `n_gas_plant`, `n_tech_office`.
- Add `build:utility` and `utility_unserved` to the unmet reasons list.
- Re-run run-011 style (office, residential, hotel, mixed) and run-014 mixed, each with `event_rate_scale` 0 and 1, three seeds. Add a verdict check for `util_share_pct` inside the band above.
- Check that the bot still logs `gate_wait_s` and that post-tier-V metrics are not stale (run-014 open item).

## 9. Open choices [D]

**D1 Who pays utilities.** A owner absorbs (UT1) (recommended: simplest, no tenant meter, small number); B tenant "Utility fees" income line at about 3 % of rent (visible, offsets cost, adds a UI and a stress risk); C connected-premium rent (+5 % rent on connected offices, gas-connected restaurants), rewards drawing lines, risks making utilities a pure profit tool. D1 can be revisited after the first bot results.
**D2 Wages.** A inside the room's upkeep, split only in the report (recommended, matches Cleaning Crew and Security Post); B separate payroll line with its own hiring step (more simulation, conflicts with "no manual dispatch" spirit).
**D3 When utilities start.** SETTLED by Tsuda 2026-12-18: tier I for power and water, tier IV for gas and internet. The old options (tier III, free city stub, tier II) are closed; the free starter core in D8 takes over the role of the stub.
**D4 Cleaning variant.** A Cleaning Crew becomes the cleaning variant of the maintenance room, same price and upkeep, scope widened to common areas (recommended: no re-balance of existing runs, one fewer room); B new "Janitorial Office" alongside it (two rooms, more bot logic); C widen and raise upkeep to 3,000 (honest if scope doubles, needs a re-run).
**D5 No staff on site.** A automatic contractor after 240 minutes, 6,000 (recommended: no softlock, cost pushes the purchase); B outage lasts until a staffed office exists (harsh, possible softlock); C no unstaffed rule, failures only start once an office exists (no pressure to buy).
**D6 Ageing lines** (floated, unanswered): A not in the first version (recommended: it is an unbounded hidden sink that scales with tower age and clashes with "no twitch"); B ageing only raises failure rate after 20 quarters, repair cost 0 (cheap, readable); C ageing plus a paid "refit" at 5 % of line cost (extra sink for late towers, answers part of the open sink question; needs a UI).
**D7 Offices per height.** Economy assumes 1 technical office per 25 floors. If spec 02 sets coverage by radius or by lifts, restate this ratio and re-check the share bands.

**D8 Starter core (new).** A free Power Station and Water Pumphouse, a free riser to floor 8, plant upkeep waived while tier I; branches and any extension paid (recommended: costs the player 17k to 35k, safe at 1M and 2M, teaches drawing without a purchase decision first); B free plants only, paid riser (about 25k to 50k at 1M, borderline); C nothing free (fails at 1M, tolerable at 2M, the only choice that keeps the "build a plant" tutorial step). The starter plants have refund 0 so they cannot be sold for cash.
**D9 Which start funds.** The sim data says 1,000,000; the GDD says 2,000,000 and Tsuda quoted 2,000,000. This doc needs one value to re-run against (see section 8, item 0).

Registry candidates (need a yes): `power_plant`, `water_plant`, `internet_hub`, `gas_plant`, `technical_maintenance_office`, `util_rate_per_facility_q`, `wage_share`, `contractor_cost`, formulas `util_cost_quarter` (UT1), `outage_rebate` (OR1).
