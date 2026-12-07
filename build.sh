#!/bin/bash
# Builds AppGrid.app into ./build (ad-hoc signed, for local use).
#
# 💡 Tips
#   ./build.sh               build for this Mac
#   UNIVERSAL=1 ./build.sh   build for Apple silicon + Intel (for sharing)
#   ./install.sh             build and install in one go
set -euo pipefail
cd "$(dirname "$0")"

ARCH_FLAGS=()
if [ "${UNIVERSAL:-0}" = 1 ]; then
    ARCH_FLAGS=(--arch arm64 --arch x86_64)
fi

# Keep the version in Info.plist and in AppInfo.swift the same.
plist_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
code_version="$(sed -n 's/.*static let version = "\(.*\)".*/\1/p' Sources/AppGrid/AppInfo.swift)"
if [ "$plist_version" != "$code_version" ]; then
    echo "Version mismatch: Info.plist says $plist_version, AppInfo.swift says $code_version" >&2
    exit 1
fi

# With only the Command Line Tools (no Xcode), the macOS 27 SDK's SwiftUI needs a macro
# plugin (SwiftUIMacros) that the tools don't ship, so @State fails to compile.
# If the default SDK fails, retry with the newest older SDK that is installed.
# Seeing errors and then "Retrying with ..." is expected in that case.
if ! swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}; then
    default_sdk="$(cd "$(xcrun --show-sdk-path)" && pwd -P)"
    built=0
    for sdk in $(ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX[0-9]*.sdk 2>/dev/null | sort -r); do
        real="$(cd "$sdk" && pwd -P)"
        [ "$real" = "$default_sdk" ] && continue
        echo "Retrying with $real"
        if SDKROOT="$real" swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}; then built=1; break; fi
    done
    [ "$built" = 1 ] || { echo "Build failed with every installed SDK." >&2; exit 1; }
fi

BIN="$(swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path 2>/dev/null || echo .build/release)/AppGrid"
[ -f "$BIN" ] || BIN="$(find .build -path '*Release*' -name AppGrid -type f -perm -111 | head -1)"

APP="build/AppGrid.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/AppGrid"
cp Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"

echo "Built: $APP (AppGrid $plist_version)"
echo "Run:   open $APP"
