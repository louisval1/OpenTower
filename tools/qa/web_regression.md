# Web regression (R5)

Plan: `production/qa/regression-suite-plan.md`, batch R5. Script: `tools/qa/web_regression.js`.

## Run locally

```sh
godot --headless --import
godot --headless --export-release Web /tmp/web/index.html     # needs web export templates
npm i -g playwright && npx playwright install chromium         # once
NODE_PATH=$(npm root -g) node tools/qa/web_regression.js /tmp/web --out /tmp/web-shots
```

Options: `--out dir` (default `production/qa/evidence/web-regression`), `--boot-wait ms` (default 15000), `--port n`.
Exit 0 = all checks passed, 1 = a check failed, 2 = bad arguments. `results.json` is written to the out dir.

## What it checks (per viewport)

Desktop 1280x720; touch 1024x600, 1180x820, 800x1280. Each: page loads, `canvas` appears, no console errors or
page errors except the known `set_input_as_handled` "!is_inside_tree()" one, and a menu screenshot is saved
(`menu-<viewport>.png`).

## Not automated

Tab-height measurement and attention-fold diffs: the UI is a Godot canvas with no DOM, so there is no robust
measure without pixel calibration. Use `tools/qa/playtest2_drive.js` and the lead-signed screenshots.
Screenshots are retained as evidence only; they are never diffed.

## CI

`web-regression` job in `.github/workflows/ci.yml` (needs `export-web`, `continue-on-error: true`) downloads the
`opentower-web` artifact and uploads screenshots as `web-regression-shots`.
