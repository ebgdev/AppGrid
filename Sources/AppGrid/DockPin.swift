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

/// Shown once, the first time AppGrid starts (and once more after an update for a
/// question that is new): add AppGrid to the Dock, and install updates by itself.
/// Both are the recommended setup and both can be changed later.
struct WelcomeView: View {
    let askDock: Bool
    let askUpdates: Bool
    var onDone: (_ dock: Bool, _ updates: Bool) -> Void
    @State private var updates = true

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 72, height: 72)
            Text(askDock ? L("AppGrid'i Dock'a ekle", "Add AppGrid to the Dock")
                         : L("AppGrid kendini güncel tutsun mu?", "Keep AppGrid up to date?"))
                .font(.system(size: 17, weight: .semibold))
            if askDock {
                Text(L("Önerilen: Dock'taki simgeye tıklayınca uygulamaların açılır, Launchpad gibi. Bunu sonra menü çubuğundaki AppGrid simgesinden ya da Ayarlar'dan değiştirebilirsin.",
                       "Recommended: click its Dock icon to see your apps, like Launchpad. You can change this later from the AppGrid icon in the menu bar or in Settings."))
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if askUpdates {
                if askDock {
                    Toggle(L("Güncellemeleri arka planda otomatik yükle (önerilen)",
                             "Install updates automatically in the background (recommended)"), isOn: $updates)
                        .font(.system(size: 12))
                } else {
                    Text(L("Önerilen: yeni bir sürüm çıkınca AppGrid onu arka planda indirip kurar, ızgarayı kapattığında yeniden başlar. Ayarlar'dan kapatabilirsin.",
                           "Recommended: when a new version is out, AppGrid downloads and installs it in the background and restarts when you close the grid. Turn it off in Settings."))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 10) {
                Button(L("Şimdi Değil", "Not Now")) {
                    onDone(false, askDock && askUpdates ? updates : false)
                }
                .keyboardShortcut(.cancelAction)
                Button(askDock ? L("Dock'a Ekle (Önerilen)", "Add to Dock (Recommended)")
                               : L("Aç (Önerilen)", "Turn On (Recommended)")) {
                    onDone(askDock, askDock ? updates : true)
                }
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(.top, 4)
            HStack(spacing: 4) {
                Text(L("AppGrid ücretsiz.", "AppGrid is free."))
                Link(L("Beğenirsen destek olabilirsin ♥", "If you like it, you can sponsor it ♥"), destination: Prefs.sponsorURL)
            }
            .font(.system(size: 11))
            .foregroundColor(.secondary)
        }
        .padding(24)
        .frame(width: 400)
    }
}
