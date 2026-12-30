#!/bin/bash
# Render sample data in an isolated build. Never launch the installed app.
set -euo pipefail
cd "$(dirname "$0")/../.."
command -v cwebp >/dev/null || { echo "Install cwebp to encode README images." >&2; exit 1; }
scratch=$(mktemp -d "${TMPDIR:-/tmp}/FreeDock-showcase.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
cp Package.swift "$scratch/"
cp -R Sources "$scratch/"
mkdir -p "$scratch/Tests/FreeDockTests"
touch "$scratch/Tests/FreeDockTests/Empty.swift"
cp scripts/showcase/main.swift "$scratch/Sources/FreeDock/main.swift"
swift build --package-path "$scratch"
bin=$(swift build --package-path "$scratch" --show-bin-path)
"$bin/FreeDock" "$scratch" "$PWD/docs/logo.png"
cwebp -quiet -lossless -m 6 "$scratch/settings.png" -o docs/readme/appearance.webp
cwebp -quiet -q 93 -m 6 -sharp_yuv "$scratch/multiple.png" -o docs/readme/multiple-docks.webp
cwebp -quiet -q 93 -m 6 -sharp_yuv "$scratch/switcher.png" -o docs/readme/window-switcher.webp
cp "$scratch/social.png" docs/social-preview.png
