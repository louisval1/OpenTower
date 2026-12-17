# OpenTower Playtest Guide: Milestones 2-4 (People and Time, Lifts, Prestige and Tier II)

For: Tsuda (director). Length of session: about 15 minutes for a first pass, then free play toward tier III.
Sources: `production/milestones/m2-report.md`, `m3-report.md`, `m4-report.md`, `README.md`, `.github/workflows/ci.yml`,
`src/ui/hud.gd`, `src/tower/camera_rig.gd`, `src/tower/build_controller.gd`, `assets/data/*.json`.
"Verified" below means read in code this session; nothing was run live. **UNVERIFIED** marks anything else.

## 1. How to launch

- **Windows build (CI artifact).** `ci.yml` job `export-windows` uploads an artifact named `opentower-windows` (contains `OpenTower.exe`) on every push to `main`, every PR and manual run. The job is `continue-on-error`, so it can fail without blocking CI. Download it from the Actions run page of the branch you want. The README does not mention the Windows artifact or a download location; the exact run to pick is **UNVERIFIED**.
- **Web build.** Artifact `opentower-web`. The Pages deploy runs from `main` only, and `ci.yml` notes it needs Settings > Pages > Source: GitHub Actions, so whether a live Pages URL exists is **UNVERIFIED**.
- **From a checkout** (README): `godot --headless --import` once per fresh checkout or branch reset, then `godot --path . --windowed --resolution 1280x720`. Godot 4.8 is required. The M2-M4 reports use `res://src/main.tscn`, which is also the main scene.
- Check that the build is from a branch containing M4 (`claude/m4-prestige` per the M4 report). The reports say each branch was uncommitted at writing time, so which CI build contains M2-M4 is **UNVERIFIED**.

## 2. Controls

| Input | Action | Source |
|---|---|---|
| Build bar tabs: Structure, Work, Living, Food and Shops, Transport, Hotel, Services | Pick a facility, then left click to place. Structures (lobby, floor) drag to place many | `facilities.json`, `build_controller.gd` |
| Inspect tool | Click a facility or structure: name, floor, width, refund in the status line. Also shows facility state (grade, causes). Click a lift shaft to open the lift editor (**UNVERIFIED live**) | `build_controller.gd`, M3 report |
| Bulldoze tool | Click or drag to remove (half refund per `refund_ratio` 0.5) | `build_controller.gd`, `facilities.json` |
| Move tool | Left-drag pans the camera | `build_controller.gd` |
| Esc or right click | Cancel the current placement or exit the tool | `build_controller.gd` |
| Ctrl+Z (Cmd+Z) | Undo last placement (also an Undo button) | `build_controller.gd` |
| Space | Pause; press again to resume at the last non-zero speed | `hud.gd` |
| 1 / 2 / 3 | Speed 1x / 3x / 10x (top-bar buttons do the same) | `hud.gd` |
| L | Lift wait overlay on/off | `hud.gd` |
| T | Tower report on/off | `hud.gd` |
| F | Finance report on/off | `hud.gd` |
| W A S D or arrow keys | Pan camera | `camera_rig.gd` |
| Mouse wheel | Zoom, 4 steps (0.25, 0.5, 1, 2) | `camera_rig.gd` |
| Middle-drag | Pan | `camera_rig.gd` |
| Mouse at left, right or top window edge | Edge scroll (never the bottom edge) | `camera_rig.gd` |

Keys with Ctrl, Alt or Meta held are ignored by T, F, L, Space and 1-3. Building and bulldozing work while paused. The M4 report says live T and F key handling and the banner Dismiss were not click-tested; the code path is present.

## 3. Suggested first session (about 15 minutes)

Start funds are $1,000,000. Tier II needs Population 250 and Content 50 percent, held for 2 quarters (a quarter is 4 days, so 8 days). Tier III needs Population 1,200, Content 60 percent, public lift wait at most 60 s, and a Security Post (`prestige_tiers.json`). Check the Tower report (T) often: it lists what is missing.

1. **0-2 min.** Pause (Space). Structure tab: lay the lobby (ground floor), then drag floors above it. Build 3-4 floors.
2. **2-5 min.** Work tab: Office Suites on floors 1-3. Transport tab: Stairs (they span 2 floors; the planner uses stairs up to 4 floors). Food tab: one Snack Bar. Speed 1x, watch one day without inspecting anything.
3. **5-7 min.** Try the M2 test: an office on floor 5 with stairs only to floor 4. Inspect it and read why it stays empty. Switch to 10x for one quarter and read the settlement toast.
4. **7-10 min.** Grow to 10-15 floors. Transport tab: place a Lift (one 4-wide segment per floor, one click each; 2 to 30 floors; default 1 car). Open the lift editor by Inspect-clicking the shaft. Press L and read the overlay. Add cars, thin stops, try peak modes.
5. **10-12 min.** Living tab: Apartments. Add more offices and a second snack bar.
6. **12-15 min.** Press T: check Population and Content against the tier II row. When tier II lands, the game auto-pauses and shows a banner (grant $150,000). Then Hotel tab (single, double, penthouse), Services tab (Cleaning Crew, Service Lift for staff, Security Post). Press F to read the Finance report.
7. **After 15 min.** Keep going toward tier III. Note the real time at which each tier arrives.

