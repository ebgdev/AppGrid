#!/bin/bash
# Makes dist/AppGrid-<version>.dmg: a universal (Apple silicon + Intel) app on a
# styled window — "To install, drag AppGrid to Applications" — with an arrow
# pointing at an Applications shortcut.
#
# 💡 Tips
#   • The background is drawn by Resources/dmg/render-background.swift. Edit it, run
#     this script again, done.
#   • The first run asks to let Terminal control Finder: say OK. Finder is what
#     saves the window layout into the DMG.
set -euo pipefail
cd "$(dirname "$0")"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
VOLNAME="AppGrid $VERSION"
# Window layout, in points. Keep in step with render-background.swift.
WIN_W=660; WIN_H=600
APP_X=170; APPS_X=490; ICON_SIZE=128
# Icon centre height; the arrow in the background is drawn at y 270.
ICON_Y=266

UNIVERSAL=1 ./build.sh

# Background: 1x + 2x in one TIFF, so it is sharp on Retina screens too.
SDK_ARGS=()
for sdk in /Library/Developer/CommandLineTools/SDKs/MacOSX26*.sdk; do [ -d "$sdk" ] && SDK_ARGS=(-sdk "$sdk"); done
swift ${SDK_ARGS[@]+"${SDK_ARGS[@]}"} Resources/dmg/render-background.swift
WORK="$(mktemp -d)"
tiffutil -cathidpicheck Resources/dmg/background.png Resources/dmg/background@2x.png -out "$WORK/background.tiff" >/dev/null

# Stage the disk contents.
STAGE="$WORK/stage"
mkdir -p "$STAGE/.background"
cp -R build/AppGrid.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
cp "$WORK/background.tiff" "$STAGE/.background/background.tiff"
cp Resources/AppIcon.icns "$STAGE/.VolumeIcon.icns"

# Writable image first, so Finder can store the layout in it.
hdiutil detach "/Volumes/$VOLNAME" -quiet 2>/dev/null || true
hdiutil create -volname "$VOLNAME" -srcfolder "$STAGE" -fs HFS+ -format UDRW -ov "$WORK/rw.dmg" >/dev/null
MOUNT="$(hdiutil attach -readwrite -noverify -noautoopen "$WORK/rw.dmg" | awk -F'\t' '/\/Volumes\//{print $NF}')"

# Custom volume icon (the app icon on the mounted disk), if SetFile is around.
if command -v SetFile >/dev/null; then SetFile -a C "$MOUNT"; fi
chflags hidden "$MOUNT/.background" "$MOUNT/.VolumeIcon.icns" 2>/dev/null || true

osascript <<OSA
tell application "Finder"
    tell disk "$VOLNAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {200, 120, 200 + $WIN_W, 120 + $WIN_H + 28}
        set opts to the icon view options of container window
        set arrangement of opts to not arranged
        set icon size of opts to $ICON_SIZE
        set text size of opts to 13
        set background picture of opts to file ".background:background.tiff"
        set position of item "AppGrid.app" of container window to {$APP_X, $ICON_Y}
        set position of item "Applications" of container window to {$APPS_X, $ICON_Y}
        -- With "show all files" on, hidden files appear too: line them up at the bottom,
        -- under the faint line in the background, away from the title.
        set hx to 90
        repeat with f in {".background", ".VolumeIcon.icns", ".fseventsd", ".DS_Store", ".Trashes"}
            try
                set position of item f of container window to {hx, 486}
                set hx to hx + 160
            end try
        end repeat
        update without registering applications
        delay 1
        close
    end tell
end tell
OSA

sync
hdiutil detach "$MOUNT" -quiet

mkdir -p dist
DMG="dist/AppGrid-$VERSION.dmg"
rm -f "$DMG"
hdiutil convert "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -o "$DMG" >/dev/null
rm -rf "$WORK"
echo "Made: $DMG"
