# QA evidence and cloud screenshots

Real rendered screenshots work in the cloud container with no GPU (lavapipe software Vulkan
under xvfb, a few seconds to about 2 minutes per still). After `godot --headless --import`:

```bash
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" \
  godot --path . --windowed --resolution 1280x720 --rendering-driver vulkan \
  --write-movie /tmp/shots/x/f.png --quit-after 120 res://src/main.tscn -- --evidence-title
```

Then read the last frame PNG. `--evidence-*` user args (after `--`) are handled in `src/main.gd` and put
the game into a known state deterministically; add one per state a capture needs. Keep the retained
screenshot here in `production/qa/evidence/`.

The cloud browser has no WebGL, so the Web build cannot be screenshotted there.

- `evidence/boot-title-cloud-capture.png`: first cloud capture of the boot scene (2026-12-17).
- `evidence/m1-tower-view-cloud-capture.png`: milestone 1 tower view, HUD and floor ghost (`-- --evidence-tower`, 2026-12-17).
- `evidence/m2-people-cloud-capture.png`: milestone 2 people in the 08:30 rush with clock/speed/population top bar (`-- --evidence-people`, 2026-12-17).
- `evidence/m2-quarter-toast-cloud-capture.png`: quarter settlement toast (`-- --evidence-quarter`, 2026-12-17).
- `evidence/m2-stairs-queue-cloud-capture.png`: 4-floor all-office tower, 8 people queuing at the single ground-floor stairs at Day 2 08:59 (`-- --evidence-queue`, 2026-12-17).
- `evidence/m2-red-facility-cloud-capture.png`: Office Suite red after the ground-floor stairs are bulldozed, inspector line shows "top cause: failed trips" (`-- --evidence-red`, 2026-12-17).
- `evidence/m3-lifts-cloud-capture.png`: 25-floor tower with a 5-car shaft at the 08:30 rush, cars with door and occupancy indicators, queue counts at the lobby stop, overlay off (`-- --evidence-lifts`, 2026-12-17).
- `evidence/m3-lift-overlay-cloud-capture.png`: same state with the lift wait overlay on, lobby floor red with letter and hatching (`-- --evidence-lift-overlay`, 2026-12-17).
- `evidence/m3-lift-editor-cloud-capture.png`: lift editor docked right for the 5-car shaft in the 25-floor tower, paused at 08:30, panel below the top bar and above the build bar, stop list scrolls (`-- --evidence-lift-editor`, 2026-12-17).
