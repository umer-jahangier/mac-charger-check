#!/bin/bash
# Build "Charger Check.app" — a menu-bar battery/charger widget. No signing identity needed.
set -euo pipefail
cd "$(dirname "$0")"

APP="Charger Check.app"
echo "Building $APP…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"

swiftc -O -parse-as-library \
    -o "$APP/Contents/MacOS/ChargerCheck" \
    Sources/Core.swift Sources/App.swift \
    -framework SwiftUI -framework AppKit

# Ad-hoc sign so the app launches without an identity.
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

echo "Done → $(pwd)/$APP"
echo "Run with:  open \"$(pwd)/$APP\""
