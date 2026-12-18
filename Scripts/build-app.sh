#!/usr/bin/env bash
# Build Tidy.app from the SwiftPM package. Needs only Command Line Tools.
#
# Env vars (all optional):
#   ARCHS          "arm64 x86_64" (default) or e.g. "arm64" for native-only
#   SIGN_IDENTITY  Developer ID Application identity; default is ad-hoc ("-")
#   NOTARY_PROFILE notarytool keychain profile; with SIGN_IDENTITY, notarizes+staples+zips
#   APPLE_ID, APPLE_TEAM_ID, APPLE_APP_PASSWORD
#                  alternative to NOTARY_PROFILE (e.g. in CI): Apple ID, team ID and
#                  app-specific password passed straight to notarytool
#   HARDENED       1 (default) enables hardened runtime
#   OUT_DIR        output dir (default: dist)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="$(tr -d '[:space:]' < VERSION)"
OUT_DIR="${OUT_DIR:-$ROOT/dist}"
APP="$OUT_DIR/Tidy.app"
ARCHS="${ARCHS:-arm64 x86_64}"
HARDENED="${HARDENED:-1}"
BUNDLE_ID="org.tidy.Tidy"
RES_BUNDLE="Tidy_TidyCore.bundle"

ARCH_FLAGS=()
for a in $ARCHS; do ARCH_FLAGS+=(--arch "$a"); done

echo "==> Building release (${ARCHS})"
if ! swift build -c release "${ARCH_FLAGS[@]}"; then
  echo "!! Universal build failed; falling back to native arch" >&2
  ARCH_FLAGS=()
  swift build -c release
fi
BIN_DIR="$(swift build -c release "${ARCH_FLAGS[@]}" --show-bin-path)"

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Tidy" "$APP/Contents/MacOS/Tidy"

# SwiftPM's generated Bundle.module looks in Bundle.main.resourceURL first,
# i.e. Tidy.app/Contents/Resources/Tidy_TidyCore.bundle.
if [ ! -d "$BIN_DIR/$RES_BUNDLE" ]; then
  echo "!! Missing $BIN_DIR/$RES_BUNDLE" >&2; exit 1
fi
cp -R "$BIN_DIR/$RES_BUNDLE" "$APP/Contents/Resources/$RES_BUNDLE"

if [ -f "$ROOT/Scripts/AppIcon.icns" ]; then
  cp "$ROOT/Scripts/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
  ICON_KEY='<key>CFBundleIconFile</key><string>AppIcon</string>'
else
  echo "   (no Scripts/AppIcon.icns; run Scripts/make-icon.sh to build it)"
  ICON_KEY=''
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleName</key><string>Tidy</string>
  <key>CFBundleDisplayName</key><string>Tidy</string>
  <key>CFBundleExecutable</key><string>Tidy</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  $ICON_KEY
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><false/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHumanReadableCopyright</key><string>Copyright © 2026 Tidy contributors. MIT License.</string>
</dict>
</plist>
PLIST
plutil -lint "$APP/Contents/Info.plist"

echo "==> Layout"
( cd "$APP" && find . -maxdepth 3 | sort | head -20 )
lipo -info "$APP/Contents/MacOS/Tidy" || true

CS_OPTS=()
[ "$HARDENED" = "1" ] && CS_OPTS+=(--options runtime)

if [ -n "${SIGN_IDENTITY:-}" ]; then
  echo "==> Signing with Developer ID: $SIGN_IDENTITY"
  codesign --force --deep --timestamp "${CS_OPTS[@]}" -s "$SIGN_IDENTITY" "$APP"
else
  echo "==> Ad-hoc signing"
  codesign --force --deep "${CS_OPTS[@]}" -s - "$APP"
fi
codesign --verify --deep --strict --verbose=2 "$APP"

ZIP="$OUT_DIR/Tidy-$VERSION.zip"
NOTARY_AUTH=()
if [ -n "${NOTARY_PROFILE:-}" ]; then
  NOTARY_AUTH=(--keychain-profile "$NOTARY_PROFILE")
elif [ -n "${APPLE_ID:-}" ] && [ -n "${APPLE_TEAM_ID:-}" ] && [ -n "${APPLE_APP_PASSWORD:-}" ]; then
  NOTARY_AUTH=(--apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" --password "$APPLE_APP_PASSWORD")
fi
if [ -n "${SIGN_IDENTITY:-}" ] && [ ${#NOTARY_AUTH[@]} -gt 0 ]; then
  echo "==> Notarizing"
  ditto -c -k --keepParent "$APP" "$OUT_DIR/Tidy-notarize.zip"
  xcrun notarytool submit "$OUT_DIR/Tidy-notarize.zip" "${NOTARY_AUTH[@]}" --wait
  xcrun stapler staple "$APP"
  rm -f "$OUT_DIR/Tidy-notarize.zip"
  ditto -c -k --keepParent "$APP" "$ZIP"
  echo "==> Notarized and zipped: $ZIP"
else
  ditto -c -k --keepParent "$APP" "$ZIP"
  echo "==> Zipped: $ZIP (not notarized; users must right-click > Open on first launch)"
fi
echo "==> Done: $APP"
