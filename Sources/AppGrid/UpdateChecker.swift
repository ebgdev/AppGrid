import AppKit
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
    /// A newer AppGrid was installed in place; it starts when the grid is next closed.
    @Published private(set) var readyToRestart = false
    private var dmgURL: URL?
    private var installing = false
    let releasesURL = URL(string: "https://github.com/ebgdev/AppGrid/releases/latest")!
    private let apiURL = URL(string: "https://api.github.com/repos/ebgdev/AppGrid/releases/latest")!
    private var timer: Timer?

    var enabled: Bool {
        UserDefaults.standard.object(forKey: Prefs.checkUpdates) as? Bool ?? true
    }

    /// Install new versions by itself (asked once at first launch; Settings → General).
    var automatic: Bool { UserDefaults.standard.bool(forKey: Prefs.autoUpdate) }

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
            let assets = json["assets"] as? [[String: Any]] ?? []
            let dmg = assets.compactMap { $0["browser_download_url"] as? String }
                .first { $0.hasSuffix(".dmg") }
            DispatchQueue.main.async {
                guard let self = self else { return }
                let newer = Self.isNewer(latest, than: AppInfo.version)
                self.available = newer ? latest : nil
                self.dmgURL = dmg.flatMap(URL.init(string:))
                if newer, self.automatic { self.install(latest) }
            }
        }.resume()
    }

    // MARK: - Installing

    /// Downloads the new DMG, checks the app inside, and swaps it in for the running one.
    /// If any step fails nothing changes, and the quiet "new version" sign stays.
    func install(_ version: String) {
        guard !installing, !readyToRestart, let url = dmgURL,
              url.host == "github.com", url.path.hasPrefix("/ebgdev/AppGrid/") else { return }
        installing = true
        URLSession.shared.downloadTask(with: url) { [weak self] file, _, _ in
            let ok = file.map { Self.swapIn(dmg: $0, version: version) } ?? false
            DispatchQueue.main.async {
                self?.installing = false
                if ok { self?.readyToRestart = true }
            }
        }.resume()
    }

    private static func run(_ tool: String, _ args: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = Pipe()
        p.standardError = Pipe()
        do { try p.run() } catch { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    private static func swapIn(dmg: URL, version: String) -> Bool {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("AppGrid-update-\(UUID().uuidString)")
        let mount = work.appendingPathComponent("mnt")
        let staged = work.appendingPathComponent("AppGrid.app")
        defer {
            _ = run("/usr/bin/hdiutil", ["detach", mount.path, "-quiet", "-force"])
            try? fm.removeItem(at: work)
        }
        guard (try? fm.createDirectory(at: mount, withIntermediateDirectories: true)) != nil,
              run("/usr/bin/hdiutil", ["attach", dmg.path, "-nobrowse", "-readonly", "-quiet",
                                       "-mountpoint", mount.path]) else { return false }
        let source = mount.appendingPathComponent("AppGrid.app")
        // Same app, the version the release page promised, and an intact signature.
        guard let info = Bundle(url: source)?.infoDictionary,
              info["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              info["CFBundleShortVersionString"] as? String == version,
              run("/usr/bin/ditto", [source.path, staged.path]),
              run("/usr/bin/codesign", ["--verify", "--deep", staged.path]) else { return false }
        _ = run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", staged.path])
        return (try? fm.replaceItemAt(Bundle.main.bundleURL, withItemAt: staged)) != nil
    }

    /// Starts the newly installed copy and quits this one.
    func restart() {
        let path = Bundle.main.bundlePath.replacingOccurrences(of: "'", with: "'\\''")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "sleep 1; /usr/bin/open '\(path)'"]
        try? p.run()
        NSApp.terminate(nil)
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
