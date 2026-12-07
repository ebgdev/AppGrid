#!/bin/bash
# AppGrid — remove it and give the pinch gesture back to macOS.
#
#   ./uninstall.sh                 remove the app, keep your layout and settings
#   ./uninstall.sh --forget        also delete your layout, folders and settings
set -euo pipefail

pkill -x AppGrid 2>/dev/null || true
rm -rf "/Applications/AppGrid.app" "$HOME/Applications/AppGrid.app"

# Login item added by hand in an older setup, if any.
AGENT="$HOME/Library/LaunchAgents/dev.appgrid.AppGrid.plist"
if [ -f "$AGENT" ]; then
    launchctl bootout "gui/$(id -u)/dev.appgrid.AppGrid" 2>/dev/null || true
    rm -f "$AGENT"
fi

# Turn Apple's own pinch (Launchpad / Apps) back on.
for d in com.apple.AppleMultitouchTrackpad com.apple.driver.AppleBluetoothMultitouch.trackpad; do
    defaults write "$d" TrackpadFourFingerPinchGesture -int 2
    defaults write "$d" TrackpadFiveFingerPinchGesture -int 2
done
defaults write com.apple.dock showLaunchpadGestureEnabled -bool true
/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u 2>/dev/null || true
killall Dock 2>/dev/null || true

if [ "${1:-}" = "--forget" ]; then
    defaults delete dev.appgrid.AppGrid 2>/dev/null || true
    echo "AppGrid removed, together with your layout and settings."
else
    echo "AppGrid removed. Your layout and settings are kept in case you come back. 👋"
fi
