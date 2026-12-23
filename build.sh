#!/usr/bin/env bash
# Builds Capitalize.app into ./build.
#   ./build.sh            build only
#   ./build.sh install    also copy to /Applications and launch
#
# Environment:
#   VERSION=1.2.0         stamps CFBundleShortVersionString (default: value in Info.plist)
#   BUILD_NUMBER=42       stamps CFBundleVersion (default: git commit count)
#   SIGN_IDENTITY="..."   codesigning identity; "-" for ad-hoc (default: first Developer ID /
#                         Apple Development identity in the keychain, else ad-hoc)
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="Capitalize"
BUILD_DIR="build"
APP="$BUILD_DIR/$APP_NAME.app"
ARCHS=(--arch arm64 --arch x86_64)

swift build -c release "${ARCHS[@]}"
BIN_DIR="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
ditto "$BIN_DIR/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"

PLIST="$APP/Contents/Info.plist"
if [[ -n "${VERSION:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
fi
BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$PLIST"

# A stable signing identity keeps the Accessibility permission across rebuilds.
if [[ -z "${SIGN_IDENTITY:-}" ]]; then
    IDENTITIES="$(security find-identity -v -p codesigning || true)"
    SIGN_IDENTITY="$(awk -F'"' '/Developer ID Application/ {print $2; exit}' <<<"$IDENTITIES")"
    [[ -z "$SIGN_IDENTITY" ]] && SIGN_IDENTITY="$(awk -F'"' '/Apple Development/ {print $2; exit}' <<<"$IDENTITIES")"
    SIGN_IDENTITY="${SIGN_IDENTITY:--}"
fi
TIMESTAMP=(--timestamp)
[[ "$SIGN_IDENTITY" == "-" ]] && TIMESTAMP=(--timestamp=none)
sign() { codesign --force --options runtime "${TIMESTAMP[@]}" --sign "$SIGN_IDENTITY" "$@"; }

# Sign Sparkle inside-out, as its documentation describes.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
sign "$SPARKLE/Versions/B/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$SPARKLE/Versions/B/XPCServices/Downloader.xpc"
sign "$SPARKLE/Versions/B/Autoupdate"
sign "$SPARKLE/Versions/B/Updater.app"
sign "$SPARKLE"
sign "$APP"
codesign --verify --deep --strict "$APP"

VERSION_STRING="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST") ($BUILD_NUMBER)"
echo "Built $APP $VERSION_STRING, signed with: $SIGN_IDENTITY"

if [[ "${1:-}" == "install" ]]; then
    pkill -x "$APP_NAME" 2>/dev/null || true
    sleep 0.5
    rm -rf "/Applications/$APP_NAME.app"
    ditto "$APP" "/Applications/$APP_NAME.app"
    open "/Applications/$APP_NAME.app"
    echo "Installed and launched /Applications/$APP_NAME.app"
fi
