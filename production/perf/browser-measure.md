# OpenTower web performance, real GPU browser (2026-12-17)

## Build measured

The live site moved during the session (several merges to main redeployed Pages).

- **5082ebe** (the requested commit): live from 12:26:27 UTC (`index.pck` Last-Modified). All three large-tower runs of table B used it.
- **b40c15a** (main after #53, #54, #51, #55; `index.pck` Last-Modified 12:31:53 UTC, still live after the runs): all six runs of table A. #53 batches people draws.

Commit mapping is by matching Last-Modified to the GitHub Pages deployment list; the build does not expose its hash.

## A. b40c15a (latest)

Large tower = `--evidence-lifts` (lobby + 25 floors of offices, one 5-car shaft, population 900).
Small tower = `--evidence-people` (lobby + 10 floors, population 72). 30 s window per run.

| Metric | Large 1x | Large 3x | Large 10x | Small 1x | Small 3x | Small 10x |
|---|---|---|---|---|---|---|
| Frame time mean (ms) | 7.77 | 7.72 | 7.87 | 7.67 | 7.57 | 7.68 |
| Frame time p95 (ms) | 8.6 | 8.6 | 8.7 | 8.6 | 8.6 | 8.6 |
| Frame time p99 (ms) | 15.1 | 14.8 | 15.4 | 8.7 | 8.7 | 8.7 |
| Frame time max (ms) | 24.9 | 22.9 | 54.1 | 9.6 | 9.3 | 22.0 |
| Frames over 25 ms | 0 | 0 | 1 | 0 | 0 | 0 |
| Main-thread time in frame callback, mean / p95 (ms) | 5.9 / 8.4 | 5.4 / 8.3 | 6.0 / 9.3 | 2.9 / 4.4 | 2.9 / 4.5 | 3.2 / 4.7 |
| WebGL draw calls per frame, mean / p95 | 302 / 310 | 256 / 319 | 229 / 304 | 156 / 156 | 147 / 156 | 142 / 156 |
| JS heap used (MiB, at end of run) | 13.1 | 14.1 | 14.2 | 10.5 | 13.1 | 8.6 |
| Wasm linear memory (MiB) | 238 | 238 | 238 | 240 | 238 | 238 |
| GPU process dedicated / committed memory (MiB) | 146 / 168 | 162 / 181 | 162 / 183 | 147 / 168 | 160 / 180 | 160 / 180 |

## B. 5082ebe, large tower

| Metric | 1x | 3x | 10x |
|---|---|---|---|
| Frame time mean / p95 (ms) | 7.67 / 8.6 | 7.74 / 8.6 | 8.09 / 8.8 |
| Frame time p99 / max (ms) | 14.7 / 23.3 | 14.8 / 23.9 | 16.1 / 54.9 |
| Frames over 25 ms | 0 | 0 | 1 |
| Frame callback mean / p95 (ms) | 5.9 / 8.4 | 5.4 / 8.5 | 6.0 / 10.0 |
| Draw calls mean / p95 | 527 / 623 | 353 / 525 | 274 / 516 |
| JS heap used (MiB) | 12.1 | 12.8 | 12.8 |
| Wasm memory (MiB) | 238 | 238 | 238 |
| GPU dedicated / committed (MiB) | 146 / 168 | 161 / 183 | 161 / 182 |

The small tower was not measured on 5082ebe (the site had already been redeployed).

## Load and size (MB = 10^6 bytes)

| Metric | 5082ebe | b40c15a |
|---|---|---|
| `index.wasm` uncompressed / transferred (gzip) | 32.01 / 9.69 | 32.01 / 9.69 |
| `index.pck` uncompressed / transferred (gzip) | 34.44 / 33.28 | 36.58 / 35.38 |
| All game-site requests, transferred | 43.07 | 45.17 |
| Time to first interactive, samples (s) | 4.28, 2.86, 2.86 | 4.13, 4.90, 3.98, 4.00, 3.44, 4.52 |
| Median (s) | 2.86 | 4.07 |

The load-time difference between the builds is not evidence of a regression: network and CDN edge cache were not controlled.

**First interactive** = time from navigation start to the first animation frame in which the Godot loading overlay (`#status`) has been removed and a WebGL draw has been issued, which is the main menu. Each sample used a new browser profile (cold HTTP cache and no compiled-code cache). It does not include clicking "New tower" or building a tower.

## Method

- Installed Chrome 159, headed, window at 1600x1000 (canvas 1584x905, DPR 1), new profile per run, background throttling and occlusion disabled, `visibilityState` visible. Driven over CDP from a Node 26 script; nothing installed.
- Flags injected by intercepting `index.html` and rewriting `"args":[]` to `["--","--evidence-..."]`. Confirmed by the console line, for example `[evidence] lifts, Day 1 08:30, population 900, waiting 213`.
- The game opens on the main menu, so the script pressed Enter ("New tower"). The evidence setup leaves the sim paused; keys 1/2/3 then selected 1x/3x/10x. Screenshots at both ends of each window show the highlighted speed button and the clock advancing (1x: 08:55 to 14:58; 3x: about 18 game hours; 10x: about 2.5 game days).
- Frame time = `requestAnimationFrame` timestamp deltas. Draw calls = a shim counting `drawArrays`, `drawElements`, their instanced forms and `drawRangeElements`. Frame callback time = `performance.now()` around the game's own rAF callback (CPU on the main thread, including sim and GL command submission).
- GPU memory = Windows `GPU Process Memory` performance counters for this Chrome's GPU process. JS heap = CDP `Runtime.getHeapUsage`.

## Hardware

- NVIDIA GeForce RTX 5080, driver 32.0.16.2114. WebGL `UNMASKED_RENDERER`: `ANGLE (NVIDIA, NVIDIA GeForce RTX 5080 (0x00002C02) Direct3D11 vs_5_0 ps_5_0, D3D11)`.
- Intel Core Ultra 9 285K, 63 GB RAM, Windows 11 Pro (build 26300).
- Primary display 3440x1440; Windows reports 165 Hz. A virtual display (3840x2160 at 59 Hz) is also present.

## Caveats

- **Vsync capped.** Frames did not go below about 7.6 ms median; an idle static page in the same Chrome also ran at 7.8 ms mean (about 128 Hz), not 165 Hz. The cause was not investigated. Frame times therefore do not show headroom; use the callback time for that. Uncapped frame rate was not measured.
- This is a high-end desktop. Results say little about laptops, integrated GPUs or phones.
- **The large tower is modest:** 900 people, 25 floors. `tests/perf/sim_bench.gd` goes to 100 floors and 11,000 people, and no flag builds that in the game. Do not extrapolate to it.
- The camera is at the evidence flag's zoom, so only part of each tower is on screen. Draw calls depend on the view.
- Each run is a single 30 s sample. At different speeds the window covers different times of day, so draw-call and frame-cost differences between speeds are not only speed effects.
- The single 54 to 55 ms frame at 10x (both builds, large tower) was not traced. The window crosses a quarter boundary (settlement and autosave), which is a possible cause, not a confirmed one.
- Draw-call change between 5082ebe and b40c15a (527 to 302 mean at 1x) coincides with the draw batching in #53; callback time did not measurably change.
- Heap and GPU memory are end-of-run snapshots, not peaks; 30 s cannot show leaks. An empty-page GPU baseline was not subtracted.
- The mouse was not controlled; a toolbar tooltip is visible in the screenshots.

## Not measured

Godot's internal Performance monitors (not reachable from JavaScript), GPU execution time per frame, uncapped frame rate, peak memory, audio cost, other browsers, long-session stability.

# Big-tower mode (`?perf=bigtower`), second session, 2026-12-17

## Read this first

1. **Unplayable on the latest builds.** From the milestone 5 build (`fe97a7c`) on, a running sim takes seconds per frame on a desktop RTX 5080. Paused, the same tower renders at about 6 ms per frame, so the cost is in running the sim, not drawing it.
2. **The in-game perf overlay under-reports.** It read a mean of about 133 ms and a max of 150 ms while measured frames were 0.7 to 7.7 s. It uses Godot's `delta`, which appears to be capped. Use it for draw calls and population, not for slow frame times.
3. **The sim falls far behind real time.** At 1x, 3x and 10x the clock advanced only 2 to 3 game minutes per real second (nominal 12, 36, 120).
4. **The URL alone does not start the mode.** It opens the main menu; "New tower" must be pressed, then the tower is built.

## Which builds

The site was redeployed repeatedly during the session, so runs are on different builds and **rows from different builds are not a clean comparison**. Commit mapping is by `index.pck` Last-Modified against the Pages deployment list.

`5fc07b3`, the commit named in the request, is the docs-only commit just before the big-tower feature (`3003687`). Its deploy finished after the feature's deploy, so for a few minutes the live site had no `?perf=bigtower`. The first build measured here is `1c60608` (feature plus tablet touch controls). It builds 6,870 people; later builds build 9,650.

## C. `1c60608`, 6,870 people, desktop, 3x

| Metric | Value |
|---|---|
| Frames in 30 s | 121 |
| Frame mean / p50 / p95 / max (ms) | 253 / 24 / 824 / 871 |
| CPU time in frame callback mean / p95 (ms) | 245 / 798 |
| Hitches over 50 ms | 42 |
| Draw calls mean / p95 | 262 / 300 |
| JS heap / wasm (MiB) | 20.9 / 241.9 |
| GPU dedicated / committed (MiB) | 152 / 175 |

Bimodal: many frames near 24 ms, with repeated freezes of about 0.8 s. The clock went from 09:27 to 15:40 over the roughly 30 s window, about a third of the nominal 3x rate.

The same build under 4x CPU throttle with iPad emulation (3x, started by keyboard): 77 frames, mean 1428, p50 273, p95 4883, max 5713 ms; 30 s from New tower to first tower frame.

## D. Later builds, 9,650 people

CPU time is nearly equal to frame time in every run: the main thread is the limit.

| Run | Build | Frames | Frame mean / p95 / max (ms) | CPU mean / p95 (ms) | Over 50 ms | Draw calls mean / p95 | JS heap / wasm (MiB) | GPU dedicated / committed (MiB) |
|---|---|---|---|---|---|---|---|---|
| Desktop 1x | fe97a7c | 43 | 696 / 1139 / 1157 | 678 / 1129 | 43 | 394 / 419 | 18 / 247 | 158 / 176 |
| Desktop 3x | fe97a7c | 15 | 2125 / 2484 / 2484 | 2071 / 2431 | 15 | 380 / 415 | 25 / 245 | 158 / 180 |
| Desktop 10x | fe97a7c | 7 | 6848 / 7725 / 7725 | 6747 / 7625 | 7 | 309 / 313 | 14 / 247 | 152 / 169 |
| 4x throttle 1x | 6b489b1 | 10 | 4097 / 6870 / 6870 | 3996 / 6768 | 10 | 396 / 408 | 23 / 247 | 158 / 179 |
| 4x throttle 3x | 35bbfdd | 2 | 4392 / - / 4786 | 4370 / - | 2 | about 420 | 23 / 247 | 164 / 209 |
| 4x throttle 10x | 35bbfdd | 2 | 17818 / - / 17969 | 17757 / - | 2 | about 425 | 24 / 247 | 168 / 187 |
| 6x throttle 1x | e4765f5 | 9 | 3358 / 4647 / 4647 | 3270 / 4548 | 9 | 424 / 431 | 19 / 249 | 152 / 171 |
| 6x throttle 3x | 0a07242 | 4 | 9319 / 11148 / 11148 | 9237 / 11042 | 4 | 423 / 431 | 12 / 249 | 168 / 189 |
| 6x throttle 10x | not measured | - | - | - | - | - | - | - |
| iPad emulation 3x | fe97a7c | 15 | 2093 / 2702 / 2702 | 2044 / 2658 | 15 | 306 / 346 | 23 / 250 | 277 / 311 |
| Android emulation 3x | fe97a7c | 15 | 2099 / 2642 / 2642 | 2051 / 2600 | 15 | 305 / 338 | 19 / 248 | 292 / 328 |

- 6x 10x did not finish within the 24-minute run limit, so it has no numbers.
- With fewer than about 20 frames, p95 is simply the worst frame.
- The 4x 3x and 4x 10x rows hold two frames each: a third recorded frame was the tower build itself and has been removed arithmetically from the mean. Treat them as order of magnitude.
- **4x and 6x rows are on different builds**, so 6x reading faster than 4x at 1x says nothing about throttle level.
- No WebGL context loss, no `getError` result, no out-of-memory message in any run.
- Device emulation: **not real hardware.** It is this desktop GPU and CPU with a tablet viewport, DPR 2, touch events and a tablet user agent, without CPU throttle. iPad 1180x820, Android 1280x800. It is still Chrome, not Safari.

## Load time, big-tower URL (seconds)

- **Menu interactive** = navigation start until the loading overlay is gone and a WebGL draw has been issued. New browser profile per run.
- **Tower interactive** = the "New tower" input until the first drawn frame after the game logs `[evidence] bigtower`. It includes building the tower and fast-forwarding to the 08:30 rush, and the main thread is blocked throughout.

| Condition | Menu | New tower to first tower frame |
|---|---|---|
| Desktop, 1c60608, 6,870 people | 3.7 | 5.0 |
| Desktop, fe97a7c (1x, 3x, 10x) | 2.8, 4.5, 2.9 | 8.7, 9.1, 9.4 |
| iPad / Android emulation, fe97a7c | 5.1 / 2.9 | 8.9 / 9.2 |
| 4x throttle (1x, 3x, 10x) | 7.6, 6.4, 5.9 | 52, 44, 53 |
| 6x throttle (1x, 3x) | 9.3, 11.3 | 92, 93 |

The full time is the sum of both plus the player's click. Sizes on `fe97a7c`: wasm 32.01 MB (9.69 transferred), pck 36.99 MB (35.77 transferred), 45.56 MB transferred in total.

## Tablet usability (emulated, paused, fe97a7c)

The sim was paused with a touch tap first, because while running each input waits seconds for a frame.

| Action (CDP touch events) | iPad | Android tablet |
|---|---|---|
| Tap "New tower" | works | works |
| Tap pause | works | works |
| Pan (one-finger drag, Inspect tool) | view moved | view moved |
| Pinch zoom out and in | works | works |
| Tap a build-bar tab | works (Work) | works (Work) |
| Playable while running | no, about 2 s per frame | no, about 2 s per frame |

- After the first touch in the game, the touch layout appears (Zoom +/-, Hand, Quick build, touch hints).
- **HUD does not fit the screen.** The top bar is cut off after "Lift overlay" (funds, population and reports are off screen) and the build bar runs past the right edge.
- **The play area is very small**, especially on Android, where the top and bottom bars leave a thin strip.
- **Overlaps:** the left tool rail covers part of the "Structure" tab, and the perf overlay sits on top of the Zoom and Hand buttons.
- Building, long-press inspect, portrait orientation and real-device gestures were not tried.

## Method and caveats

- Same Chrome 159, RTX 5080 and method as above, driven over CDP. CPU throttle = `Emulation.setCPUThrottlingRate`, applied from before page load until the measurement window closed. It does not slow the GPU and is only a rough stand-in for tablet hardware.
- "New tower" was pressed with Enter on desktop and throttled runs, and by touch in emulation.
- Window: at least 30 s. Desktop and emulation runs started 5 s after the first tower frame. Throttled runs record from the next frame and end after a minimum number of frames.
- Game time differs between runs and speeds; sim cost depends on time of day.
- One run per cell. The slowdown between `1c60608` and `fe97a7c` coincides with the milestone 5 sim merge (#62) and a larger population (9,650 against 6,870); it was not profiled and no cause is confirmed.
- Builds after `e4765f5` (and any sim fix in them) were not necessarily measured.

## E. CPU profile, build `670efe9`, desktop unthrottled, 3x, 9,650 people

Live build mapped by Last-Modified (15:01:33 UTC) to the Pages deployment of `670efe98b1dc07a029e1317d7ebe79886105dbec`.

| Window | Frames / seconds | Frame mean / max (ms) | Main-thread callback mean / max (ms) | Time inside WebGL calls, mean (ms) | Draw calls | Renderer / GPU process CPU (cores) |
|---|---|---|---|---|---|---|
| Running | 13 / 25.8 | 2034 / 2484 | 1989 / 2449 | 3.4 | 406 | 1.05 / 0.02 |
| Running, profiler on | 9 / 19.1 | 2132 / 2448 | 2078 / 2407 | 2.6 | 351 | 1.05 / 0.02 |
| Paused | 1737 / 10.6 | 6.1 / 12.2 | 5.1 / 8.0 | 3.6 | 349 | 0.64 / 0.61 |

**Split.** Paused, a whole frame costs about 5 ms on the main thread, most of it inside WebGL calls. Running, it costs about 2,000 ms with WebGL time unchanged and the GPU process nearly idle. So over 99% of a running frame is work that happens only while the sim runs: the sim steps plus whatever they trigger (signals, redraw preparation, UI updates). The profile cannot separate those, because the names are stripped.

**Top self time** (CDP Profiler, 1 ms sampling, 25.4 s sampled). The wasm has no function names; the indices are valid for this build only. 97.1% of samples are in wasm.

| Function | Self |
|---|---|
| wasm-function[2172] | 52.7% |
| wasm-function[30890] | 8.7% |
| wasm-function[30916] | 7.9% |
| wasm-function[425] | 4.4% |
| wasm-function[413] | 4.0% |
| wasm-function[30933] | 3.4% |
| wasm-function[31879] | 3.0% |
| (program) | 2.0% |
| wasm-function[957] | 1.6% |
| wasm-function[32866] | 1.3% |
| wasm-function[552] | 1.2% |

`wasm-function[2172]` calls itself several levels deep and accounts for 97.3% of inclusive time. That pattern fits the GDScript interpreter running nested script calls, but this is an inference. To name the script functions, use Godot's profiler or timers in the sim code.

## After route-search fix (PR #90)

Build `4442586` ("share street route search trees, heap-based route search"), live on Pages with `index.pck` Last-Modified 15:55:12 UTC; every run below loaded that file in a new browser profile. 9,650 people. Same machine and browser as above.

**The big tower is playable on the desktop again.** At 3x the mean frame fell from 2,125 ms (`fe97a7c`) to 23 ms. Those are different builds with other changes between them.

Window: at least 30 s, starting 3 s after the first tower frame. Times in ms.

| Run | Frames | Frame mean / p95 / max | CPU mean / p95 / max | Over 50 ms | Draw calls mean / max | JS heap (MiB) |
|---|---|---|---|---|---|---|
| Desktop 1x | 1487 | 20 / 45 / 70 | 19 / 41 / 62 | 26 | 356 / 458 | 16.8 |
| Desktop 3x | 1310 | 23 / 52 / 319 | 22 / 50 / 301 | 69 | 331 / 529 | 14.0 |
| Desktop 10x | 1114 | 27 / 38 / 870 | 26 / 37 / 854 | 43 | 329 / 2005 | 12.0 |
| iPad emulation 3x | 1192 | 25 / 62 / 359 | 24 / 59 / 351 | 78 | 316 / 510 | 9.5 |
| Android emulation 3x | 1192 | 25 / 61 / 330 | 24 / 58 / 324 | 84 | 323 / 527 | 9.2 |
| 4x throttle 1x | 79 | 380 / 461 / 485 | 304 / 388 / 410 | 79 | 400 / 458 | 16.2 |
| 4x throttle 3x | 43 | 699 / 862 / 923 | 596 / 755 / 824 | 43 | 363 / 450 | 11.8 |
| 4x throttle 10x | 22 | 1433 / 5230 / 5471 | 1331 / 5117 / 5364 | 22 | 379 / 532 | 13.7 |

Game clock and load:

| Run | Clock at start and end screenshot | Game minutes per real second | Nominal | New tower to first tower frame (s) |
|---|---|---|---|---|
| Desktop 1x | day 2 09:09 to 15:13 | 12.0 | 12 | 2.8 |
| Desktop 3x | day 2 10:33 to day 3 02:38 | 31.8 | 36 | 2.8 |
| Desktop 10x | day 2 13:15 to day 4 13:03 | 94 | 120 | 2.7 |
| iPad emulation 3x | day 2 10:28 to day 3 02:39 | 31.7 | 36 | 2.9 |
| Android emulation 3x | day 2 10:35 to day 3 02:42 | 31.7 | 36 | 3.0 |
| 4x throttle 1x | day 2 08:50 to 11:03 | about 4 | 12 | 17.4 |
| 4x throttle 3x | day 2 09:12 to 14:24 | about 7 | 36 | 17.2 |
| 4x throttle 10x | day 2 10:04 to 22:52 | about 8 | 120 | 17.6 |

Seen on the tablet emulation screenshots (layout only; touch gestures were not repeated):

- The top bar now fits the screen.
- The "Attention" panel covers most of the left tool rail.
- The minimap covers part of the Hand and Quick build buttons.

Caveats:

- Unthrottled frame times are bimodal: the median is about 15 ms, with regular slower frames. 1x stays under 70 ms; 3x and 10x have hitches of 0.3 to 0.9 s. They were not profiled.
- Windows at different speeds cover different times of day. The 3x and 10x windows include night, which probably lowers their averages compared with the morning rush.
- Clock rates come from two screenshots and the time between them. Under throttle the screenshots are slow to return, so those rates are rough.
- One run per cell. 6x throttle and the small towers were not re-run. GPU memory, wasm memory and load time to the menu were not re-measured.
- CPU throttle does not slow the GPU, and tablet emulation is not real hardware.

## After PR 94

Build `afdc873` ("glow pass per minute, capped people redraws, cheaper sim minute"), deployed to Pages at 16:43:08 UTC. Every run below loaded an `index.pck` with Last-Modified 16:43:17 or 16:43:42 UTC in a new browser profile; the next deploy was at 16:52. 9,650 people. Same machine, browser and method as "After route-search fix"; "before" is that section (`4442586`).

Window: at least 30 s, starting 3 s after the first tower frame. Times in ms.

| Run | Frames | Frame mean / p95 / max | Before: mean / p95 / max | CPU mean / p95 / max | Over 100 ms | Draw calls mean / max |
|---|---|---|---|---|---|---|
| Desktop 1x | 3027 | 10 / 22 / 47 | 20 / 45 / 70 | 8 / 23 / 45 | 0 | 358 / 458 |
| Desktop 3x | 2095 | 14 / 31 / 320 | 23 / 52 / 319 | 12 / 28 / 317 | 30 | 333 / 521 |
| Desktop 10x | 1485 | 20 / 23 / 891 | 27 / 38 / 870 | 19 / 21 / 873 | 21 | 327 / 2047 |
| iPad emulation 3x | 2322 | 13 / 30 / 327 | 25 / 62 / 359 | 12 / 28 / 315 | 30 | 314 / 511 |
| Android emulation 3x | 2682 | 11 / 24 / 333 | 25 / 61 / 330 | 10 / 23 / 326 | 30 | 323 / 517 |
| 4x throttle 1x | 120 | 250 / 315 / 358 | 380 / 461 / 485 | 205 / 271 / 313 | 120 | 380 / 458 |
| 4x throttle 3x | 66 | 455 / 600 / 630 | 699 / 862 / 923 | 374 / 528 / 549 | 66 | 361 / 450 |

| Run | Clock at start and end screenshot | Game minutes per real second (before) | Target | New tower to first tower frame (s) |
|---|---|---|---|---|
| Desktop 1x | day 2 09:09 to 15:12 | 12.0 (12.0) | 12 | 2.6 |
| Desktop 3x | day 2 10:28 to day 3 02:37 | 32.0 (31.8) | 36 | 2.6 |
| Desktop 10x | day 2 14:06 to day 4 13:42 | 94 (94) | 120 | 2.6 |
| iPad emulation 3x | day 2 10:27 to day 3 02:21 | 31.4 (31.7) | 36 | 3.4 |
| Android emulation 3x | day 2 10:33 to day 3 02:54 | 32.1 (31.7) | 36 | 2.5 |
| 4x throttle 1x | day 2 08:57 to 12:15 | about 6 (about 4) | 12 | 12.5 |
| 4x throttle 3x | day 2 09:17 to 14:53 | about 11 (about 7) | 36 | 12.5 |

### Profile at 4x throttle, 1x

A separate run (mean frame 254 ms with the profiler on), 30.4 s sampled at 1 ms. Function names are stripped; indices are valid for this build only and cannot be compared with section E.

| Function | Self |
|---|---|
| wasm-function[2172] | 22.5% |
| (program) | 14.9% |
| wasm-function[481] | 8.0% |
| wasm-function[425] | 7.0% |
| P.&lt;computed&gt; (the measurement shim around WebGL calls) | 2.8% |
| now (timer calls, mostly the shim's) | 2.7% |
| wasm-function[957] | 2.3% |
| wasm-function[4015] | 2.2% |
| wasm-function[552] | 1.9% |
| wasm-function[782] | 1.7% |

wasm is 72.0% of samples in total. `wasm-function[2172]` is also the outermost recursive frame of most game work (72.4% inclusive), consistent with the GDScript interpreter (an inference).

Caveats:

- 4x throttle is still above 100 ms per frame at 1x and 3x.
- Hitches of about 0.3 s at 3x and 0.9 s at 10x are unchanged. They were not profiled.
- The measurement shim times every WebGL call and adds overhead, about 5% of samples in the profile. The "before" runs had the same shim.
- Windows cover different times of day; the 3x and 10x windows include night, which probably lowers their averages.
- Clock rates come from two screenshots and the time between them; under throttle they are rough.
- One run per cell. 4x throttle at 10x, 6x throttle, small towers, memory and tablet gestures were not re-measured.
- CPU throttle does not slow the GPU, and tablet emulation is not real hardware.

## After PR 100

PR #100 ("incremental autosave and per-frame sim step budget", `d1e3b9f`), deployed to Pages at 17:25:09 UTC. The site redeployed several times during the session, so the builds are:

- Desktop 1x and 3x: `d1e3b9f` (`index.pck` Last-Modified 17:25:17).
- Desktop 10x, the 3-minute run and 4x throttle 1x: `0c07a4c` (17:27:34; adds Plant Room art).
- 4x throttle 3x: `1c06644` (17:37:23; adds M7 landmark check and scale test).

All of these also contain the M7 work merged since the previous section (#96, #98), so differences from "before" are not due to PR #100 alone. Same machine, browser and method as "After PR 94"; "before" is that section (`afdc873`). 9,650 people, new browser profile per run. Window: at least 30 s, starting 3 s after the first tower frame. Times in ms.

| Run | Frames | Frame mean / p95 / max | Before: mean / p95 / max | CPU mean / p95 / max | Over 100 ms (before) | Draw calls mean / max |
|---|---|---|---|---|---|---|
| Desktop 1x | 2999 | 10 / 22 / 45 | 10 / 22 / 47 | 8 / 23 / 47 | 0 (0) | 358 / 458 |
| Desktop 3x | 1789 | 17 / 62 / 118 | 14 / 31 / 320 | 15 / 61 / 113 | 5 (30) | 339 / 532 |
| Desktop 10x | 978 | 31 / 79 / 115 | 20 / 23 / 891 | 29 / 79 / 113 | 11 (21) | 425 / 2077 |
| 4x throttle 1x | 111 | 271 / 315 / 347 | 250 / 315 / 358 | 212 / 253 / 272 | 111 of 111 (120 of 120) | 409 / 458 |
| 4x throttle 3x | 110 | 275 / 318 / 385 | 455 / 600 / 630 | 214 / 252 / 284 | 110 of 110 (66 of 66) | 409 / 458 |

The step budget slows the game clock when the sim cannot keep up, so read the frame times together with the clock rate.

| Run | Clock at window start and end | Game minutes per real second (before) | Target | Worst frame, ms, and game time | New tower to first tower frame (s) |
|---|---|---|---|---|---|
| Desktop 1x | day 2 09:12 to 15:12 | 12.0 (12.0) | 12 | 45, not logged | 2.5 |
| Desktop 3x | day 2 10:30 to day 3 04:38 | 36 (32) | 36 | 118, day 2 19:24 | 2.6 |
| Desktop 10x | day 2 10:39 to day 4 00:47 | 76 (94) | 120 | 115, day 2 18:57 | 2.7 |
| 4x throttle 1x | day 2 08:50 to 10:40 | 3.7 (about 6) | 12 | 347; about 342 at day 2 09:58 in a repeat | 15.3 (12.5) |
| 4x throttle 3x | day 2 08:50 to 10:39 | 3.6 (about 11) | 36 | 385; about 364 at day 2 09:03 in a repeat | 15.5 (12.5) |

### Desktop 10x, 190 s, across quarter boundaries

One run, 12,253 frames, clock day 2 10:36 to day 17 08:14 (four quarter boundaries). Frame mean / p95 / max 16 / 38 / 336 ms; 18 frames over 100 ms. Average rate 113 game minutes per real second against a target of 120.

The rate is not even. It was about 45 from day 2 10:36 to day 3 00:00, then about 120 (on target) for the rest of the run. Population stayed 9,650; why later weekdays are cheaper was not investigated.

Every frame over 100 ms:

| Frame ms | Game time shown | Seconds into window | Note |
|---|---|---|---|
| 100 to 110 (8 frames) | day 2 18:04 to 20:03 | 7.5 to 16.1 | busy period of the first day |
| 116 | day 3 00:00 | 17.9 | midnight |
| 136 | day 5 00:00 | 41.3 | quarter boundary |
| 113 | day 5 00:16 | 41.4 | just after it |
| 156 | day 6 00:00 | 53.3 | midnight |
| 128 | day 7 00:00 | 65.3 | midnight |
| 208 | day 9 00:12 | 89.4 | just after quarter boundary |
| 276 | day 13 00:04 | 137.4 | just after quarter boundary |
| 125 | day 13 06:00 | 140.5 | |
| 127 | day 15 00:00 | 161.5 | midnight |
| 336 | day 17 00:10 | 185.6 | just after quarter boundary; worst of the run |

The worst hitch at each quarter boundary grew every time: 136, 208, 276, 336 ms. The autosave runs at quarter settlement and the frames fall just after it, so the autosave is the likely cause, but this was not profiled. A longer game may hitch more.

How game time was derived: the on-screen clock was copied from the game canvas in the same animation-frame callback that drew the frame, then read by eye. So it is the time after that frame's sim steps. A quarter is 4 game days (`days_per_quarter` in `simulation.json`).

Caveats:

- 4x throttle is still far above 100 ms per frame, and the clock now runs at about a third (1x) and a tenth (3x) of target.
- At 3x and 10x the worst hitches are much shorter, but p95 frame time in the 30 s windows is higher than before.
- Desktop 10x averaged fewer game minutes per second than before (76 against 94). The cause was not isolated (step budget, M7 changes).
- Copying the clock costs a few ms on the following frame (only frames with more than 90 ms of CPU time), so counts close to 100 ms may be slightly high. The throttle rows are from repeats without the copy; the earlier runs with it gave 273 / 282 ms mean.
- The measurement shim times every WebGL call and adds overhead, as in the "before" runs.
- One run per cell. Tablet emulation, 6x throttle, small towers, memory and profiles were not re-measured.
- CPU throttle does not slow the GPU.
