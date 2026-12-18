# Utilities 08: Retail and Food (shop catalogue, tenant footfall loop, daily needs)

Status: DRAFT for director review (game-designer, 2026-12-18). Design only, nothing built. Open choices are **[D]** (section 9).
Director Tsuda: the Snack Bar is the only food and "not even a shop"; wants restaurants, clothing, furniture and more; shops need clientele to pay rent; one lunch counter per floor leaves people unfed.
Read: BRIEF, `facilities.json`, `neighbours.json`, `rent_levels.json`, `prestige_tiers.json`, GDD s4 s5 s8 s9, m5-tier3, tier-iv-v-rooms, realism-density-economy, run-014, 06 (first 60 lines), 03 (grep). Not read: 02, 04, 05, 07, m4. No code run.
**Data wins over older specs:** `facilities.json` bistro is 10 seats, price 72 (m5 text said 40, 36); a quarter is 2 sim days.

## 1. Overview and fantasy

A street of shops you place, real people walk to, and whose **tenants pay you only while footfall keeps them alive**. One footprint per type (GDD s4); skins are art variants. Pillars: "feels real" (queue at the counter), "no twitch pressure" (a failing shop warns a quarter ahead), complaints name a fixable cause. MDA: Fantasy, Expression, Challenge. SDT: Autonomy (any mix viable), Competence (ghost forecast, footfall bar). Optional: no shop blocks a tier (protects the 8 % Landmark margin, run-014).

## 2. Catalogue

Tabs: **Food** (id `food`, renamed from "Food and Shops") and new **Shops** (id `shops`) **[D1]**. All `floors: "any"` except where noted. Numbers are defaults in data. `price` = what the player collects per served visit (turnover rent). `be` = tenant break-even visits per quarter (section 4). `cap/h` = served per hour at full use. Customers: W worker, R resident, G hotel guest, V visitor, P passer-by (lobby crossing, ground-floor shops only).

| Id | Tier | W x H | Cost | Upkeep/q | Price | cap/h | be | Customer, window, reach (floors +-) |
|---|---|---|---|---|---|---|---|---|
| `coffee_stand` | I | 6 x 1 | 6,000 | 250 | 30 | 40 | 33 | W arrival 07:00-09:00 and 15:00 break, P. Reach 4 (lobby best) |
| `snack_bar` (exists) | I | 12 x 1 | 12,000 | 400 | 60 | 12 | 32 | W lunch 12:00-13:30. Reach 5 |
| `convenience_store` | I | 10 x 1 | 9,000 | 350 | 28 | 30 | 53 | R evening 17:00-21:00, W, G. Reach 8 |
| `cafe` | II | 16 x 1 | 22,000 | 700 | 48 | 20 | 72 | W lunch overflow and 15:00, G breakfast 07:00-10:00, R brunch weekends. Reach 6 |
| `florist` | II | 6 x 1 | 7,000 | 200 | 30 | 15 | 36 | R, G, V; 16:00-19:00, weekends x1.5. Reach 10 |
| `salon_barber` | II | 10 x 1 | 14,000 | 500 | 55 | 4.5 | 41 | R, W (lunch), G; 09:00-19:00. 3 chairs, dwell 40. Reach 8 |
| `pharmacy` | II | 10 x 1 | 15,000 | 450 | 40 | 20 | 58 | R, W, clinic V; 09:00-19:00. Reach 8 |
| `bistro` (exists) | III | 20 x 1 | 24,000 | 1,200 | 72 | 12 | 58 | V, G, R; 11:30-14:00, 17:30-21:30. Whole tower |
| `boutique` (exists, the clothing shop) | III | 12 x 1 | 16,000 | 700 | 80 | 7 | 34 | V, R; 10:00-19:00, weekends x1.5. Whole tower |
| `bookshop` | III | 10 x 1 | 12,000 | 400 | 35 | 12 | 54 | V, R; 10:00-20:00. Whole tower |
| `grocery_market` | III | 20 x 1 | 24,000 | 800 | 45 | 60 | 84 | R big shop 17:00-20:00 and weekend mornings, W after work. Reach 12 |
| `bank_branch` | IV | 16 x 1 | 24,000 | 700 | 70 | 10 | 53 | W (office banking), R; weekdays 09:00-16:00. Reach 10 |
| `gym` | IV | 24 x 1 | 36,000 | 1,300 | 40 | 20 | 145 | W 06:30-08:00 and 17:00-20:00, R, G. Reach 10 |
| `fine_dining` | IV | 28 x 1 | 60,000 | 2,200 | 150 | 8 | 65 | V, G; dinner 18:00-22:00, weekends. Whole tower |
| `furniture_showroom` | IV | 30 x 1 | 50,000 | 1,400 | 300 | 12 | 26 | R within 3 days of move-in, V weekends. Whole tower |
| `electronics_store` | IV | 16 x 1 | 34,000 | 1,000 | 120 | 12 | 44 | V, R, W; 11:00-20:00. Whole tower |

