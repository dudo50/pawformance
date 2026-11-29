#!/usr/bin/env bash
# Regenerates every image in the repo from code: app icon, README GIFs, social preview,
# per-animal GIFs and popover screenshots. Run after changing an animal or the UI.
set -euo pipefail
cd "$(dirname "$0")/.."
swift run -c release pawformance-assets all .
swift build -c release --product Pawformance
VERSION="$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)"
PAWFORMANCE_VERSION="${PAWFORMANCE_VERSION:-${VERSION:-1.0.0}}" .build/release/Pawformance --render-screenshots docs/assets

# Cache-bust image links in the README and website with content hashes.
python3 scripts/stamp-assets.py
