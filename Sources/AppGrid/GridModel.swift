import AppKit
import Combine

struct Folder: Identifiable, Equatable {
    /// One full grid page (7 × 5 by default), so a folder never needs to scroll.
    /// 💡 More columns/rows in Settings → bigger folders, automatically.
    static var capacity: Int { Prefs.gridSize.cols * Prefs.gridSize.rows }

    let id: String          // "folder:<uuid>"
    var name: String
    var apps: [AppItem]
}

enum GridEntry: Identifiable, Equatable {
    case app(AppItem)
    case folder(Folder)

    var id: String {
        switch self {
        case .app(let a): return a.id
        case .folder(let f): return f.id
        }
    }

    /// Key used in the saved order.
    var orderKey: String {
        switch self {
        case .app(let a): return a.orderKey
        case .folder(let f): return f.id
        }
    }

    var name: String {
        switch self {
        case .app(let a): return a.name
        case .folder(let f): return f.name
        }
    }
}

/// Holds the grid (apps and folders) and the user's own order of it.
///
/// Saved in UserDefaults:
/// - `appOrder`: top-level order, as bundle IDs (path for apps without one) and folder IDs.
/// - `folders`: `[{id, name, apps: [bundle IDs]}]`.
/// Apps that are not in the saved layout (new installs) go to the end, alphabetically.
/// Apps that are not installed now keep their saved place, so a reinstalled app comes back there.
final class GridModel: ObservableObject {
    static let orderDefaultsKey = "appOrder"
    static let foldersDefaultsKey = "folders"

    struct StoredFolder: Equatable {
        var id: String
        var name: String
        var keys: [String]
    }

    @Published private(set) var entries: [GridEntry] = []
    /// Goes up each time the grid is shown, so the view can reset its search and page.
    @Published private(set) var showCount = 0
    /// The folder shown open on top of the grid, if any.
    @Published var openFolderID: String?
    /// False while the grid is opening or closing: the icons are drawn a little larger
    /// and transparent, then animate to their place.
    @Published var presented = false
    /// Apps installed since AppGrid last looked and not opened yet: a blue dot by the name.
    @Published private(set) var newKeys: Set<String> = []
    /// Long press on an icon: the icons wiggle and App Store apps show a delete badge.
    @Published var editing = false
    /// The app waiting for "Delete?" to be answered.
    @Published var pendingDelete: AppItem?

    static let knownDefaultsKey = "knownApps"
    static let newDefaultsKey = "newApps"