Notes. Cost is about 1,000 per metre, like the Snack Bar. Restaurant ladder: Snack Bar, Cafe, Bistro, Fine Dining. Kitchens need gas (03); all shops need power; bank and electronics need internet. **Deferred:** daycare, arcade, department store **[D4]**. Cinema, Clinic, Event Hall, Car Park unchanged.
**Existing visit shops are already thin.** Bistro (`v_day` 9, price 72) grosses about 1,300 per quarter at pull 1.0 against 1,200 upkeep; Boutique about 960 against 700 (my arithmetic). They would fail the tenant test, so **they are exempt from tenancy until the visit model is re-based [D3].**

## 3. Which are early (first hour)

The first hour is about 6 quarters (a quarter is 2 sim days, about 10 real minutes), and the mixed bot earned tier II at q1 and tier III at q4 (run-014). So the first hour spans tiers I to III, and **all three tiers matter**.

| Tier | Pop gate | New shops | Cumulative food and shops |
|---|---|---|---|
| I | start | Coffee Stand, Convenience Store | 3 (was 1) |
| II | 30 | Cafe, Florist, Salon and Barber, Pharmacy | 7 |
| III | 120 | Bistro, Boutique, Bookshop, Grocery Market | 11 |
| IV | 400 | Bank Branch, Gym, Fine Dining, Furniture, Electronics | 16 |

Pacing: (a) nothing gates a tier; (b) the tier I-II set costs 73,000 against 1,000,000 start funds, upkeep about 2,350 per quarter, about 4 % of recurring income at pop 60 (03 rate about 900 per person per quarter, medium confidence); (c) Content risk handled by 5.7; (d) the mixed bot builds none, so run-014 awards must not move (gate test, section 9); add a "high-street" bot, 3 seeds.

## 4. Tenant and footfall loop

**4.1 Tenancy.** A placed shop room is leased by a tenant business (look: shuttered, then lit sign), taking `lease_up_days` 1 if forecast `H_fc` >= `lease_min_h` 0.6, else it waits (feed line "No tenant: low footfall forecast"). Reuses the office lease-up draw (SimHash slot `shop_lease`). Until a tenant arrives the room earns nothing and costs upkeep, same as a vacant office.

**4.2 Footfall.** Each person decides at the start of their window (SimHash slot `shop_need_<type>` per person per day) whether they want a type, with chance `p[type][pool]` (section 7). They pick the venue of that type with the lowest (trip minutes + queue minutes) inside `reach`, ties by uid. Workers keep the existing lunch rule (`lunch_trip_max_minutes` 40, `seat_wait_max` 15). If the chosen venue is full beyond the wait cap, the person tries the next nearest once; otherwise the visit is **lost** (`lost_no_venue` or `lost_full`), with the existing stress hit for lunch (`no_lunch_stress` 5) and +2 for other needs. Served visits `F_q` count per venue per quarter. Passers (P) = lobby crossings x `passer_rate` 0.05 on ground floor only.

**4.3 Tenant health.** `be = (upkeep + cost / payback_target_q) / price` with `payback_target_q` 8 (that is the be column), scaled by rent level income (low 0.75, high 1.30, from `rent_levels.json`). `H = F_q / be_level`. Rent paid: `visits x price x clamp((H - 0.5) / 0.5, 0, 1)`; so at H >= 1 full, at H 0.5 or below the tenant pays nothing ("arrears"). H < `leave_h` 0.4 for 2 quarters: tenant leaves, room vacant, re-lets by 4.1. At H = 1 the owner nets `cost / 8` per quarter (payback 8; office is 3.6, so retail is the slower, richer-mix investment); H = 2 about 2.7 quarters. Status colours: green H >= 1, amber 0.6-1, red < 0.6; grey under `min_samples_shop` 12 visits.

**4.4 Lunch rush.** Workers start lunch inside the 60-minute spread (base 720, span 60) and need 30 minutes, so a seat turns 3 times per rush: **1 seat serves 3 workers** (a Snack Bar of 6 seats feeds 18 workers, about 9 offices, one office floor). A coverage rule shows on the floor overlay: `lunch_cover = seats_in_reach x 3 / workers_in_reach`; under 0.8 the overlay marks "hungry floor". Unfed offices get stress (existing), the complaint "No lunch in reach" and a lower S_svc, with no new productivity stat **[D5]**. Overflow queues (max 2 x seats) then is lost. A shop on the office floor saves lift trips but meets the Office dislike (section 6).

