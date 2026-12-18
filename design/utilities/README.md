# Utilities, Services, Security and Shops: the master design

Status: DRAFT for Tsuda (producer, 2026-12-18). Design only, nothing is built. Detail docs: [BRIEF](BRIEF.md), [00 supply and demand](00-supply-demand-web.md), [01 utility lines](01-systems.md), [02 maintenance](02-maintenance.md), [03 economy](03-economy.md), [04 interface](04-ux.md), [05 art](05-art.md), [06 services](06-services.md), [07 security](07-security.md), [08 retail and food](08-retail-and-food.md), [09 build plan](09-build-plan.md) and [10 opening loan](10-loan-system.md) (start funds, repayment, credit rating, losing the building). Every number is a tunable starting value in a data file.

## The vision

In a tycoon game every room gives something and needs something. Offices need power, water and somewhere to eat lunch. Shops need customers walking past to pay their rent. Homes need groceries and a clean, safe hallway. When a need goes unmet, someone gets unhappy, the cause is shown in plain words, and the player fixes it by building the right thing in the right place. Nobody clicks to send a worker: the player hires staff, and they walk and ride the lifts where everyone can see them.

## The supply-and-demand web at a glance

| Who needs it | What they need | Who supplies it | If it is missing |
|---|---|---|---|
| Almost every room | Power and water | Power Station, Water Pumphouse, via drawn lines | The room cannot open |
| Restaurants | Gas | Gas Meter Room | The room still opens, but earns half |
| Offices, bank, electronics | Internet | Data Hub | The room still opens, but earns less |
| Office workers | Lunch, coffee | Snack Bar, Cafe, Coffee Stand, Bistro | Hungry workers, more stress, a little less rent |
| Residents | Groceries, daily shopping | Convenience Store, Grocery Market, Pharmacy and others | More stress, a "no groceries" complaint |
| Shops | Customers | Workers, residents, guests, visitors within reach | Quiet shop; later the tenant cannot pay rent |
| Floors and hotel rooms | Cleaning | Cleaning Crew | Scruffy floor, unhappy people |
| Lines and plants | Repair when they break | Maintenance Room staff | A slow, expensive outside contractor |
| Homes and offices | Safety | Security Desk, Security Post, cameras | A burglary and an upset tenant |
| Hotel guests, residents | Concierge, laundry, valet, parcels, bags | Service desks and rooms | Mild complaints, lower hotel rating |

One Shortage Report gathers all of these. Each row says what is short, who suffers, where, since when, and what to build.

## Utility lines: how the player draws them

Power and water come from plants in the basement. The player builds a Utility Shaft, draws a riser up through it, and then drags a branch along each floor under the rooms. A room is connected when a branch runs beneath it. Drags snap straight like floors and lifts; on a tablet each stroke has end handles and a Confirm button. Each utility has its own overlay, so unconnected rooms stand out. Power and water start at tier I (Tsuda, decided), so every new player draws lines from the first minutes. To ease them in, each new game starts with a free **starter core**: a Power Station and a Water Pumphouse, plus a riser up the first 8 floors, with plant upkeep waived while the tower is tier I. The player draws only branches, and in tier I a newly placed room offers to draw its own branch. Gas arrives later (tier IV) for kitchens and internet (tier IV) for offices. These two are "soft": a room without them still works, just worse, so a new tier never takes away income the player already has. The 6-day grace only covers saves migrated from before lines existed.

## Maintenance rooms and automatic dispatch

There is one Maintenance Room type, unlocked at tier II (faults cannot start before it is available). It has four trade seats: Electrician, Plumber, Gas Fitter and Network Technician. A seat is staffed and paid only once the tower has that kind of line, so a tower with power and water pays two people. When something breaks, the nearest free worker with that trade walks or takes the service lift there and fixes it on screen. A room covers about 20 floors; an optional, slower night duty worker covers nights. If no room covers the fault, an outside contractor comes after one game day and charges a stiff fee.

