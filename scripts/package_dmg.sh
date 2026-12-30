#!/bin/bash
# Package the existing, verified app without changing its signature.
set -euo pipefail
cd "$(dirname "$0")/.."
app=build/FreeDock.app
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
[[ "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]] || exit 1
case "${1:-}" in
    --distribution) suffix="" ;;
    --local-test) suffix="-local-test" ;;
    *) echo "Usage: $0 --local-test | --distribution" >&2; exit 1 ;;
esac
./scripts/verify_bundle.sh "$app"
stage=$(mktemp -d "${TMPDIR:-/tmp}/FreeDock.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/FreeDock.app"
ln -s /Applications "$stage/Applications"
dmg="build/FreeDock-$version$suffix.dmg"
hdiutil create -volname "FreeDock $version$suffix" -srcfolder "$stage" \
    -fs HFS+ -ov -format UDZO "$dmg"
hdiutil verify "$dmg"
