# Day vs night frame cost -- software GL capture (2026-12-17)

**These are llvmpipe (CPU software Vulkan under xvfb, 1280x720) numbers, not web GPU numbers.** Frame wall time
here is dominated by CPU rasterisation of fills and shaders, so it over-states fill-rate cost and says nothing
about WebGL driver or GPU behaviour. Spec: `design/quick-specs/day-night-lighting.md` section 4.

Method: a temporary `--script` harness (kept outside the repo, deleted) loads `res://src/main.tscn` with
`--evidence-daynight=HH:MM` (paused, 39-placement evidence tower, wide zoom), skips 60 warm-up frames, then records
200 frames of `Time.get_ticks_usec` deltas and `RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME`. 4 interleaved runs per
variant, vsync off. Variants: 12:00; 21:00; 21:00 with GlowLayer hidden; 21:00 with SkyBackdrop hidden.

| Variant | Mean frame ms (4 runs) | Draw calls/frame |
|---|---|---|
| 12:00 day | 14.57 (13.94-15.55) | 155 |
| 21:00 night | 13.92 (13.07-14.58) | 85 |
| 21:00, glow hidden | 13.02 (12.56-13.48) | 83 |
| 21:00, sky hidden | 11.56 (11.12-11.99) | 84 |

Run-to-run spread is about 0.7 ms, larger than the effect being measured.

| Budget | Measured | Verdict |
|---|---|---|
| Night minus day <= 0.5 ms | -0.65 ms (night faster) on llvmpipe | INCONCLUSIVE. Not a pass for web: night has fewer people on screen (155 vs 85 draw calls), which masks the cost, and software fill is not GPU cost. |
| Glow draws <= ~80 | 15 lit glow rects visible (39 glow-capable placements); batched to about 2 GL draw calls (85 vs 83 with glow hidden) | PASS, with margin of 5x on logical draws. Not stressed to 60 visible lit rooms. |
| Glow texture memory <= 6 MB | 1.36 MB (1,425,408 B): placeholders 384x480 and 768x224 RGBA8, built once per size | PASS for placeholders. Risk: each distinct room size adds w*h*4 (about 0.7 MB for the two sizes seen), so about 8 distinct sizes would hit 6 MB. Real masks (AR-011) must be re-measured. |

Isolated costs on llvmpipe (indicative only): glow layer about +0.9 ms, sky backdrop about +2.4 ms (full-screen
shader rasterised on CPU; a GPU would be far cheaper). While the clock is paused the glow node does not redraw at
all; script-side redraw cost while time runs was not measured.

## Still needed: real in-browser measurement
- Web export (gl_compatibility) on the reference browser and GPU, 60 rooms visible, night versus day with the same
  population on screen, GPU frame time (browser performance trace or `RenderingServer` frame-time monitors), time running
  so glow redraws and fades are included.
- Real `_glow.png` masks and their decoded memory, plus a tower with many distinct room sizes.
- Sky shader cost on a GPU, and fill cost of additive glow at full-screen zoom (zoom 0 and closest zoom).
