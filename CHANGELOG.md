# Changelog

All notable changes to AppGrid are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [1.3.2] — 2026-12-23

### Changed
- In wiggle mode only the icon and its delete badge wiggle; the names stay still.
- Wiggle mode uses much less CPU: about 29% of a core instead of 109% on the Mac we measured.

## [1.3.1] — 2026-12-23

### Fixed
- Closing the grid while the icons wiggle no longer keeps AppGrid busy in the background
  (it went on using about 170% CPU on the Mac we measured; now about 0%).
- Swiping, long press and the arrow keys use the new grid size right after you change the
  rows or columns, or open the grid on another screen. Before, the last pages could be
  out of reach until AppGrid was restarted.

### Changed
- Far fewer wakeups while the grid is hidden: about 40 a minute instead of 280.
- Only the page on screen wiggles, so wiggle mode uses less CPU.
- The first letter of a search shows its results faster.
- Less work for each trackpad touch.

## [1.3.0] — 2026-12-21

### Added
- Update check: at launch and once a day AppGrid reads the latest release on GitHub.
  A newer version shows as a blue dot on the menu bar icon (and a badge on the Dock icon),
  a "New version" line in the menu and a small note under the search field. No pop-ups.
  Turn it off in Settings → General → Check for updates.
- A three-step welcome at first launch: keep AppGrid updated silently and open at login
  (both on by default), add it to the Dock, and star or sponsor the project.
- Automatic updates (asked in the welcome, recommended): AppGrid downloads the new release from
  GitHub, checks it (same app, expected version, valid signature), swaps it in and
  restarts when the grid is closed. Settings → General → Install updates automatically.
- Sponsor links: "Sponsor AppGrid ♥" in the menu bar menu, in Settings and in the welcome
  window, opening GitHub Sponsors.
- Show in Dock: AppGrid is added to (or removed from) the Dock for you; clicking its
  Dock icon, or opening AppGrid again from Spotlight or Finder, opens the grid like
  Launchpad. Offered once at first launch; turn it on or off any time from the menu bar
  icon → Show in Dock or in Settings → General.
- New apps: a blue dot before the name of an app installed since AppGrid last looked,
  until you open it (from anywhere).
- Delete App Store apps like in Launchpad: hold an icon until the icons wiggle, click
  the × on an App Store app and confirm. The app goes to the Trash; Finder asks for your
  password when needed. A click anywhere or Esc stops the wiggling.

## [1.2.0] — 2026-12-09

### Added
- Spreading the fingers apart closes the grid, like Launchpad (fingers together still opens it).

### Changed
- Opening and closing are slower and smoother: the desktop blurs and darkens gradually
  while the icons settle from slightly larger (0.35 s open, 0.25 s close).
- Pages follow two fingers on the trackpad live, until they lift: you can start towards
  the next page and still go back. A quick flick is enough to turn the page, and the
  page glides into place with a soft spring.
- Pages are a full screen width apart, so the next page slides in from the screen edge
  instead of being cut off by a visible frame at the sides.
- The page keeps the speed of your fingers when they lift, and follows them a bit further
  per swipe.
- Icons are about 16% larger by default.
- Swiping is much smoother: moving the pages no longer redraws every icon on each
  trackpad event; each page is drawn once into a GPU texture and only slid.

## [1.1.0] “Lagoon” — 2026-12-08

### Changed
- Only a click on an icon or its name opens the app; a click on the empty space around
  icons (or at the edges) closes the grid instead of opening a neighbouring app.
- Clicks in the first 0.35 s after the grid opens are ignored, so lifting the fingers
  after the pinch can no longer open an app by accident.
- Dragging from the empty space around icons turns the page instead of moving an icon.
- The pinch is recognized sooner and more reliably: fingers that land or lift mid-pinch
  no longer reset the measurement, and a slightly smaller pinch is enough.

- The grid stays on the desktop it was opened on instead of appearing on every desktop.
- Swiping to another desktop or switching to another app closes the grid at once.

### Added
- Icons grow a little while the pointer is over them, like the Dock
  (Settings → Grid → Grow icon on hover).

## [1.0.0] “Lagoon” — 2026-12-07

First public release.

### Added
- Full-screen app grid with pages, search (also inside folders) and page dots.
- Pinch to open (thumb + three fingers, or five fingers), with a menu to choose
  *AppGrid only*, *Both* or *Apple only*.
- Drag to reorder; hold an icon at the edge to move it to another page. The order is
  saved by bundle ID and survives restarts; new apps go to the end.
- Folders: drop an app on another to make one; open, rename, reorder inside, drag out.
- Settings window: background color and opacity, desktop blur, folder panel color and
  opacity, backdrop blur and dim, icon size, columns and rows, labels, text color,
  open at login.
- Esc closes an open folder, otherwise the grid, at once.
- Opens on the screen the pointer is on, on the page you last viewed.
- Turkish and English menus, following the system language.
- `install.sh`, `uninstall.sh`, `make-dmg.sh` and a drag-to-Applications DMG.

[1.3.2]: https://github.com/ebgdev/AppGrid/releases/tag/v1.3.2
[1.3.1]: https://github.com/ebgdev/AppGrid/releases/tag/v1.3.1
[1.3.0]: https://github.com/ebgdev/AppGrid/releases/tag/v1.3.0
[1.2.0]: https://github.com/ebgdev/AppGrid/releases/tag/v1.2.0
[1.1.0]: https://github.com/ebgdev/AppGrid/releases/tag/v1.1.0
[1.0.0]: https://github.com/ebgdev/AppGrid/releases/tag/v1.0.0
