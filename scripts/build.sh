#!/bin/bash
# FreeDock build helper
# Usage: ./scripts/build.sh [--release] [--host-arch] [--disable-sandbox] [--version X.Y.Z] [--build N] [--help]

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="FreeDock"
ICON_SOURCE="$PROJECT_DIR/Resources/AppIcon.icns"
SUPPORT_QR_SOURCE="$PROJECT_DIR/docs/qr-code.png"

VERSION="1.0.0"
BUILD="1"
RELEASE=0
HOST_ARCH=0
DISABLE_SANDBOX=0

USAGE="Usage: ./scripts/build.sh [--release] [--host-arch] [--disable-sandbox] [--version X.Y.Z] [--build N] [--help]"

usage() {
    printf '%s\n' "$USAGE"
}

usage_error() {
    printf 'Error: %s\n' "$1" >&2
    usage >&2
    exit 1
}

# Flags may appear in any order; both value-taking flags consume the next word.
while [ "$#" -gt 0 ]; do
    case "$1" in
        --release)
            RELEASE=1
            shift
            ;;
        --host-arch)
            HOST_ARCH=1
            shift
            ;;
        --disable-sandbox)
            DISABLE_SANDBOX=1
            shift
            ;;
        --version)
            [ "$#" -ge 2 ] || usage_error "--version requires a value"
            VERSION="$2"
            shift 2
            ;;
        --build)
            [ "$#" -ge 2 ] || usage_error "--build requires a value"
            BUILD="$2"
            shift 2
            ;;
        --help)
            usage
            exit 0
            ;;
        *)
            usage_error "unknown argument: $1"
            ;;
    esac
done

# A malformed version or build number would land in Info.plist, where Launch
# Services and update tooling expect nibble-separated numeric components.
if [[ ! "$VERSION" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]; then
    printf 'Error: invalid --version value: %s (expected X.Y or X.Y.Z, digits and dots only)\n' "$VERSION" >&2
    exit 1
fi

if [[ ! "$BUILD" =~ ^[0-9]+$ ]]; then
    printf 'Error: invalid --build value: %s (expected a whole number)\n' "$BUILD" >&2
    exit 1
fi

echo "==> Building FreeDock..."
cd "$PROJECT_DIR"

SWIFT_BUILD_ARGS=()
if [ "$DISABLE_SANDBOX" -eq 1 ]; then
    SWIFT_BUILD_ARGS+=(--disable-sandbox)
fi
if [ "$RELEASE" -eq 1 ]; then
    SWIFT_BUILD_ARGS+=(-c release)
    if [ "$HOST_ARCH" -eq 0 ]; then
        SWIFT_BUILD_ARGS+=(--arch arm64 --arch x86_64)
    fi
fi

BIN_PATH="$(swift build ${SWIFT_BUILD_ARGS[@]+"${SWIFT_BUILD_ARGS[@]}"} --show-bin-path)"
swift build ${SWIFT_BUILD_ARGS[@]+"${SWIFT_BUILD_ARGS[@]}"}
BINARY="$BIN_PATH/$APP_NAME"

APP_BUNDLE="$PROJECT_DIR/build/$APP_NAME.app"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BINARY" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$PROJECT_DIR/LICENSE" "$APP_BUNDLE/Contents/Resources/LICENSE"

# Copy the app icon from repository assets when available.
if [ -f "$ICON_SOURCE" ]; then
    cp "$ICON_SOURCE" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
    echo "==> App icon copied from $ICON_SOURCE"
else
    echo "==> Warning: icon not found at $ICON_SOURCE, building without custom app icon"
fi

# Bundle the support QR shown in onboarding. The documentation uses the same
# source image so the app and README cannot drift apart.
if [ -f "$SUPPORT_QR_SOURCE" ]; then
    cp "$SUPPORT_QR_SOURCE" "$APP_BUNDLE/Contents/Resources/SupportQR.png"
    echo "==> Support QR copied from $SUPPORT_QR_SOURCE"
else
    echo "==> Warning: support QR not found, building without onboarding QR"
fi

# Generate Info.plist for the bundle
cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>com.freedock.app</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleVersion</key>
    <string>$BUILD</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>NSScreenCaptureUsageDescription</key>
    <string>FreeDock uses Screen Recording only to create temporary window previews while the dock switcher is open.</string>
    <key>UTExportedTypeDeclarations</key>
    <array>
        <dict>
            <key>UTTypeConformsTo</key>
            <array>
                <string>public.data</string>
            </array>
            <key>UTTypeDescription</key>
            <string>FreeDock dock item drag</string>
            <key>UTTypeIdentifier</key>
            <string>com.freedock.dock-item</string>
        </dict>
    </array>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
EOF

# SwiftPM ad-hoc signs the standalone executable. Copying it into a bundle with
# resources changes its signing context, so sign the completed app bundle before
# Launch Services opens it.
codesign --force --sign - "$APP_BUNDLE"

echo "==> App bundle created at $APP_BUNDLE"
echo "    Version: $VERSION (build $BUILD)"
echo "    Open with: open \"$APP_BUNDLE\""
