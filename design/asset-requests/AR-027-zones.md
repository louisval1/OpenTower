# AR-027 hotel pilot

All x coordinates are native pixels from the left edge. Clean and dirty twins share anchors and masks. Both seats face the viewer. The slab starts at y=224.

| Sprite | Bed centre | Head side | Seat | Facing | Shower | Sink |
|---|---:|---|---:|---|---:|---:|
| `env_hotel_single_l1p1_256` | 70 | -1 (left) | 168 | front | 218 | absent |
| `env_hotel_single_l1p1_dirty_256` | 70 | -1 (left) | 168 | front | 218 | absent |
| `env_hotel_double_l2p1_384` | 297 | 1 (right) | 166 | front | 44 | 95 |
| `env_hotel_double_l2p1_dirty_384` | 297 | 1 (right) | 166 | front | 44 | 95 |

| 1× evidence | Main `_glow.png` | Bedtime `_glow_night.png` |
|---|---|---|
| [Single](../../production/qa/evidence/hotel_zones_single_l1p1.png) | Picture sconce, shower spot and floor pool | Reading light and nightstand lamp |
| [Double](../../production/qa/evidence/hotel_zones_double_l2p1.png) | Shower spot, brass pendant, both picture sconces and floor pool | Headboard reading light |

Each preview shows marked day, main only and bedtime only, then repeats for the dirty twin. Each lighting pass uses `day × (0.40, 0.44, 0.60) + mask × 0.60` clamped to 255. Neither room has a TV. The single window has no dedicated glow.

The single keeps the armchair in place of a sink. The double uses one wide bed. The open foreground is clear apart from the dirty towel and glasses. Counting all back-wall furniture toward the general 35% tall-prop limit would exceed it in both layouts.
