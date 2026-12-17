# AR-002: Tier I facilities: Office Suite, Apartment, Snack Bar

- **Status:** delivered
- **Intended use:** the first rentable facilities (M1), seen in cross-section with furniture.
- **Dimensions:** Office Suite 9 m (288 px), Apartment 14 m (448 px), Snack Bar 12 m (384 px); all 112 px tall (one floor above the slab).
- **Grid footprint:** width as listed × 1 floor
- **Perspective:** 2D side-view cross-section, straight on (GDD §12)
- **Color palette:** GDD §12; signal amber `#F2B33D` only for highlights that mean "interactive"
- **Transparency:** back wall opaque; separate furniture layer with alpha
- **File format:** .png (sRGB)
- **Deliver to:** assets/sprites/facilities/
- **Variants / states:** vacant, occupied-day, occupied-night for each
- **References (original only):** real-world modern offices, flats and snack counters; no other games' art
- **Notes:** leave the bottom 8 px clear of furniture so people sprites read in front.

- **Delivery:** 18 sRGB PNGs. Vacant layers use the day wall and transparent furniture. Occupied lighting changes on the wall layer. Checked all composites and 8 px clearance.
