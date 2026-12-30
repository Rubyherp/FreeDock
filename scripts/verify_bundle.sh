#!/bin/bash
# Usage: scripts/verify_bundle.sh [app-bundle] [expected-version] [expected-build]
#
# Shared by the Package job (structure and architectures only) and the release
# workflow (which also pins Info.plist to the resolved version and build number).
set -euo pipefail

BUNDLE="${1:-build/FreeDock.app}"
PLIST="$BUNDLE/Contents/Info.plist"
BIN="$BUNDLE/Contents/MacOS/FreeDock"

for resource in LICENSE AppIcon.icns SupportQR.png; do
    test -s "$BUNDLE/Contents/Resources/$resource" || { echo "Missing $resource" >&2; exit 1; }
done
plutil -lint "$PLIST"
codesign --verify --deep --strict "$BUNDLE"
lipo "$BIN" -verify_arch arm64
lipo "$BIN" -verify_arch x86_64

if [ "$#" -ge 3 ]; then
    BUILT_VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")
    [ "$BUILT_VERSION" = "$2" ] || { echo "::error::Bundle CFBundleShortVersionString '$BUILT_VERSION' does not match '$2'."; exit 1; }
    BUILT_BUILD=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST")
    [ "$BUILT_BUILD" = "$3" ] || { echo "::error::Bundle CFBundleVersion '$BUILT_BUILD' does not match '$3'."; exit 1; }
fi
