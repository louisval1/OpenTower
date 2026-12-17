# OpenTower

A 2D tower-building management sim in **Godot 4.8 / GDScript**, Windows first, with a Web playtest build.
Concept and design: [design/game-brief.md](design/game-brief.md) and [design/GDD.md](design/GDD.md)
(the GDD is the source of truth). Milestones: [production/roadmap.md](production/roadmap.md).

## Run it

```bash
godot --headless --import          # once per fresh checkout or branch reset
godot --path . --windowed --resolution 1280x720
```

## Tests

```bash
godot --headless -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
```

See [tests/README.md](tests/README.md). CI (`.github/workflows/ci.yml`) runs the tests, exports the Web
and Windows builds and deploys the Web build plus the [devlog](devlog/README.md) to GitHub Pages from `main`.

## Screenshots without a GPU

See [production/qa/README.md](production/qa/README.md).

## Who does what

- **Claude** (Claude Code, studio framework in `.claude/`): design docs, code, tests, placeholder art.
- **Codex ("Jarvis")**: visual art only, from requests in [design/asset-requests/](design/asset-requests/README.md). See [AGENTS.md](AGENTS.md).

## Studio framework

Built on [Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) (MIT), copied from
upstream commit `abc0de7` (framework 1.3.0). Its own README is in
[docs/STUDIO_TEMPLATE_README.md](docs/STUDIO_TEMPLATE_README.md) and its license in
[docs/STUDIO_TEMPLATE_LICENSE](docs/STUDIO_TEMPLATE_LICENSE). To upgrade, re-clone upstream and follow
[UPGRADING.md](UPGRADING.md).

## License

MIT, see [LICENSE](LICENSE).