**4.5 Feedback.** Ghost shows predicted `F_q` and `H_fc` ("31 visits of 58 needed, amber"). Inspector: footfall bar, wanted, served, lost, top reason ("nearest customers are 9 floors away"). Feed: "Coffee Stand: tenant leaves next quarter (footfall)". Power or gas out: closed, recorded as `closed_utility`, not counted as low footfall.

## 5. What kills a shop (and its recovery)

1. No customers in reach (wrong floor, no offices or homes within `reach`). Fix: move, or add residents or workers.
2. Footfall blocked: lift wait or unreachable floor (visitors fail to arrive, lost visits). Fix: lift or sky lobby.
3. Bad neighbours: `visit_mult_n` down to 0.70 (m5 FN2). Fix: shop-friendly cluster (section 6).
4. Utilities missing (03): closed.
5. Pests and dirt: food venues are a pest source if no cleaning coverage (m6 pests, Cleaning Crew widened in 02/06 as the cleaning variant); the venue's rating takes the hit, not rent.
6. Theft: `electronics_store` and `boutique` are the exposed types if 07-security defines shoplifting (not read; hook only).
7. **Content guard:** a shop joins `content_types` only after `content_grace_quarters` 2 as tenanted, and vacant shops are excluded, so a bad high street cannot sink a tier gate (Content gate 0.75 at V, bot margin about 0.17).

## 6. Neighbours (existing `neighbours.json` format)

Groups map ids to matrix keys; strengths are integers -2..+2, owner row to neighbour column, asymmetric on purpose. New group map entries: `coffee_stand`, `convenience_store`, `grocery_market`, `pharmacy`, `florist`, `bookshop`, `salon_barber` -> **`daily`**; `cafe` -> `snack_bar`; `fine_dining` -> `bistro`; `furniture_showroom`, `electronics_store` -> `boutique`; `bank_branch` -> `bank`; `gym` -> `gym`. Rule of the street: loud or smelly commerce is disliked by homes and offices (GDD s8); **daily-needs shops are liked by residents** **[D2]**.

| Owner row | New or changed entries |
|---|---|
| office | daily 0, bank +1, gym 0 |
| apartment | daily +1, bank 0, gym -1 |
| hotel | daily 0, bank 0, gym +1 |
| daily (new) | office +1, apartment +1, hotel +1, clinic +1, car_park +1, snack_bar +1, bistro 0, recycling_plant -2, event_hall -1 |
| bank (new) | office +1, boutique +1, recycling_plant -2 |
| gym (new) | hotel +1, apartment +1, office +1, clinic +1, event_hall -1, recycling_plant -1 |
| snack_bar | daily +1 |
| bistro | daily +1, gym 0 |
| boutique | daily 0, bank +1 |
| clinic | daily +1 (pharmacy cluster) |

Intent: the best food floor is next to offices but one gap away (weight 1.0 same floor near, drops to 0.5 beyond 12 cells); a "high street" of boutique + bistro + bookshop + cinema gains likes (visit +8 % per like, cap +16 %); recycling plant stays the universal enemy. Active from tier III per `active_from_tier`, so tier I-II shop placement has no neighbour effect.

## 7. Resident daily needs (grocery loop) and demand table

Each resident carries a `pantry` meter 0-100, start 60, `pantry_decay_per_day` 25. Below `pantry_trip_below` 40 they want a food trip at evening window 17:00-21:00 (or weekend morning). **Convenience Store** refills `convenience_refill` 40 (small basket, 28); **Grocery Market** refills 100 (45). **Parcel Room Cold Store** (06 L3) delivers `cold_store_refill` 50 and saves a trip. Pantry 0: stress +`hungry_stress` 4 per day, complaint "No groceries in reach", never evicts alone (red-twice rule only). Visible: bags carried through the lift lobby, evening queues at the till. Floors above `reach` 12 of any food shop fall through to the complaint, a real pressure to place a store mid-tower.

Other needs follow the same shape (pantry-like chance per day, no meter): health (Pharmacy 0.12), grooming (Salon 0.10, one per 10 days), flowers (Florist 0.08), books (Bookshop 0.06), banking (Bank 0.10 workers, 0.05 residents), gym (0.18 workers, 0.20 residents), furniture (0.5 per new resident within 3 days of move-in). Chances `p[type][pool]` live in `assets/data/shops.json`; worker lunch 0.8 snack bar and cafe combined, coffee 0.5.

## 8. Variants, art request, rename plan

