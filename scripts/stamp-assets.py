#!/usr/bin/env python3
"""Adds a content hash (?v=1a2b3c4d) to every image link in README.md and docs/index.html.

README images load from GitHub Pages, and every image URL changes whenever the file
changes, so no CDN, proxy or browser cache can keep showing an old GIF after a re-render.
Run by scripts/render-assets.sh; safe to run any time.
"""
import hashlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SITE = "https://dudo50.github.io/pawformance/"
PATTERN = re.compile(r'((?:' + re.escape(SITE) + r'|docs/)?assets/[\w./-]+?\.(?:gif|png|jpe?g|svg|ico))(\?v=[0-9a-f]+)?')


def stamp(match: re.Match) -> str:
    url = match.group(1)
    rel = url[len(SITE):] if url.startswith(SITE) else url[len("docs/"):] if url.startswith("docs/") else url
    file = ROOT / "docs" / rel
    if not file.is_file():
        return match.group(0)
    return f"{url}?v={hashlib.sha256(file.read_bytes()).hexdigest()[:8]}"


for name in ["README.md", "docs/index.html"]:
    path = ROOT / name
    text = path.read_text()
    new = PATTERN.sub(stamp, text)
    if new != text:
        path.write_text(new)
        print(f"stamped {name}")
