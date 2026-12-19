# Missing build-card icons (QA-PLAYTEST6 bug 2)

No delivered art exists for these cards. They draw a procedural vector glyph
(`BuildCard.fallback_glyph`) until the glossy icons arrive. Expected files:
`assets/sprites/glossy/ui/ui_btn_build_<name>_{normal,hover,disabled}_64.png`, plus a
`GLOSSY_NAMES` entry in `src/ui/hud.gd`.

| Facility id | Suggested name | Fallback glyph |
|---|---|---|
| power_station | power_station | lightning bolt |
| water_pumphouse | water_pumphouse | droplet |
| utility_shaft | utility_shaft | shaft box |
