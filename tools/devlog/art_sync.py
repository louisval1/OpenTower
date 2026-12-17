#!/usr/bin/env python3
"""Sync accepted game art into the devlog gallery (devlog/art/).

Usage: python3 tools/devlog/art_sync.py
Scans assets/ (and the concept plates in devlog/images/), writes resized WebP
copies to devlog/art/full and devlog/art/thumb plus devlog/art/manifest.json.
Needs Pillow. Safe to re-run: files are only rewritten when the source changed.
Add new art folders to RULES below to give them a category.
"""
import json, re, subprocess, sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "devlog" / "art"
# (path prefix, category, subcategory), first match wins. Order = display order.
RULES = [
    ("devlog/images/", "Concept art", "World and theme"),
    ("assets/concept/", "Concept art", "Concepts"),
    ("assets/models/", "Models", "Models"),
    ("assets/sprites/", "Sprites", "Sprites"),
    ("assets/ui/icons/", "UI icons", "Icons"),
]
# Plates from devlog/images/ that count as concept art (everything else there is a screenshot).
CONCEPT: set[str] = set()

GENERIC = {"model", "sheet", "preview", "concept", "atlas", "full", "final"}

def pretty(p):
    words = [w for w in re.split(r"[_\-\s]+", p.stem) if w and not re.fullmatch(r"v\d+", w)]
    core = [w for w in words if w.lower() not in GENERIC]
    if not core:
        core = re.split(r"[_\-\s]+", p.parent.name)
    return " ".join(core).capitalize()

def add_dates():
    try:
        out = subprocess.run(["git", "log", "--diff-filter=A", "--name-only", "--format=@%aI", "--", "assets", "devlog/images"],
                             cwd=ROOT, capture_output=True, text=True).stdout
    except OSError:
        return {}
    d, cur = {}, ""
    for line in out.splitlines():
        if line.startswith("@"): cur = line[1:]
        elif line: d[line] = cur
    return d

def main():
    dates = add_dates()
    files = [p for p in (ROOT / "assets").rglob("*.png")] + [p for p in (ROOT / "devlog/images").glob("*.jpg") if p.stem in CONCEPT]
    (ART / "full").mkdir(parents=True, exist_ok=True); (ART / "thumb").mkdir(parents=True, exist_ok=True)
    items, keep = [], set()
    for p in sorted(files):
        rel = p.relative_to(ROOT).as_posix()
        rule = next((r for r in RULES if rel.startswith(r[0])), None)
        if not rule: continue
        name = re.sub(r"[^a-z0-9]+", "-", rel.lower().rsplit(".", 1)[0]).strip("-")
        im = Image.open(p)
        small = max(im.size) <= 200
        ext = "png" if small else "webp"
        full, thumb = ART / "full" / f"{name}.{ext}", ART / "thumb" / f"{name}.{ext}"
        keep |= {full, thumb}
        if not full.exists() or full.stat().st_mtime < p.stat().st_mtime:
            im = im.convert("RGBA") if im.mode in ("P", "LA") else im
            if small:
                im.save(full); im.save(thumb)
            else:
                f = im.copy(); f.thumbnail((1400, 1400)); f.save(full, quality=80, method=4)
                t = im.copy(); t.thumbnail((480, 480)); t.save(thumb, quality=78, method=4)
        items.append({"id": name, "title": pretty(p), "category": rule[1], "sub": rule[2], "src": rel,
                      "ext": ext, "small": small, "added": dates.get(rel, ""), "w": im.size[0], "h": im.size[1]})
    seen = {}
    for it in items:  # same title twice in one group: tell them apart by the kind word in the file name
        seen.setdefault((it["sub"], it["title"]), []).append(it)
    for group in seen.values():
        if len(group) > 1:
            for it in group:
                kind = next((w for w in re.split(r"[_\-]+", Path(it["src"]).stem) if w.lower() in GENERIC), None)
                if kind: it["title"] += f" ({kind})"
    for sub in ("full", "thumb"):
        for f in (ART / sub).iterdir():
            if f not in keep: f.unlink()
    (ART / "manifest.json").write_text(json.dumps(items, indent=1), encoding="utf-8")
    print(f"art_sync: {len(items)} images")

if __name__ == "__main__":
    main()
