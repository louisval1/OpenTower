# SimHash slot registry

Source: `design/utilities/09-build-plan.md` section 2.1. Guarded by `tests/unit/sim/hash_slot_registry_test.gd` (fails on a duplicate). Each slot stays in its owner's data file. `design/registry/entities.yaml` has no section that fits (entities, items, formulas, constants), so the table lives here.

| Slots | Owner | Use |
|---|---|---|
| 7 | hotel booking | `simulation.json` `booking_slot` |
| 8, 9 | visits | count, jitter (`visits.hash_slots`) |
| 10 | M5 | 8 to 10 range |
| 11 to 15 | M6 events | roll, target, response, schedule, capsule (`events.json`) |
| 16 | Transit Hub | `endgame.json` |
| 17 | Sky Garden | `endgame.json` |
| 18, 19 | reserved | endgame growth, do not use |
| 20 to 23 | 01 lines | fault roll, fault target, duration and outcome, strain (only if ageing is adopted) |
| 24 to 27 | 07 security | burglary roll, target, detection and desk, loot and vacate |
| 28 to 32 | 06 services | demand for concierge, laundry, valet, parcel, bell |
| 33, 34 | 08 shops | 33 `shop_need` (uid = person, day x 64 + type index), 34 `shop_lease` |
| 35 to 39 | reserved | shared trips if ever needed |
| 7101 | first move-in jitter | `simulation.gd` `SLOT_MOVE_IN` |
| 7919 | departure jitter | `sim_config.gd` literal |
