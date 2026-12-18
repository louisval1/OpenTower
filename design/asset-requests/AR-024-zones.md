# AR-024 pilot zones

Coordinates are pixels from the left edge at native resolution. Each couch has one central interaction point and faces the viewer. The kitchen point falls between sink and hob. The slab starts at y=224.

| Sprite | Bed x | Head side | Couch x | Facing | Kitchen x | Shower x |
|---|---:|---|---:|---|---:|---:|
| `env_apartment_l2p1_896.png` | 307 | -1 (left) | 87 | front | 595 | 861 |
| `env_condo_l3p1_512.png` | 391 | 1 (right) | 134 | front | 239 | 42 |

| Room | Main `_glow.png` | Bedtime `_glow_night.png` |
|---|---|---|
| [Apartment preview](../../production/qa/evidence/homes_zones_apartment_l2p1.png) | Two coral pendants, cloud pendant, kitchen strip and floor pools | Gold nightstand lamp and landscape TV |
| [Condo preview](../../production/qa/evidence/homes_zones_condo_l3p1.png) | Shower downlight, paired brass pendants, kitchen strip and floor pool | Brass bedside floor lamp only (no TV) |

Each preview stacks marked daylight, main only and bedtime only at 1×. Each night row uses `day × (0.40, 0.44, 0.60) + mask × 0.60` with RGB channels clamped to 255.
