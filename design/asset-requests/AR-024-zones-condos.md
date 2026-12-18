# AR-024 condo zones

Coordinates are native pixels from the left edge. Each sofa has one central seat point facing the viewer. Kitchen points fall between the sink and hob. The slab starts at y=224.

| Sprite | Bed x | Head side | Couch x | Facing | Kitchen x | Shower x |
|---|---:|---|---:|---|---:|---:|
| `env_condo_l3p2_512.png` | 79 | -1 (left) | 203 | front | 324 | 463 |
| `env_condo_l3p3_512.png` | 266 | -1 (left) | 390 | front | 119 | 41 |
| `env_condo_l3p4_512.png` | 363 | 1 (right) | 108 | front | 214 | 467 |

| Room | Main `_glow.png` | Bedtime `_glow_night.png` |
|---|---|---|
| [Bonsai preview](../../production/qa/evidence/homes_zones_condo_l3p2.png) | Paired brass pendants, floor pool, kitchen strip and shower downlight | Brass dome bedside sconce |
| [Globe bar preview](../../production/qa/evidence/homes_zones_condo_l3p3.png) | Staggered brass pendants, floor pool, kitchen strip, picture light and shower downlight | Swing-arm bedside lamp |
| [Telescope preview](../../production/qa/evidence/homes_zones_condo_l3p4.png) | Staggered brass pendants, floor pool, kitchen strip and shower downlight | Vertical bedside sconce |

None of these condos has a TV. Previews stack marked daylight, main only and bedtime only at 1×. Each night row uses `day × (0.40, 0.44, 0.60) + mask × 0.60` with RGB channels clamped to 255.
