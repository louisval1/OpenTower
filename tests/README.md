# Test Infrastructure

**Engine**: Godot 4.8
**Test Framework**: GdUnit4 6.2.3 (`addons/gdUnit4/`, capital U)
**CI**: `.github/workflows/ci.yml` (job `test`)
**Setup date**: 2026-12-17

## Directory Layout

```
tests/
  unit/           # Isolated unit tests (formulas, state machines, logic)
  integration/    # Cross-system and save/load tests
  smoke/          # Critical path test list for /smoke-check gate
```

```
production/qa/
  evidence/       # Screenshot logs and manual test sign-off records
```

> **Manual evidence lives under `production/qa/evidence/`, not `tests/`.**

## Running Tests

```bash
godot --headless --import   # once per fresh checkout / branch reset, or class_names fail to parse
godot --headless -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
```

Exit codes: 0 pass, 100 failure, 101 pass with leaked nodes (warning), 105 a test script does not parse,
103/104 gdUnit4 could not run.

## Test Naming

- File `[system]_[feature]_test.gd`, function `test_[scenario]_[expected]`.

## Gotchas (learned on Overlord)

- UI drag tests must freeze the camera (`_camera_rig.set_process(false)`).
- HUD panels live in dock containers, never hand-placed offsets; keep a layout test at 1280x720 and 1024x600.
- The headless window is 64x64: QA bots that need real layout run under xvfb with `--resolution 1280x720`.

## Story Type → Test Evidence

| Story Type | Required Evidence | Location |
|---|---|---|
| Logic | Automated unit test — must pass | `tests/unit/[system]/` |
| Integration | Integration test OR playtest doc | `tests/integration/[system]/` |
| Visual/Feel | Screenshot + lead sign-off | `production/qa/evidence/` |
| UI | Retained screenshot of each screen touched | `production/qa/evidence/` |
| Config/Data | Smoke check pass | `production/qa/smoke-*.md` |

## CI

Tests run on every push to `main` and on every pull request. A failed test suite blocks merging.
