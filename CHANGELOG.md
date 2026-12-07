# Changelog

All notable changes to AppGrid are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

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

[1.0.0]: https://github.com/ebgdev/AppGrid/releases/tag/v1.0.0
