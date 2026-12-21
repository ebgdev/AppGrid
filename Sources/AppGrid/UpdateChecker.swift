import Foundation
import Combine

/// Looks for a newer AppGrid release on GitHub: at launch and then once a day.
///
/// It only reads the public "latest release" page of the repo (no account, no data sent
/// about you). A new version is shown quietly: a dot on the menu bar icon (and the Dock
/// icon when AppGrid is in the Dock), a line in the menu and a small note in the grid.
/// There is no pop-up.
/// 💡 Turn it off in Settings → General → Check for updates.
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()

    /// The newer version, e.g. "1.3.1", or nil when AppGrid is up to date.
    @Published private(set) var available: String?
    let releasesURL = URL(string: "https://github.com/ebgdev/AppGrid/releases/latest")!
    private let apiURL = URL(string: "https://api.github.com/repos/ebgdev/AppGrid/releases/latest")!
    private var timer: Timer?

    var enabled: Bool {
        UserDefaults.standard.object(forKey: Prefs.checkUpdates) as? Bool ?? true
    }

    func start() {
        check()
        // 💡 How often to look again while AppGrid keeps running: once a day.
        timer = Timer.scheduledTimer(withTimeInterval: 24 * 60 * 60, repeats: true) { [weak self] _ in
            self?.check()
        }
    }

    func check() {
        guard enabled else {
            available = nil
            return
        }
        var request = URLRequest(url: apiURL, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("AppGrid/\(AppInfo.version)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else { return }   // offline: try again later
            let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
            DispatchQueue.main.async {
                self?.available = Self.isNewer(latest, than: AppInfo.version) ? latest : nil
            }
        }.resume()
    }

    /// Compares dotted versions number by number: "1.10.0" is newer than "1.9.2".
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0
            let q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
}
