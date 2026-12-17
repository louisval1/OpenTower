#!/usr/bin/env python3
"""Print how far the devlog lags the repo. Observations only, never a verdict.

Usage: python3 tools/devlog/stale_check.py [--github]

Reports the newest post's `date:` (front matter), days since it, and the number of
first-parent commits on HEAD since that date. Says plainly when a value could not be
measured (no posts, unreadable dates, no git, shallow clone) instead of printing 0.
With --github, prints a GitHub Actions ::warning:: line as well. Always exits 0.
"""
from __future__ import annotations

import datetime as dt
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
POSTS = ROOT / "devlog" / "posts"
DATE_RE = re.compile(r"^date:\s*(\d{4}-\d{2}-\d{2})(?:[ T](\d{1,2}:\d{2}))?", re.M)


def newest_post() -> tuple[str, dt.datetime] | None:
    """Return (filename, datetime) of the newest post by front-matter date, or None."""
    best = None
    for path in sorted(POSTS.glob("*.md")):
        head = path.read_text(encoding="utf-8", errors="replace")[:2000]
        m = DATE_RE.search(head)
        if not m:
            print(f"devlog-stale: {path.name}: no readable 'date:' in front matter (skipped)")
            continue
        stamp = f"{m.group(1)} {m.group(2) or '00:00'}"
        when = dt.datetime.strptime(stamp, "%Y-%m-%d %H:%M")
        if best is None or when > best[1]:
            best = (path.name, when)
    return best


def git(*args: str) -> str | None:
    """Run git in the repo root; None when git is unavailable or fails."""
    try:
        out = subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True,
                             text=True, timeout=30)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return out.stdout.strip() if out.returncode == 0 else None


def main() -> int:
    github = "--github" in sys.argv[1:]
    found = newest_post() if POSTS.is_dir() else None
    if found is None:
        msg = f"NOT MEASURED: no dated posts found in {POSTS.relative_to(ROOT)}"
        print(f"devlog-stale: {msg}")
        if github:
            print(f"::warning title=Devlog freshness not measured::{msg}")
        return 0

    name, when = found
    days = (dt.datetime.now() - when).days  # post dates are US Eastern; +/- 1 day is expected
    shallow = git("rev-parse", "--is-shallow-repository")
    if shallow is None:
        commits = "NOT MEASURED (git unavailable)"
    elif shallow == "true":
        commits = "NOT MEASURED (shallow clone)"
    else:
        count = git("rev-list", "--first-parent", "--count",
                    f"--since={when:%Y-%m-%d %H:%M}", "HEAD")
        commits = count if count is not None else "NOT MEASURED (git rev-list failed)"

    msg = (f"newest post {name} dated {when:%Y-%m-%d %H:%M} ET; {days} day(s) ago; "
           f"first-parent commits on HEAD since then: {commits}. "
           "See devlog/README.md checklist.")
    print(f"devlog-stale: {msg}")
    if github:
        print(f"::warning title=Devlog freshness::{msg}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
