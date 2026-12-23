#!/usr/bin/env bash
# Packages build/Capitalize.app (run ./build.sh first) into build/Capitalize-<version>.dmg.
#
# Notarization (needs a Developer ID Application certificate), either:
#   NOTARY_PROFILE=name                       a profile saved with `xcrun notarytool store-credentials`
#   NOTARY_APPLE_ID, NOTARY_TEAM_ID, NOTARY_PASSWORD (app-specific password)
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/Capitalize.app"
[[ -d "$APP" ]] || { echo "error: $APP not found; run ./build.sh first" >&2; exit 1; }

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
DMG="build/Capitalize-$VERSION.dmg"
STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT

ditto "$APP" "$STAGING/Capitalize.app"
ln -s /Applications "$STAGING/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "Capitalize $VERSION" -srcfolder "$STAGING" -fs HFS+ -format UDZO -ov "$DMG"

# Sign the disk image with the same identity as the app (skipped for ad-hoc builds).
SIGNATURE_INFO="$(codesign -dvv "$APP" 2>&1 || true)"
IDENTITY="$(awk -F= '/^Authority=/ {print $2; exit}' <<<"$SIGNATURE_INFO")"
if [[ -n "$IDENTITY" ]]; then
    codesign --force --timestamp --sign "$IDENTITY" "$DMG"
fi

if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
elif [[ -n "${NOTARY_APPLE_ID:-}" && -n "${NOTARY_TEAM_ID:-}" && -n "${NOTARY_PASSWORD:-}" ]]; then
    xcrun notarytool submit "$DMG" --apple-id "$NOTARY_APPLE_ID" --team-id "$NOTARY_TEAM_ID" \
        --password "$NOTARY_PASSWORD" --wait
    xcrun stapler staple "$DMG"
else
    echo "note: not notarized (no notary credentials set)" >&2
fi

echo "$DMG"