**Variants (Tsuda wants several per type).** Skins share the footprint; the variant is an index on the placement (existing rule). Counts: coffee_stand 2, convenience 3, cafe 3, florist 2, salon 3 (salon, barber, nails), pharmacy 2, bookshop 2, grocery 3, bank 2, gym 2, fine_dining 2, furniture 3 (sofas, beds, kitchens), electronics 2, boutique 3 -> 5 (menswear, shoes, bags, kids), bistro 3 -> 4. **New images: 35** (34 type skins + 1 shared "vacant" shutter). Seated types need `seat_anchors` and `seat_facing` per skin (cafe, fine_dining, salon, gym, bistro).
**Art request AR-024, three waves (like AR-009/010):** wave 1 tier I-II (coffee, convenience, cafe, florist, salon, pharmacy: 15 images); wave 2 tier III (bookshop, grocery, boutique +2, bistro +1, shutter: 9); wave 3 tier IV (bank, gym, fine dining, furniture, electronics: 11). Glass shopfront at the room's `width_px`, invented shop names (no real brands), lit and unlit sign state for day-night glow, 4 small props (tray, bag, bouquet, cup).
**Rename plan (ids stay stable for saves, `neighbours.json`, `room_variants.json`, `env_snackbar_*` files, tests; names are data only):** `snack_bar` stays **Snack Bar**. "Lunch Counter" was Tsuda's description of the job, which Snack Bar, Cafe and (from III) Bistro now share. Boutique keeps id and name as the clothing shop, skins captioned by what they sell. Tab `food` shows "Food", new tab `shops` "Shops" **[D1]**. Rejected: displaying `snack_bar` as "Lunch Counter" (it serves all day).

## 9. Tunables, acceptance, decisions

**Tunables** (`assets/data/shops.json`, per-type fields in `facilities.json` `sim`): `payback_target_q` 8 (curve, range 5-14), `lease_min_h` 0.6, `lease_up_days` 1, `leave_h` 0.4, `leave_quarters` 2, `arrears_floor` 0.5, `passer_rate` 0.05, `lunch_cover_warn` 0.8, `queue_max_mult` 2, `pantry_decay_per_day` 25, `pantry_trip_below` 40, `hungry_stress` 4, refill values, `p[type][pool]` table, `min_samples_shop` 12, `content_grace_quarters` 2. Feel: queue max, `seat_wait_max`. Gate: tier per shop, `reach`.

**Acceptance (functional).** (1) Each type has one fixed footprint and tier in data; none is drag-sized. (2) With tenancy on, an unvisited shop pays 0 at H <= 0.5 and full at H >= 1 (unit test, worked example: snack bar F_q 32, price 60, be 32 -> 1,920). (3) Tenant leaves after 2 quarters under 0.4 and the room re-lets by hash, deterministic 1x vs 10x. (4) Shop with power or gas out records `closed_utility` and is not billed as low footfall. (5) 18 workers, 6-seat snack bar: lunch_cover 1.0, no lost lunches; 36 workers: cover 0.5, hungry-floor flag and complaint. (6) Resident pantry decays 25 per day and 60 -> trip at day 1, refills as table; pantry 0 adds 4 stress, never evicts. (7) Neighbour rows load; `daily` next to apartment gives L > 0. (8) **Balance gate:** with `shop_tenancy.enabled` false and no new shops built, run-014 mixed bot awards are unchanged (II q1, III q4, IV q14, V q18, Landmark q19); with a high-street bot, 3 seeds, awards no later than +2 quarters and Landmark population margin stays >= 8 %.
**Experiential (playtest).** A new player sees at least 3 food or shop choices in the first 5 minutes; understands in one sentence why a shop is amber; a 15-office floor with one Snack Bar visibly queues at noon; adding a Cafe visibly relieves it.

**Open choices.**
- **[D1] Tabs.** (a) split Food and Shops (recommended, 16 items would crowd one tab); (b) one tab.
- **[D2] Do residents like daily-needs shops nearby?** (a) yes for `daily` group only, GDD s8 reworded (recommended); (b) all commerce stays disliked, so groceries cost stress.
- **[D3] Existing visit shops and tenancy.** (a) exempt until the visit model is re-based, then re-price Bistro, Boutique, Cinema family (recommended); (b) apply now and accept vacancies; (c) raise their prices about 3x now.
- **[D4] More types.** (a) none now, daycare and arcade as a later wave (recommended); (b) add daycare (tier III, 20 x 1, W 07:30-09:00 and 16:30-18:00) and arcade now.
- **[D5] Hungry offices.** (a) stress and S_svc only (recommended, no new stat); (b) hungry office rent x0.95; (c) productivity stat (new system, not recommended).
- **[D6] Tenancy on the Snack Bar.** (a) behind a flag, default off until the high-street bot run passes, then on (recommended); (b) on from day one.
- **[D7] Rent model.** (a) turnover rent per visit with arrears as here (recommended); (b) fixed rent per quarter paid only if H >= 1 (simpler, harsher, cliff).
