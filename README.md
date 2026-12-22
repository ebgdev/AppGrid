<p align="center"><img src="Resources/AppIcon.png" width="160" alt="AppGrid icon"></p>

<h1 align="center">AppGrid</h1>
<p align="center"><b>1.3.1 “Lagoon”</b> · by ebgdev · <a href="mailto:ebgdev@proton.me">ebgdev@proton.me</a> · MIT</p>

<p align="center">
  <a href="https://github.com/ebgdev/AppGrid/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/ebgdev/AppGrid"></a>
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-blue"></a>
  <img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-black">
  <a href="https://github.com/ebgdev/AppGrid/actions/workflows/build.yml"><img alt="Build" src="https://github.com/ebgdev/AppGrid/actions/workflows/build.yml/badge.svg"></a>
  <a href="https://github.com/sponsors/ebgdev"><img alt="Sponsor" src="https://img.shields.io/github/sponsors/ebgdev?label=Sponsor&logo=GitHub&color=ea4aaa"></a>
</p>

*[Türkçe](README.tr.md)*

<p align="center"><img src="docs/hero.jpg" alt="AppGrid showing a page of apps and a folder" width="100%"></p>

A full-screen app grid for macOS, in the style of the old Launchpad: blurred background, icon grid with pages, search, folders, and the trackpad pinch to open it.

Newer macOS versions replaced Launchpad with an Apps view inside Spotlight, which depends on Spotlight indexing. AppGrid reads the application folders directly, so there is no indexing delay.

Not affiliated with or endorsed by Apple. "Launchpad" and "Spotlight" are Apple trademarks and are only mentioned here to describe what this project replaces. The app uses no Apple artwork; the icons shown are the installed apps' own icons.

## Features

- **Pinch to open**: thumb + three fingers (or five fingers). Choose who answers the pinch in the menu bar item → **Pinch Gesture**: *AppGrid only* (turns Apple's pinch off for you), *Both*, or *Apple only*.
- **Your own order**: drag an icon to move it; hold it at the left or right edge to move it to another page. Saved by bundle ID and kept across restarts; newly installed apps go to the end. **Reset App Order** goes back to alphabetical.
- **Folders**: drop an app on the middle of another app to make a folder, or on a folder to add it. Click to open, click the name to rename, drag inside to reorder, drag out of the panel to take an app out. A folder holds one full page of apps (35 with the default 7 × 5 grid).
- **Search** as you type, including apps inside folders. Return launches the first result.
- **Esc** closes an open folder, otherwise closes the grid at once.
- **Settings** (menu bar item → **Settings…**): background color and opacity, desktop blur, folder panel color and opacity, how much the grid behind an open folder is blurred and dimmed, icon size, columns and rows, app names on or off, text color, open at login.
- **New apps** get a blue dot before their name until you open them.
- **Delete App Store apps**: hold an icon until the icons wiggle, click the **×** and confirm. The app goes to the Trash (your Mac may ask for your password). Esc or a click stops the wiggling.
- **Show in Dock**: offered at first launch, or turn it on from the menu bar icon → **Show in Dock** (or Settings → General). AppGrid is added to the Dock for you; click it to open the grid, like Launchpad.
- **Automatic updates** (asked once at first launch): new versions are downloaded from this repo's Releases, checked and installed in the background; AppGrid restarts when you close the grid.
- **Update check**: a blue dot on the menu bar icon (and a badge on the Dock icon) when a new version is out, no pop-ups. Its only network request is a daily read of this repo's latest release; turn it off in Settings.
- Opens on the screen the pointer is on, on the page you last looked at.
- Fast: the window is built once, icons are prepared in the background at launch, and only the visible page and its neighbours are drawn.
- Menu in Turkish or English, following the system language.

## Install — pick one

### A) Ready-made app (no tools needed)

1. Download **AppGrid-1.3.1.dmg** from [Releases](https://github.com/ebgdev/AppGrid/releases/latest), open it and drag **AppGrid** onto **Applications**.
2. Open AppGrid from Applications. The first time, macOS says it can't check the developer: open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
   (Or in Terminal: `xattr -dr com.apple.quarantine /Applications/AppGrid.app`)
3. Look for the grid icon in the menu bar. Done. 🎉

### B) Homebrew

```sh
brew install --cask ebgdev/tap/appgrid
```

Update with `brew upgrade --cask appgrid`, remove with `brew uninstall --cask appgrid`.

### C) From source, one command

```sh
git clone https://github.com/ebgdev/AppGrid.git && cd AppGrid && ./install.sh
```

It builds the app, copies it to `/Applications` and opens it. If Apple's Command Line Tools are missing it opens their installer first; run the command again afterwards. Run it again any time to update.

To remove AppGrid and give the pinch back to macOS: `./uninstall.sh` (add `--forget` to also delete your layout and settings).

### For developers

```sh
./build.sh                 # build/AppGrid.app for this Mac
UNIVERSAL=1 ./build.sh     # Apple silicon + Intel
./make-dmg.sh              # dist/AppGrid-<version>.dmg
```

The version lives in `Sources/AppGrid/AppInfo.swift` and `Info.plist` (`build.sh` stops if they differ). With only the Command Line Tools on macOS 27, the macOS 27 SDK needs a SwiftUI macro plugin that only ships with Xcode; `build.sh` then retries with an older installed SDK. Seeing errors followed by "Retrying with …" is expected. Look for 💡 comments in the code: they point at the values worth tweaking.

## Permissions

If macOS asks for Accessibility or Input Monitoring permission, allow it for AppGrid.

## Tuning the gesture

If the pinch triggers too easily or not at all, edit the constants at the top of `Sources/AppGrid/PinchGestureMonitor.swift` (`shrinkRatio`, `minPeakSpread`, `minFingers`).

## Limitations

- The gesture uses the private `MultitouchSupport` framework. It can break in a future macOS release and rules out the App Store.
- Only apps directly inside the scanned folders are listed (see `AppScanner.swift`).
- Not sandboxed; `build.sh` signs ad hoc for local use. To share a ready-built app, sign it with a Developer ID and notarize it, or users will see a Gatekeeper warning.

## Support

AppGrid is free. If it makes your Mac nicer, you can [sponsor its development on GitHub](https://github.com/sponsors/ebgdev) 💙

## Contributing

Issues and pull requests are welcome, see [CONTRIBUTING.md](CONTRIBUTING.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## License

MIT © 2026 ebgdev, see [LICENSE](LICENSE).
