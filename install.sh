#!/bin/bash
# Charger Check — one-line installer.
# Clones (or updates) the source, builds the app, installs it to ~/Applications,
# adds it to Login Items, and launches it.
#
#   curl -fsSL https://raw.githubusercontent.com/umer-jahangier/mac-charger-check/main/install.sh | bash
#
set -euo pipefail

REPO="https://github.com/umer-jahangier/mac-charger-check.git"
SRC="${HOME}/Applications/mac-charger-check-src"
APP="Charger Check.app"
DEST="${HOME}/Applications"
EXEC="ChargerCheck"

say() { printf '\033[1;32m→\033[0m %s\n' "$1"; }
die() { printf '\033[1;31m✗\033[0m %s\n' "$1" >&2; exit 1; }

# 1. Prerequisites
command -v git     >/dev/null 2>&1 || die "git not found. Run: xcode-select --install"
command -v swiftc  >/dev/null 2>&1 || die "Swift toolchain not found. Run: xcode-select --install  (then re-run this)"
mkdir -p "$DEST"

# 2. Clone or update the source
if [ -d "$SRC/.git" ]; then
    say "Updating source in $SRC"
    git -C "$SRC" pull --ff-only --quiet || die "git pull failed in $SRC"
else
    say "Cloning into $SRC"
    rm -rf "$SRC"
    git clone --depth 1 --quiet "$REPO" "$SRC"
fi

# 3. Build
say "Building (Swift)…"
( cd "$SRC" && ./build.sh >/dev/null )

# 4. Install into ~/Applications (restart if already running)
pkill -x "$EXEC" 2>/dev/null || true
sleep 1
rm -rf "$DEST/$APP"
cp -R "$SRC/$APP" "$DEST/$APP"
xattr -dr com.apple.quarantine "$DEST/$APP" 2>/dev/null || true
codesign --force --deep --sign - "$DEST/$APP" >/dev/null 2>&1 || true
rm -rf "$SRC/$APP"   # keep the source tree clean (build artifact is gitignored)

# 5. Add to Login Items (only if not already there)
if ! osascript -e 'tell application "System Events" to get the name of every login item' 2>/dev/null | grep -q "Charger Check"; then
    say "Adding to Login Items"
    osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"$DEST/$APP\", hidden:false}" >/dev/null 2>&1 || true
fi

# 6. Launch
open "$DEST/$APP"
printf '\033[1;32m✓ Charger Check installed.\033[0m Look for the battery/⚡ icon in your menu bar.\n'
printf '  App:    %s\n' "$DEST/$APP"
printf '  Source: %s\n' "$SRC"
