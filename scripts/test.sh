#!/usr/bin/env bash
# Runs the test suite. With full Xcode `swift test` just works; with only the Command Line
# Tools, Swift Testing lives in a separate folder that SwiftPM doesn't search by default.
set -euo pipefail
cd "$(dirname "$0")/.."
CLT=/Library/Developer/CommandLineTools/Library/Developer
if xcodebuild -version >/dev/null 2>&1 || [ ! -d "$CLT/Frameworks/Testing.framework" ]; then
  exec swift test "$@"
fi
exec swift test \
  -Xswiftc -F"$CLT/Frameworks" -Xlinker -F"$CLT/Frameworks" \
  -Xlinker -rpath -Xlinker "$CLT/Frameworks" -Xlinker -rpath -Xlinker "$CLT/usr/lib" "$@"