## 4. What to watch for, by milestone

**M2 People and Time. Gate: "Can you read where people go and why they are unhappy?"**
- At 1x for one day: can you tell workers' arrive, lunch and leave movements without inspecting?
- Floor 5 with stairs only to 4: does the game itself say why it stays empty ("No tenants: unreachable")?
- Snack bar beside many offices: do you see the queue and turned-away lunches? Does the inspector explain amber or red?
- Quarter at 10x: is the settlement toast readable and fair?
- Bulldoze stairs under an occupied floor: do you understand where the people went (they vanish offsite, a recommended choice you have not confirmed)?
- Do Space/1/2/3 speeds feel right?

**M3 Lifts. Gate (kill check): "Is lift planning the fun puzzle?"** If planning cars, stops and modes feels like fiddling, the lift model gets rethought before more is built on it.
- Can you see why the lobby queue is long without the overlay? Does L tell you which floor to fix first?
- Can you predict the effect of a cars/stops/modes change before running a day? Is the improvement visible and satisfying?
- Is shaft position a real choice or a chore (walking is slow by decision)?

**M4 Prestige and Tier II. Gate: "30-minute pacing."**
- From $1,000,000, do you know what to build first? Does the Tower report say what is missing?
- Does the tier banner and auto-pause feel like a reward? Is the 2-quarter hold readable ("Holding N of 2 quarters") or does the game feel like it is ignoring you?
- Does the Finance report explain where money went?
- Is the hotel and Cleaning Crew loop understandable when guests are not drawn?
- Time to tier II and tier III in real minutes (see section 6).

## 5. Known issues (stated in the three reports only)

- **M2:** Snack bar inspector shows "No tenants yet" (S4, snack bars have no tenants); placeholder people art; top bar flush with the right window edge ("Prestige tier 1"); 60 fps with about 80 people at 10x unmeasured; `people_views` allocates every frame (fine now, a risk at M7 scale). Pacing numbers (rent 5000, apartment sale 42000) are guesses and may cause "long waits to save money".
- **M3:** Known spec gap: a one-car shaft split gives the upper part a free car (S3). Placement and editor opening were not click-tested live. Overlay capture showed only the lobby floor non-grey (cause unconfirmed). Performance unmeasured (900 people in the evidence tower). Lift and car costs (2500 per floor, 8000 per car) are placeholders. No shaft resize: bulldoze and rebuild.
- **M4:** Hotel guests are not drawn inside rooms, so occupancy is visible only in the Tower report. Security Post has no effect until M6 (presence only; it still counts as the tier III build gate). Tiers IV and V cannot be reached by design. Room labels truncate ("Hotel Si"); tier progress bar is faint (both S4). Content margin is thin (0.620 against 0.60 in the sim test), so tier III may feel fragile. Long-trip stress is the largest remaining stress cause. The tier III sim test uses a staged prebuilt tower (29 floors, 4 shafts), so reaching tier III by hand in 30 minutes is unproven. Pacing in real minutes and performance (about 1,300 people) are unmeasured. Finance Hotel stays income was not seen live.
- Not a bug: seats, comfort and start funds were retuned in M4 (24 snack seats, comfort 12, $1,000,000) and are placeholders.
- No bug files exist in `production/qa/bugs/`; severities above are the reports' proposals.

## 6. Feedback template (copy per session)

```
Date / build (branch or CI run): 
Played on: Windows exe / Godot from checkout / Web      Window size:
Speed used mostly (Space/1/2/3 = pause/1x/3x/10x): 
Real minutes to tier II: ____   (game day/quarter at award: ____)
Real minutes to tier III: ____  (or "not reached after __ min")

What felt good:
What felt bad or boring:
Where I got stuck or confused (what I tried, what the game told me):
Waiting vs. doing: longest stretch with nothing to decide (minutes, speed):

M2 gate, "can you read where people go and why they are unhappy?"  Yes / Partly / No. Why:
M3 gate, "is lift planning the fun puzzle?"  Yes / Partly / No. Why:
M4 gate, "30-minute pacing": tier II / III felt  too fast / right / too slow. Why:

Bugs or oddities (what, where, how to repeat):
Sign-off: [ ] passed  [ ] passed with changes  [ ] not passed   (per milestone, plus the pending registry and director decisions in each report)
```
