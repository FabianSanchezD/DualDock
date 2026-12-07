#!/bin/sh
# Builds DualDock.app into ./build.
#   ./build.sh            build only
#   ./build.sh --install  also copy to /Applications and launch
set -e
cd "$(dirname "$0")"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/DualDock"

APP=build/DualDock.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp "$BIN" "$APP/Contents/MacOS/DualDock"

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