**The cleaning variant** is the existing Cleaning Crew. It keeps its hotel work and pest control, and it now also sweeps each occupied floor once a day. A floor left unswept for 2 days turns scruffy, and the people on it get mildly unhappy. The Crew grows from 2 to 4 cleaners, which matches what it already costs.

## Outages and events

Faults are rare, always come with a warning, and always end with a recorded outcome. A broken line knocks out power or water on a few floors. Tenants there are unhappy until a worker arrives; a slow fix costs the owner a small rebate. The existing power cut and Plant Room stay as they are. Ageing lines that fail more often were floated but never decided, so they are left out for now (see the key decisions).

## Services

Services are optional and never block a tier. The player places and pays them; the staff work on their own.
- **Concierge Desk** (lobby, tier III): sends visitors to the right shop, so they spend about 10 % more, and calms new arrivals.
- **Laundry** (back-of-house room): washes hotel linen faster, so hotel rooms turn over quicker, and takes residents' bags.
- **Valet Stand** (street lobby, needs a Car Park): parks cars, so the Car Park holds 25 % more and drivers stop giving up.
- **Parcel Room or Locker Bank**, and **Bell Desk** (a porter carries hotel guests' bags): these come later.

A missing or slow service produces a complaint from the people who need it.

## Security

The lobby gets small placeable items in 2 m slots: a Security Desk, an Info Kiosk, plants, benches and a sculpture. The Desk is the doorman: its guard turns some strangers away and catches some on the way out. The existing Security Post is the response team, and its guards finally appear and run to trouble. Burglaries are rare and get a little more likely as the tower gets richer. An intruder always enters through the lobby. Cameras in hallways and stairwells, door locks, alarms and patrol routes either put burglars off or spot them sooner. A robbed tenant is upset for days, neighbours worry, and a second robbery within 12 days drives the tenant out. Optional insurance softens the owner's bill, but the real cost of crime is unhappy tenants.

## Retail and food variety, available early

The Snack Bar is no longer alone. Tier I adds a Coffee Stand and a Convenience Store. Tier II adds a Cafe, Florist, Salon and Barber, and Pharmacy, which makes 7 choices inside the first hour. Tier III adds a Bookshop and Grocery Market beside the Bistro and Boutique (clothing). Tier IV adds a Bank, Gym, Fine Dining, a Furniture Showroom and an Electronics Store. One lunch seat feeds about 3 workers, and the overlay marks "hungry floors". Residents empty a pantry over a couple of days and shop in the evening. Later, each shop gets a tenant who pays rent only while enough customers come in. A shop that struggles warns the player a quarter before its tenant leaves.

## Economy and costs

All running costs together should take about 2 to 5 % of income at tier I (plants are free and upkeep-free), 3 to 6 % at tier II, 4 to 7 % at tier III and 6 to 10 % at tier V. A hard cap of 12 % covers everything in this design. With power and water at tier I, line capital now lands in the first two quarters: about 17,000 to 35,000 for branches with the free starter core (1 to 3.5 % of a 1,000,000 start, 1 to 2 % of 2,000,000), and about 135,000 to 165,000 cumulative by tier III including the second power plant and maintenance rooms. This is an estimate, not bot-tested: the early-cash result depends on the start funds (the data file still says 1,000,000, the GDD says 2,000,000; see 03 section 1). Services cost under 1 % of income. Expected crime losses are under 100 per quarter. A shop pays back its build cost in about 8 quarters; an office takes about 3.6. Wages sit inside room upkeep (600 per seat, 750 per guard), shown on one "Staff" Finance line. No number is bot-tested yet; every stage must pass a bot run before it ships.

## Interface

A new Utilities tab holds the lines, the plants and the maintenance rooms. Food and Shops become two tabs. The lobby items go in a Lobby group. The tower report gains a Shortages tab. A maintenance dashboard opens with the M key and shows who is working where. Outages are calm warnings, urgent only when nobody can fix them; the game never auto-pauses. Touch and mouse work the same.

## Art needs

The utilities need about 230 files: plants, the shaft, line pieces, junction boxes, fault effects, maintenance rooms and staff (Electrician, Plumber and others). The shops need 35 images across three waves. Services and security add desks, a laundry room, a valet stand, cameras, an intruder figure and staff sheets. All Glossy 3D, invented shop names, a pilot image first in each wave.

## Build stages

Full detail in [09](09-build-plan.md); each stage is playable on its own. **A** fixes (guards finally appear), **B** Shortage Report, **C** early shops, **D** power and water lines (tier I, with the starter core), **E** maintenance and cleaning rounds, **F** gas and internet, **G** later shops and shop rent, **H** concierge, laundry, valet, **I** security and cameras, **J** parcels and bell desk. A can start now; B onward waits for the regression suite and the balance re-run already on the roadmap.

## Conflicts between the detail docs, and how they are resolved

1. **Utility unlock**: 01 said tier II, 03 tier III. **Decided by Tsuda: tier I** for power and water, tier IV for gas and internet. Cash pressure is handled by the free starter core, not by a later unlock. Key decision 1 (settled).
2. **Contractor**: 02 said one day and 800, 03 four hours and 6,000. Adopted 02's timing and 03's price; each doc owns its domain.
3. **Coverage**: adopted 02's 20-floor radius; the dashboard shows travel time (04); 03 re-checks costs at 1 room per 20 floors.
4. **Names**: 01's plant ids and 02's `maintenance_room` win over 03's names.
5. **Concierge**: tier III (07) at 8,000 (06). **Lobby**: one 2 m slot model.
6. **Hash slots**: 01 and 07 both claimed 16 to 19, already used by the Transit Hub and Sky Garden. Adopted the new table in 09, with a duplicate-catching test.
7. **Quarter length**: it is 2 days now; everything reads the one data value. A code bug that halves event rates is fixed in Stage A.
8. **Retail**: 08's catalogue replaces 00's sketch (Grocer = Grocery Market, Restaurant = Fine Dining).
9. **Cleaning Crew**: hotel rooms, floor rounds, linen carry and pests only; 4 cleaners.
10. **Art requests**: retail keeps AR-024; utilities become AR-025 to AR-028.
11. **Happiness**: unhappiness counts if the player could have built it away, except during a pinned emergency.

## Key decisions for Tsuda

1. **When do utility lines start?** DECIDED (Tsuda, 2026-12-18): tier I for power and water, tier IV for gas and internet. Numbering of the list below is unchanged because other docs cite it.
2. **What does a missing line do?** Power and water stop a room; gas and internet only slow it (**recommended**). Or all four stop a room, or all four only slow it.
3. **Ageing lines?** Out of v1, revisit after playtests (**recommended**); or old lines fail more often; or ageing plus a paid refit.
4. **Do hungry workers "work worse"?** A small rent loss of up to 15 % that grows with the shortage (**recommended**, because it is what you described), or more stress only.
5. **Do shops pay rent only when they have customers?** Yes, switched on once the bots prove it is fair (**recommended**), or yes from day one, or never.
6. **How do we draw lines?** Straight drags, riser then branches, with an optional suggested route (**recommended**); or tap source, tap room, and the game draws it.
7. **One maintenance room or one per trade?** One room with trade seats (**recommended**), or a separate room per trade.
8. **What if nobody can fix a fault?** An outside contractor after one game day with a stiff fee (**recommended**), or the fault stays until you build a room.
9. **Does crime count toward tenant happiness and evaluations?** Yes (**recommended**, the happiness loop you asked for), or treat it as an excused event.
10. **How many services?** Five, phased: concierge, laundry and valet first (**recommended**), or only those three.
11. **How are new players eased into lines at tier I?** A free starter core (both plants, 8-floor riser, plant upkeep waived in tier I) plus tier I auto-branch for new rooms (**recommended**); or free plants only; or fully paid with only the tutorial assist. Also open: build stage order C before D (**recommended**) or D before C (see 09). Details in 01 section 12 and 03 section 9 (D8).
