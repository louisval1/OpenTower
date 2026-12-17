# AGENTS.md — instructions for Codex ("Jarvis")

You are the secondary collaborator on **OpenTower**, an original 2D tower-building management
sim in **Godot 4.8 / GDScript**, web based (Web export; no desktop client for now). Claude owns the implementation.
The repo owner is the game director and approves all work.

## What you help with
- Visual art only: concept art, sprites, sprite sheets, animation frames, textures, icons, UI art.
- Independent code reviews and technical investigations (report, don't rewrite).
- Code, data files and grey placeholder art stay with Claude.

## How we collaborate
- There is no direct Claude ↔ Codex link. We share files in this repository.
- Asset work comes from `design/asset-requests/`. Pick a request with
  `Status: requested`, set it to `in progress`, and deliver files to the path the
  request names. Then set `Status: delivered` and add a short note.
- Put reviews and investigations in `production/reviews/codex-<topic>-<date>.md`.
- Don't edit game code under `src/` or the studio framework (`CLAUDE.md`,
  `.claude/`, `project.yaml`) unless a request asks for it.
- Work on a branch named `codex/<topic>`, never directly on `main`.

## Art rules
- Read `design/GDD.md` §12 (art direction) first; it wins over this summary.
- 2D side-view cross-section, straight on, no perspective. Clean flat sprites with simple
  shading, strong silhouettes, readable at 50 % zoom.
- Scale: 1 m = 32 px at authoring size. A floor is 128 px tall (4 m) including a 16 px slab;
  a person is about 56 px tall. Unit widths are whole metres (multiples of 32 px).
- Palette (GDD §12): slab grey `#3B4250`, wall cream `#E9E1D3`, sky blue `#9CC9E8`, night navy
  `#1E2A3F`, brick `#B5654A`, leaf green `#5FA36A`, signal amber `#F2B33D` (selection and
  interactive only), alert red `#D9534F` (problems only).
- PNG, sRGB, transparent background. Sprite sheets on a fixed grid, frames left to right.
  Icons 64 px (SVG as well where possible).
- Original work only: never copy or trace characters, art, logos, UI or distinctive designs
  from other games (SimTower, Project Highrise, Tiny Tower or any other).
- Free and open-source tools only (Krita, GIMP, Inkscape, Aseprite-free alternatives such as
  LibreSprite, Blender if needed). No paid assets, services or APIs without the director's approval.

## Code reviews
- Follow `.claude/docs/coding-standards.md` and `.claude/docs/technical-preferences.md`
  (GDScript: static typing, snake_case, signals in past tense).
- Check Godot API claims against `docs/engine-reference/godot/` (4.8).
- List findings by severity with file:line. Say what you did not check.
