# AR-024 apartment zones

Coordinates are pixels from the left edge at native resolution. Each couch has one central interaction point facing the viewer. Kitchen points fall between sink and hob. The slab starts at y=224.

| Sprite | Bed x | Head side | Couch x | Facing | Kitchen x | Shower x |
|---|---:|---|---:|---|---:|---:|
| `env_apartment_l1p1_896.png` | 92 | -1 (left) | 405 | front | 676 | 840 |
| `env_apartment_l1p2_896.png` | 773 | 1 (right) | 440 | front | 220 | 46 |
| `env_apartment_l2p2_896.png` | 349 | -1 (left) | 819 | front | 614 | 50 |
| `env_apartment_l3p1_896.png` | 83 | -1 (left) | 499 | front | 334 | 850 |
| `env_apartment_l3p2_896.png` | 677 | 1 (right) | 225 | front | 491 | 858 |

| Room | Main `_glow.png` | Bedtime `_glow_night.png` |
|---|---|---|
| [Rocket studio](../../production/qa/evidence/homes_zones_apartment_l1p1.png) | Green pendant, brass sconce, kitchen strip and floor pools | Gold bedside lamp |
| [Guitar studio](../../production/qa/evidence/homes_zones_apartment_l1p2.png) | Two brass sconces, kitchen strip and floor pools | Gold bedside lamp |
| [Telescope apartment](../../production/qa/evidence/homes_zones_apartment_l2p2.png) | Two gold pendants, green sconce, kitchen strip and floor pools | Gold bedside lamp and landscape TV |
| [Artist apartment](../../production/qa/evidence/homes_zones_apartment_l3p1.png) | Paper pendant, coral desk lamp, kitchen strip and floor pools | Gold bedside lamp |
| [Music apartment](../../production/qa/evidence/homes_zones_apartment_l3p2.png) | Six track lights, kitchen strip and floor pools | Globe bedside lamp |

Each preview stacks marked daylight, main only and bedtime only at 1×. Night rows use `day × (0.40, 0.44, 0.60) + mask × 0.60` with RGB channels clamped to 255.
