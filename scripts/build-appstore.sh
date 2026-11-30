#!/usr/bin/env bash
# Builds Pawformance for the Mac App Store: the APPSTORE flavour (no private sensor APIs),
# sandboxed, signed for distribution with the provisioning profile embedded, and packaged as a
# signed installer (.pkg) ready to upload with Transporter. See APPSTORE.md.
#
#   APP_IDENTITY="Apple Distribution: Your Name (FXXAHXZ4H8)" \
#   INSTALLER_IDENTITY="3rd Party Mac Developer Installer: Your Name (FXXAHXZ4H8)" \
#   PROVISIONING_PROFILE=~/Downloads/Pawformance_Mac_App_Store.provisionprofile \
#   ./scripts/build-appstore.sh [version]
#
# Without APP_IDENTITY it builds an ad-hoc signed, sandboxed app for trying the App Store flavour
# locally (no .pkg). Set BUNDLE_ID to test under a different identifier.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)}"
VERSION="${VERSION:-0.0.0}"
# Every upload needs a higher build number than the last one; the commit count only grows.
BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
TEAM_ID="${TEAM_ID:-FXXAHXZ4H8}"
BUNDLE_ID="${BUNDLE_ID:-io.github.dudo50.pawformance}"
OUT="dist-appstore"
APP="$OUT/Pawformance.app"

echo "▸ Building Pawformance $VERSION ($BUILD_NUMBER) for the Mac App Store"
rm -rf "$OUT" && mkdir -p "$OUT"
# Without Sparkle the package has no dependencies, and SwiftPM then deletes Package.resolved.
# Keep the GitHub build's pins.
if [ -f Package.resolved ]; then
  cp Package.resolved "$OUT/Package.resolved"
  trap 'cp "$OUT/Package.resolved" Package.resolved' EXIT
fi

BINARIES=()
for ARCH in arm64 x86_64; do
  LOG="$OUT/build-$ARCH.log"
  # PAWFORMANCE_APPSTORE makes Package.swift leave out Sparkle (the App Store does the updating).
  PAWFORMANCE_APPSTORE=1 swift build -c release --product Pawformance --triple "$ARCH-apple-macosx13.0" \
    --build-path .build-appstore -Xswiftc -DAPPSTORE >"$LOG" 2>&1 \
    || { echo "  ✗ $ARCH build failed (see $LOG)"; exit 1; }
  BINARIES+=(".build-appstore/$ARCH-apple-macosx/release/Pawformance")
  echo "  ✓ $ARCH"
done

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/Pawformance"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"
# Translations: the String Catalog becomes <language>.lproj folders (no Xcode needed).
LANGUAGES="$(python3 scripts/compile-strings.py Resources/Localizable.xcstrings "$APP/Contents/Resources")"
LOCALIZATIONS="$(printf '<string>%s</string>' $LANGUAGES)"
echo "  ✓ $(echo $LANGUAGES | wc -w | tr -d ' ') languages"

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
  <key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
  <key>ITSAppUsesNonExemptEncryption</key><false/>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>© 2026 Dusan Morhac. MIT License.</string>
</dict>
</plist>
PLIST

# Sandboxed, and nothing else: Pawformance needs no network, files or devices of its own.
ENTITLEMENTS="$OUT/Pawformance.entitlements"
if [ -n "${APP_IDENTITY:-}" ]; then
  [ -f "${PROVISIONING_PROFILE:-}" ] || { echo "PROVISIONING_PROFILE must point to the Mac App Store profile for $BUNDLE_ID"; exit 1; }
  # A profile downloaded with a browser carries com.apple.quarantine, which the App Store rejects
  # (error 91109), so copy the contents only, without extended attributes.
  cat "$PROVISIONING_PROFILE" > "$APP/Contents/embedded.provisionprofile"
  cat > "$ENTITLEMENTS" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>com.apple.security.app-sandbox</key><true/>
  <key>com.apple.application-identifier</key><string>$TEAM_ID.$BUNDLE_ID</string>
  <key>com.apple.developer.team-identifier</key><string>$TEAM_ID</string>
</dict>
</plist>
PLIST
  echo "▸ Signing with $APP_IDENTITY"
  xattr -cr "$APP" 2>/dev/null || true # clear any other extended attributes before signing
  codesign --force --options runtime --timestamp --entitlements "$ENTITLEMENTS" --sign "$APP_IDENTITY" "$APP"
else
  cat > "$ENTITLEMENTS" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>com.apple.security.app-sandbox</key><true/>
</dict>
</plist>
PLIST
  echo "▸ Ad-hoc signing (sandboxed, for local testing only)"
  codesign --force --entitlements "$ENTITLEMENTS" --sign - "$APP"
fi
codesign --verify --strict "$APP"
echo "  architectures: $(lipo -archs "$APP/Contents/MacOS/Pawformance")"
echo "  sandboxed: $(codesign -d --entitlements - --xml "$APP" 2>/dev/null | grep -c app-sandbox)"

# The App Store binary must not reference the private sensor APIs at all, nor Sparkle.
if strings "$APP/Contents/MacOS/Pawformance" | grep -qE "IOHIDEventSystemClient|AppleSMC|system_profiler"; then
  echo "✗ The App Store binary still references private sensor APIs"; exit 1
fi
if otool -L "$APP/Contents/MacOS/Pawformance" | grep -q Sparkle; then
  echo "✗ The App Store binary links Sparkle"; exit 1
fi
# ...and no file in the bundle may carry the quarantine attribute.
if xattr -lr "$APP" 2>/dev/null | grep -q "com.apple.quarantine"; then
  echo "✗ Files in the app still carry com.apple.quarantine:"; xattr -lr "$APP" | grep quarantine; exit 1
fi

if [ -n "${APP_IDENTITY:-}" ]; then
  [ -n "${INSTALLER_IDENTITY:-}" ] || { echo "INSTALLER_IDENTITY is needed to sign the .pkg"; exit 1; }
  echo "▸ Packaging"
  productbuild --component "$APP" /Applications --sign "$INSTALLER_IDENTITY" "$OUT/Pawformance.pkg"
  pkgutil --check-signature "$OUT/Pawformance.pkg" | head -3
  echo "✓ Done: $OUT/Pawformance.pkg (upload it with Transporter)"
else
  echo "✓ Done: $APP (ad-hoc, sandboxed)"
fi
