#!/bin/bash
set -euo pipefail

echo "==> Building Echo (release)..."
swift build -c release

BIN=.build/arm64-apple-macosx/release/Echo
NOTIFY=.build/arm64-apple-macosx/release/echo-notify

if [ ! -f "$BIN" ]; then
    echo "ERROR: Main binary not found at $BIN"
    exit 1
fi
if [ ! -f "$NOTIFY" ]; then
    echo "ERROR: echo-notify not found at $NOTIFY"
    exit 1
fi

echo "==> Assembling Echo.app..."
rm -rf build/Echo.app
mkdir -p build/Echo.app/Contents/{MacOS,Resources}

cp "$BIN" build/Echo.app/Contents/MacOS/Echo
cp "$NOTIFY" build/Echo.app/Contents/MacOS/echo-notify
cp Info.plist build/Echo.app/Contents/
printf 'APPL????' > build/Echo.app/Contents/PkgInfo

if [ -f "Sources/Echo/Resources/AppIcon.icns" ]; then
    cp Sources/Echo/Resources/AppIcon.icns build/Echo.app/Contents/Resources/
fi

echo "==> Signing (ad-hoc)..."
codesign --force --deep --sign - build/Echo.app

echo "==> Creating DMG..."
rm -f build/Echo.dmg

TMP_DIR=$(mktemp -d)
sparseimage="build/Echo.sparseimage"
rm -f "$sparseimage"

hdiutil create -size 100m -volname "Echo" -fs HFS+ -type SPARSE "$sparseimage"
hdiutil attach "$sparseimage" -mountpoint "$TMP_DIR"

cp -R build/Echo.app "$TMP_DIR/"
ln -s /Applications "$TMP_DIR/Applications"

hdiutil detach "$TMP_DIR"
hdiutil convert "$sparseimage" -format UDZO -o build/Echo.dmg
rm -f "$sparseimage"

echo "==> Done!"
echo "    App: build/Echo.app"
echo "    DMG: build/Echo.dmg"
