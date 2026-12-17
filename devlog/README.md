# OpenTower devlog

Public, friendly blog served at `/devlog/` next to the web build (see `.github/workflows/ci.yml`).

- Posts: `devlog/posts/YYYY-MM-DD-slug.md` with front matter (`title`, `date: YYYY-MM-DD HH:MM` in US Eastern, `tags: a, b`, `summary`, `cover`). Posts sort by that full timestamp; the site shows it as Eastern time.
- Artwork gallery (`/devlog/art/`): built from `devlog/art/manifest.json` and the resized WebP copies in `devlog/art/`. Run `python3 tools/devlog/art_sync.py` (needs Pillow; `build.py` runs it automatically when Pillow is installed) after new art lands in `assets/`, and commit `devlog/art/`. New folders need a line in `RULES` in `tools/devlog/art_sync.py`.
- Images: `devlog/images/` (resize to about 1200 px wide JPG, under 300 KB). Label each as *real build screenshot*, *art preview* or *concept art*.
- Site name and pitch: `GAME` and `PITCH` at the top of `tools/devlog/build.py`.
- Preview: `python3 tools/devlog/build.py /tmp/devlog` and open `index.html`. No dependencies.

## Checklist for every milestone or notable PR

Rule and ownership: `CLAUDE.md` § Devlog (producer owns; writer and community-manager draft).
Notable = a milestone, feature, art wave, notable fix or reversal, or a perf or balance result.
Each PR records the call in the Devlog box of `.github/PULL_REQUEST_TEMPLATE.md`.
`python3 tools/devlog/stale_check.py` prints days and commits since the newest post (CI prints
it as a warning; it never fails the build).

- [ ] A devlog post for the milestone: what changed, why, one or two pictures, in plain words for non-developers.
- [ ] At least one real screenshot (reuse `production/qa/evidence/`), plus any new art that landed.
- [ ] Public-safe: no secrets, no personal details, no costs or token counts, no internal tooling chatter.
- [ ] If a design decision was reversed, say so (the devlog tracks changes honestly).
