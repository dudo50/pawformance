#!/usr/bin/env bash
# Brings Resources/Localizable.xcstrings up to date with the code: new UI strings are added (for
# translators to fill in) and strings no longer used are marked stale. Needs Xcode, for the
# compiler's string extraction and xcstringstool. Run it after changing any user-facing text:
#
#   ./scripts/update-strings.sh
#
# Then open Resources/Localizable.xcstrings in Xcode to translate. Building the app doesn't need
# Xcode: scripts/compile-strings.py turns the catalog into the app's .lproj folders.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -z "${DEVELOPER_DIR:-}" ] && ! xcrun --find xcstringstool >/dev/null 2>&1; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
xcrun --find xcstringstool >/dev/null 2>&1 || { echo "xcstringstool not found: install Xcode" >&2; exit 69; }

TMP="$(mktemp -d)"
# The App Store build has no dependencies, and SwiftPM then deletes Package.resolved: keep it.
cp Package.resolved "$TMP/Package.resolved"
trap 'cp "$TMP/Package.resolved" Package.resolved; rm -rf "$TMP"' EXIT

extract() { # <name> [extra swift build arguments...]
  local name="$1"; shift
  echo "▸ Extracting strings ($name)"
  swift build --product Pawformance --build-path "$TMP/build-$name" "$@" \
    -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc "$TMP/strings-$name" \
    >"$TMP/build-$name.log" 2>&1 || { cat "$TMP/build-$name.log"; exit 1; }
}
extract github
PAWFORMANCE_APPSTORE=1 extract appstore -Xswiftc -DAPPSTORE

xcrun xcstringstool sync Resources/Localizable.xcstrings --stringsdata "$TMP"/strings-*/*.stringsdata
python3 - <<'EOF'
import json
catalog = json.load(open("Resources/Localizable.xcstrings", encoding="utf-8"))
strings = catalog["strings"]
languages = sorted({l for e in strings.values() for l in e.get("localizations", {})} - {"en"})
for key, entry in sorted(strings.items()):
    if not key or entry.get("shouldTranslate") is False:
        continue
    if entry.get("extractionState") == "stale":
        print(f"  stale (no longer used): {key!r}")
        continue
    missing = [l for l in languages if l not in entry.get("localizations", {})]
    if missing:
        print(f"  needs translating into {', '.join(missing)}: {key!r}")
EOF
echo "✓ Resources/Localizable.xcstrings is up to date with the code"
