#!/bin/bash
# AppGrid — one-step install from source.
#
#   ./install.sh
#
# It builds the app, puts it in /Applications and opens it. That's all. 🎉
# 💡 Tip: run it again any time to update to the code you have now.
set -euo pipefail
cd "$(dirname "$0")"

say() { printf "\033[1;34m▸\033[0m %s\n" "$*"; }

# 1. Swift needs Apple's Command Line Tools.
if ! xcode-select -p >/dev/null 2>&1; then
    say "Apple's Command Line Tools are needed. A window will open: click Install,"
    say "wait until it finishes, then run ./install.sh again."
    xcode-select --install || true
    exit 1
fi

# 2. Build.
say "Building AppGrid… (first time takes about a minute)"
./build.sh >/tmp/appgrid-build.log 2>&1 || { echo "Build failed, see /tmp/appgrid-build.log" >&2; exit 1; }

# 3. Install (into ~/Applications if /Applications is not writable).
DEST="/Applications"
[ -w "$DEST" ] || DEST="$HOME/Applications"
mkdir -p "$DEST"
# Quit a running copy and wait until it is really gone.
pkill -x AppGrid 2>/dev/null || true
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x AppGrid >/dev/null || break; sleep 0.3; done
rm -rf "$DEST/AppGrid.app"
cp -R build/AppGrid.app "$DEST/"
say "Installed to $DEST/AppGrid.app"

# 4. Open (Launch Services can need a moment to notice the new copy).
for _ in 1 2 3; do open "$DEST/AppGrid.app" 2>/dev/null && break; sleep 1; done

cat <<'TIPS'

  ✨ AppGrid is running — look for the grid icon in the menu bar.

  💡 Tips
     • Pinch with thumb + three fingers to open it. Esc closes it.
     • Menu bar icon → Pinch Gesture → "AppGrid only" turns Apple's pinch off.
     • Drag an app onto another app to make a folder.
     • Menu bar icon → Settings… for colors, opacity, icon size, open at login.
     • To remove it: ./uninstall.sh

TIPS
