#!/bin/bash
# Show a temporary FreeDock build with a disposable profile and a local wallpaper.
set -euo pipefail
if [[ $# != 1 || ! -f "$1" ]]; then
  echo "Usage: $0 /path/to/wallpaper.jpg (see docs/readme/README.md)" >&2
  exit 1
fi
command -v cwebp >/dev/null || { echo "Install cwebp to encode README images." >&2; exit 1; }
scratch=$(mktemp -d "${TMPDIR:-/tmp}/FreeDock-showcase.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
cp "$1" "$scratch/wallpaper.jpg"
cd "$(dirname "$0")/../.."
cp Package.swift "$scratch/"
cp -R Sources "$scratch/"
mkdir -p "$scratch/Tests/FreeDockTests" "$scratch/home"
touch "$scratch/Tests/FreeDockTests/Empty.swift"
cp scripts/showcase/main.swift "$scratch/Sources/FreeDock/main.swift"
swift build --package-path "$scratch"
bin=$(swift build --package-path "$scratch" --show-bin-path)
CFFIXED_USER_HOME="$scratch/home" "$bin/FreeDock" "$scratch" "$PWD/docs/logo.png"
cwebp -quiet -lossless -m 6 "$scratch/settings.png" -o "$scratch/appearance.webp"
cwebp -quiet -q 90 -m 6 -sharp_yuv "$scratch/multiple.png" -o "$scratch/multiple-docks.webp"
cwebp -quiet -q 92 -m 6 -sharp_yuv "$scratch/quick.png" -o "$scratch/quick-launch.webp"
cwebp -quiet -q 92 -m 6 -sharp_yuv "$scratch/folder.png" -o "$scratch/folder-stack.webp"
cp "$scratch"/*.webp docs/readme/
cp "$scratch/social.png" docs/social-preview.png
