#!/usr/bin/env bash
# Builds Pawformance.app (universal: Apple silicon + Intel), then a .zip and a .dmg in dist/.
#
#   ./scripts/build-app.sh [version]
#
# Optional signing: export SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" to sign
# with the hardened runtime and secure timestamps, ready for notarization (the release workflow
# notarizes and staples). Without it the app is ad-hoc signed, fine for local use.
#
# In-app updates: Sparkle is embedded, and the update feed and public key from
# Resources/sparkle-public-key.txt go into Info.plist (see RELEASING.md). Without that file the
# app is built with updates turned off.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)}"
VERSION="${VERSION:-0.0.0-dev}"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
BUNDLE_ID="io.github.dudo50.pawformance"
APP="dist/Pawformance.app"
FEED_URL="https://github.com/dudo50/pawformance/releases/latest/download/appcast.xml"
SPARKLE_PUBLIC_KEY="${SPARKLE_PUBLIC_KEY:-$(tr -d '[:space:]' < Resources/sparkle-public-key.txt 2>/dev/null || true)}"

echo "▸ Building Pawformance $VERSION ($BUILD_NUMBER)"
rm -rf dist && mkdir -p dist

BINARIES=()
for ARCH in arm64 x86_64; do
  if swift build -c release --product Pawformance --triple "$ARCH-apple-macosx13.0" >/tmp/pawformance-build-$ARCH.log 2>&1; then
    BINARIES+=(".build/$ARCH-apple-macosx/release/Pawformance")
    echo "  ✓ $ARCH"
  else
    echo "  ✗ $ARCH build failed (see /tmp/pawformance-build-$ARCH.log)"
    [ "${REQUIRE_UNIVERSAL:-0}" = "1" ] && exit 1
  fi
done
[ ${#BINARIES[@]} -gt 0 ] || { echo "no binaries built"; exit 1; }

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/Pawformance"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"
# Translations: the String Catalog becomes <language>.lproj folders (no Xcode needed).
LANGUAGES="$(python3 scripts/compile-strings.py Resources/Localizable.xcstrings "$APP/Contents/Resources")"
LOCALIZATIONS="$(printf '<string>%s</string>' $LANGUAGES)"
echo "  ✓ $(echo $LANGUAGES | wc -w | tr -d ' ') languages"

# Sparkle.framework (already universal) goes in Contents/Frameworks, where the app looks for it.
if otool -L "$APP/Contents/MacOS/Pawformance" | grep -q Sparkle.framework; then
  SPARKLE="$(find .build/artifacts -type d -path '*macos-arm64_x86_64/Sparkle.framework' | head -1)"
  [ -n "$SPARKLE" ] || { echo "  ✗ Sparkle.framework not found in .build/artifacts"; exit 1; }
  mkdir -p "$APP/Contents/Frameworks"
  ditto "$SPARKLE" "$APP/Contents/Frameworks/Sparkle.framework"
  otool -l "$APP/Contents/MacOS/Pawformance" | grep -q "@executable_path/../Frameworks" \
    || install_name_tool -add_rpath @executable_path/../Frameworks "$APP/Contents/MacOS/Pawformance"
fi
UPDATES=""
if [ -n "$SPARKLE_PUBLIC_KEY" ] && [ -d "$APP/Contents/Frameworks/Sparkle.framework" ]; then
  UPDATES="<key>SUFeedURL</key><string>$FEED_URL</string>
  <key>SUPublicEDKey</key><string>$SPARKLE_PUBLIC_KEY</string>
  <key>SUEnableAutomaticChecks</key><true/>"
  echo "  ✓ in-app updates from $FEED_URL"
else
  echo "  · in-app updates off (no Resources/sparkle-public-key.txt)"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array>$LOCALIZATIONS</array>
  <key>CFBundleExecutable</key><string>Pawformance</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>Pawformance</string>
  <key>CFBundleDisplayName</key><string>Pawformance</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>MIT License. github.com/dudo50/pawformance</string>
  $UPDATES
</dict>
</plist>
PLIST

if [ -n "${SIGN_IDENTITY:-}" ]; then
  echo "▸ Signing with $SIGN_IDENTITY"
  SIGN=(codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY")
else
  echo "▸ Ad-hoc signing"
  SIGN=(codesign --force --sign -)
fi
xattr -cr "$APP" # downloaded artifacts carry extended attributes that codesign rejects
# Inside out: Sparkle's helpers, then the framework, then the app (never --deep).
FW="$APP/Contents/Frameworks/Sparkle.framework"
if [ -d "$FW" ]; then
  "${SIGN[@]}" "$FW/Versions/B/XPCServices/Installer.xpc"
  "${SIGN[@]}" --preserve-metadata=entitlements "$FW/Versions/B/XPCServices/Downloader.xpc"
  "${SIGN[@]}" "$FW/Versions/B/Autoupdate"
  "${SIGN[@]}" "$FW/Versions/B/Updater.app"
  "${SIGN[@]}" "$FW"
fi
"${SIGN[@]}" "$APP"
codesign --verify --deep --strict "$APP"
echo "  architectures: $(lipo -archs "$APP/Contents/MacOS/Pawformance")"

echo "▸ Packaging"
ditto -c -k --sequesterRsrc --keepParent "$APP" dist/Pawformance.zip
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "Pawformance" -srcfolder "$STAGE" -ov -format UDZO dist/Pawformance.dmg
rm -rf "$STAGE"

if [ -n "${SIGN_IDENTITY:-}" ]; then
  codesign --force --timestamp --sign "$SIGN_IDENTITY" dist/Pawformance.dmg
fi

( cd dist && shasum -a 256 Pawformance.zip Pawformance.dmg | tee SHA256SUMS.txt )
echo "✓ Done: dist/Pawformance.app, dist/Pawformance.zip, dist/Pawformance.dmg"