    private let defaults: UserDefaults
    private var scanned: [AppItem] = []
    private var refreshing = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        newKeys = Set(defaults.stringArray(forKey: Self.newDefaultsKey) ?? [])
        // An app opened from anywhere (Dock, Spotlight, Finder) is no longer new.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if let id = app?.bundleIdentifier { self?.markOpened(id) }
        }
    }

    // MARK: - Reading

    var allApps: [AppItem] {
        entries.flatMap { entry -> [AppItem] in
            switch entry {
            case .app(let a): return [a]
            case .folder(let f): return f.apps
            }
        }
    }

    func folder(_ id: String) -> Folder? {
        for case .folder(let f) in entries where f.id == id { return f }
        return nil
    }

    private var savedOrder: [String] {
        defaults.stringArray(forKey: Self.orderDefaultsKey) ?? []
    }

    private var storedFolders: [StoredFolder] {
        let raw = defaults.array(forKey: Self.foldersDefaultsKey) as? [[String: Any]] ?? []
        return raw.compactMap { d in
            guard let id = d["id"] as? String, let name = d["name"] as? String,
                  let keys = d["apps"] as? [String] else { return nil }
            return StoredFolder(id: id, name: name, keys: keys)
        }
    }

    // MARK: - Loading

    /// Scans synchronously. Used at launch and by tests.
    func reload() {
        apply(AppScanner.scan())
    }

    /// Called right before the grid appears: the cached list is shown at once and
    /// the folders are scanned again in the background, in case apps were added or removed.
    func willShow() {
        openFolderID = nil
        editing = false
        pendingDelete = nil
        showCount += 1
        refreshInBackground()
    }

    func refreshInBackground() {
        guard !refreshing else { return }
        refreshing = true
        DispatchQueue.global(qos: .userInitiated).async {
            let fresh = AppScanner.scan()
            DispatchQueue.main.async {
                self.refreshing = false
                guard fresh.map(\.id) != self.scanned.map(\.id) else { return }
                self.apply(fresh)
                IconCache.shared.prewarm(fresh)
            }
        }
    }

    private func apply(_ apps: [AppItem]) {
        scanned = apps
        trackNewApps(apps)
        entries = Self.arrange(apps, savedOrder: savedOrder, folders: storedFolders)
    }

    /// `scanned` must be alphabetical. Saved entries take their saved place, the rest follow.
    static func arrange(_ scanned: [AppItem], savedOrder: [String], folders: [StoredFolder] = []) -> [GridEntry] {
        var byKey: [String: AppItem] = [:]
        for a in scanned where byKey[a.orderKey] == nil { byKey[a.orderKey] = a }

        var used = Set<String>()      // app ids already placed
        var folderByID: [String: Folder] = [:]
        for sf in folders {
            var apps: [AppItem] = []
            for key in sf.keys {
                if let a = byKey[key], used.insert(a.id).inserted { apps.append(a) }
            }
            if !apps.isEmpty { folderByID[sf.id] = Folder(id: sf.id, name: sf.name, apps: apps) }
        }

        var result: [GridEntry] = []
        var placedFolders = Set<String>()
        for key in savedOrder {
            if let f = folderByID[key] {
                if placedFolders.insert(key).inserted { result.append(.folder(f)) }
            } else if let a = byKey[key], used.insert(a.id).inserted {
                result.append(.app(a))
            }
        }
        for sf in folders {
            if let f = folderByID[sf.id], placedFolders.insert(sf.id).inserted { result.append(.folder(f)) }
        }
        for a in scanned where used.insert(a.id).inserted { result.append(.app(a)) }
        return result
    }

    // MARK: - Editing

    private func index(of id: String) -> Int? {
        entries.firstIndex { $0.id == id }
    }

    /// Moves an entry to `index` in the top-level list. Call `save()` when the drag ends.
    func move(id: String, to index: Int) {
        guard let from = self.index(of: id) else { return }
        let to = min(max(index, 0), entries.count - 1)
        guard from != to else { return }
        let entry = entries.remove(at: from)
        entries.insert(entry, at: to)
    }

    /// True when dropping `draggedID` on `targetID` would make or fill a folder.
    func canMerge(_ draggedID: String, into targetID: String) -> Bool {
        guard draggedID != targetID, let from = index(of: draggedID), let to = index(of: targetID),
              case .app = entries[from] else { return false }
        if case .folder(let f) = entries[to] { return f.apps.count < Folder.capacity }
        return true
    }

    /// Drops an app on another app (makes a folder) or on a folder (adds to it).
    @discardableResult
    func merge(_ draggedID: String, into targetID: String) -> Bool {
        guard canMerge(draggedID, into: targetID),
              let from = index(of: draggedID), let to = index(of: targetID),
              case .app(let app) = entries[from] else { return false }
        switch entries[to] {
        case .folder(var f):
            f.apps.append(app)
            entries[to] = .folder(f)
        case .app(let target):
            let name = L("Yeni Klasör", "New Folder")
            entries[to] = .folder(Folder(id: "folder:" + UUID().uuidString, name: name, apps: [target, app]))
        }
        entries.remove(at: from)
        return true
    }

    func moveInFolder(_ folderID: String, appID: String, to index: Int) {
        guard let fi = self.index(of: folderID), case .folder(var f) = entries[fi],
              let from = f.apps.firstIndex(where: { $0.id == appID }) else { return }
        let to = min(max(index, 0), f.apps.count - 1)
        guard from != to else { return }
        let app = f.apps.remove(at: from)
        f.apps.insert(app, at: to)
        entries[fi] = .folder(f)
    }

    /// Takes an app out of a folder and puts it right after the folder.
    /// A folder left with one app becomes that app.
    func removeFromFolder(_ folderID: String, appID: String) {
        guard let fi = index(of: folderID), case .folder(var f) = entries[fi],
              let ai = f.apps.firstIndex(where: { $0.id == appID }) else { return }
        let app = f.apps.remove(at: ai)
        switch f.apps.count {
        case 0:
            entries[fi] = .app(app)
        case 1:
            entries[fi] = .app(f.apps[0])
            entries.insert(.app(app), at: fi + 1)
        default:
            entries[fi] = .folder(f)
            entries.insert(.app(app), at: fi + 1)
        }
    }

    func renameFolder(_ folderID: String, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let fi = index(of: folderID), case .folder(var f) = entries[fi],
              f.name != trimmed else { return }
        f.name = trimmed
        entries[fi] = .folder(f)
        save()
    }

    // MARK: - New apps

    /// The first time AppGrid runs, every app counts as known. After that, an app whose
    /// key was not seen before is new until it is opened.
    private func trackNewApps(_ apps: [AppItem]) {
        let keys = Set(apps.map(\.orderKey))
        if let known = defaults.stringArray(forKey: Self.knownDefaultsKey) {
            newKeys = newKeys.union(keys.subtracting(known)).intersection(keys)
        } else {
            newKeys = []
        }
        // Only what is installed now: an app removed and installed again is new again.
        defaults.set(Array(keys), forKey: Self.knownDefaultsKey)
        defaults.set(Array(newKeys), forKey: Self.newDefaultsKey)
    }

    func markOpened(_ key: String) {
        guard newKeys.contains(key) else { return }
        newKeys.remove(key)
        defaults.set(Array(newKeys), forKey: Self.newDefaultsKey)
    }

    // MARK: - Deleting

    /// Moves an App Store app to the Trash. App Store apps belong to the system user, so
    /// this usually needs your password: then Finder does it and asks for it.
    /// `done` gets nil on success, otherwise a message to show.
    func trash(_ app: AppItem, done: @escaping (String?) -> Void) {
        NSWorkspace.shared.recycle([app.url]) { _, error in
            DispatchQueue.main.async {
                if error == nil { self.deleted(app); done(nil); return }
                DispatchQueue.global(qos: .userInitiated).async {
                    let path = app.url.path
                        .replacingOccurrences(of: "\\", with: "\\\\")
                        .replacingOccurrences(of: "\"", with: "\\\"")
                    let p = Process()
                    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                    p.arguments = ["-e", "tell application \"Finder\" to delete (POSIX file \"\(path)\" as alias)"]
                    let err = Pipe()
                    p.standardError = err
                    p.standardOutput = Pipe()
                    var message: String?
                    do {
                        try p.run()
                        p.waitUntilExit()
                        if p.terminationStatus != 0 {
                            let text = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                            message = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    } catch {
                        message = error.localizedDescription
                    }
                    DispatchQueue.main.async {
                        if !FileManager.default.fileExists(atPath: app.url.path) {
                            self.deleted(app)
                            done(nil)
                        } else {
                            done(message?.isEmpty == false ? message : error?.localizedDescription)
                        }
                    }
                }
            }
        }
    }

    private func deleted(_ app: AppItem) {
        markOpened(app.orderKey)
        refreshInBackground()
    }

    // MARK: - Saving

    func save() {
        let installed = Set(scanned.map(\.orderKey))
        let folders = entries.compactMap { e -> Folder? in
            if case .folder(let f) = e { return f }
            return nil
        }
        let present = installed.union(folders.map(\.id))

        defaults.set(Self.merge(old: savedOrder, current: entries.map(\.orderKey), present: present),
                     forKey: Self.orderDefaultsKey)

        let oldFolders = Dictionary(storedFolders.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let stored: [[String: Any]] = folders.map { f in
            let keys = Self.merge(old: oldFolders[f.id]?.keys ?? [], current: f.apps.map(\.orderKey), present: installed)
            return ["id": f.id, "name": f.name, "apps": keys]
        }
        defaults.set(stored, forKey: Self.foldersDefaultsKey)
    }

    /// Walks the old list: each slot of an entry that exists now is refilled from the new
    /// order; uninstalled apps keep their slot; folders that are gone are dropped.
    static func merge(old: [String], current: [String], present: Set<String>) -> [String] {
        var merged: [String] = []
        var ci = 0
        for key in old {
            if present.contains(key) {
                if ci < current.count { merged.append(current[ci]); ci += 1 }
            } else if !key.hasPrefix("folder:") {
                merged.append(key)
            }
        }
        merged.append(contentsOf: current[ci...])
        var seen = Set<String>()
        return merged.filter { seen.insert($0).inserted }
    }

    func resetOrder() {
        defaults.removeObject(forKey: Self.orderDefaultsKey)
        defaults.removeObject(forKey: Self.foldersDefaultsKey)
        apply(scanned.isEmpty ? AppScanner.scan() : scanned)
    }
}
