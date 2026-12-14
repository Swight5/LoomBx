#!/usr/bin/env bash
set -euo pipefail

ROOT="/Users/chucklee/.gemini/antigravity/scratch/LoomBx"
MAC_DIR="$ROOT/macos"
ASSETS_DIR="$ROOT/assets"
OUT_DIR="$ROOT/dist/macos"
RELEASE_DIR="$ROOT/dist/releases"
APP_BUNDLE="$OUT_DIR/LoomBx.app"

mkdir -p "$OUT_DIR" "$RELEASE_DIR"

export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"

echo "==> [1/5] Running Swift Testing suite..."
cd "$MAC_DIR"
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing

echo "==> [2/5] Building release binaries (arm64 + x86_64 Universal)..."
swift build -c release --arch arm64 --arch x86_64
BIN_PATH="$MAC_DIR/.build/apple/Products/Release/LoomBx"
if [ ! -f "$BIN_PATH" ]; then
    BIN_PATH=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/LoomBx
fi

echo "Built binary: $BIN_PATH"
file "$BIN_PATH"
lipo -info "$BIN_PATH"

echo "==> [3/5] Assembling LoomBx.app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/LoomBx"
chmod +x "$APP_BUNDLE/Contents/MacOS/LoomBx"
cp "$ASSETS_DIR/LoomBx.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

cat > "$APP_BUNDLE/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>LoomBx</string>
    <key>CFBundleExecutable</key>
    <string>LoomBx</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.loombx.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>LoomBx</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>100</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 LoomBx. 100% Local Utility.</string>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>com.loombx.app</string>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>loombx</string>
            </array>
        </dict>
    </array>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Any File</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.item</string>
            </array>
        </dict>
    </array>
    <key>NSAppleEventsUsageDescription</key>
    <string>LoomBx optionally reads Finder selections, toggles Dark Mode, and controls Apple Music or Spotify locally on your Mac.</string>
    <key>NSCameraUsageDescription</key>
    <string>LoomBx uses your camera only when you explicitly open the Notch Quick Mirror preview. Nothing is ever recorded or leaves your Mac.</string>
    <key>NSScreenCaptureUsageDescription</key>
    <string>LoomBx optionally captures a screen region you select to run 100% on-device Apple Vision OCR text extraction.</string>
</dict>
</plist>
PLIST

echo "==> [4/5] Ad-hoc code signing LoomBx.app..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> [5/5] Creating macOS Universal .zip and .dmg releases..."
rm -f "$RELEASE_DIR/LoomBx-1.0.0-macos-universal.zip" "$RELEASE_DIR/LoomBx-1.0.0-macos-universal.dmg"
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$RELEASE_DIR/LoomBx-1.0.0-macos-universal.zip"

DMG_STAGE="$OUT_DIR/dmg-stage"
rm -rf "$DMG_STAGE"
mkdir -p "$DMG_STAGE"
cp -R "$APP_BUNDLE" "$DMG_STAGE/"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create -volname "LoomBx" -srcfolder "$DMG_STAGE" -ov -format UDZO "$RELEASE_DIR/LoomBx-1.0.0-macos-universal.dmg"
rm -rf "$DMG_STAGE"

echo "==> macOS build complete!"
ls -lh "$APP_BUNDLE" "$RELEASE_DIR"/LoomBx-1.0.0-macos-universal.*
