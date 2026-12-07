#!/bin/sh
# Builds DualDock.app into ./build. Pass --install to copy it to /Applications and launch it.
set -e
cd "$(dirname "$0")"

APP=build/DualDock.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>DualDock</string>
  <key>CFBundleDisplayName</key><string>DualDock</string>
  <key>CFBundleIdentifier</key><string>local.dualdock.app</string>
  <key>CFBundleExecutable</key><string>DualDock</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key>
  <string>DualDock uses System Events to move the Dock to the edge you chose for each display.</string>
</dict>
</plist>
PLIST

swiftc -O -swift-version 5 \
  -target "$(uname -m)-apple-macos13.0" \
  Sources/main.swift -o "$APP/Contents/MacOS/DualDock"

# Sign with a real identity when available so macOS keeps the Accessibility permission across
# rebuilds (ad-hoc signatures change every build and the permission silently stops working).
IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | grep -m1 -o '"Apple Development[^"]*"' | tr -d '"')
if [ -n "$IDENTITY" ]; then
  codesign --force --sign "$IDENTITY" "$APP"
else
  codesign --force --sign - "$APP"
fi
echo "Built $APP"

if [ "$1" = "--install" ]; then
  pkill -x DualDock 2>/dev/null || true
  rm -rf /Applications/DualDock.app
  cp -R "$APP" /Applications/
  open /Applications/DualDock.app
  echo "Installed to /Applications and launched."
fi
