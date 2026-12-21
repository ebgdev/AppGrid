import AppKit
import SwiftUI

/// Keeps AppGrid in the Dock (or takes it out), like dragging it there yourself.
///
/// The Dock's own list lives in `com.apple.dock` → `persistent-apps`; after changing it
/// the Dock is restarted so it reads the list again (it blinks once).
enum DockPin {
    private static let dock = "com.apple.dock" as CFString
    private static let key = "persistent-apps" as CFString

    private static var apps: [[String: Any]] {
        CFPreferencesCopyAppValue(key, dock) as? [[String: Any]] ?? []
    }

    private static func isAppGrid(_ tile: [String: Any]) -> Bool {
        guard let data = tile["tile-data"] as? [String: Any] else { return false }
        if let id = data["bundle-identifier"] as? String, id == Bundle.main.bundleIdentifier { return true }
        let file = data["file-data"] as? [String: Any]
        let url = file?["_CFURLString"] as? String ?? ""
        return url.hasSuffix("/AppGrid.app/") || url.hasSuffix("/AppGrid.app")
    }

    static var isPinned: Bool { apps.contains(where: isAppGrid) }

    static func pin() {
        guard !isPinned else { return }
        let url = Bundle.main.bundleURL.absoluteString
        let tile: [String: Any] = [
            "tile-type": "file-tile",
            "tile-data": [
                "file-label": "AppGrid",
                "bundle-identifier": Bundle.main.bundleIdentifier ?? "dev.appgrid.AppGrid",
                "file-data": ["_CFURLString": url, "_CFURLStringType": 15],
            ] as [String: Any],
        ]
        save(apps + [tile])
    }

    static func unpin() {
        guard isPinned else { return }
        save(apps.filter { !isAppGrid($0) })
    }

    private static func save(_ list: [[String: Any]]) {
        CFPreferencesSetAppValue(key, list as CFArray, dock)
        CFPreferencesAppSynchronize(dock)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        p.arguments = ["Dock"]
        try? p.run()
    }
}
