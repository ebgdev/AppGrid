import AppKit

struct AppItem: Identifiable, Hashable {
    let id: String      // resolved path, used for de-duplication
    let name: String
    let url: URL
    /// Stable key for the saved order: the bundle ID, or the path if the app has none.
    let orderKey: String
    /// Installed from the App Store. Only these get the delete badge, as in Launchpad.
    var fromAppStore = false
}

/// Finds installed apps by reading the folders directly.
/// Does not use Spotlight, so there is no indexing delay.
enum AppScanner {
    /// 💡 Want apps from another folder too (say ~/Developer/Apps)? Add it here.
    static var roots: [String] {
        [
            "/Applications",
            "/Applications/Utilities",
            "/System/Applications",
            "/System/Applications/Utilities",
            "/System/Cryptexes/App/System/Applications", // Safari lives here on recent macOS
            NSHomeDirectory() + "/Applications",
        ]
    }

    static func scan() -> [AppItem] {
        let fm = FileManager.default
        var seen = Set<String>()
        var items: [AppItem] = []

        for root in roots {
            guard let entries = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for entry in entries where entry.hasSuffix(".app") {
                let path = root + "/" + entry
                let real = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
                guard seen.insert(real).inserted else { continue }
                var name = fm.displayName(atPath: path)
                if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
                let url = URL(fileURLWithPath: path)
                let key = Bundle(url: url)?.bundleIdentifier ?? real
                // System apps are never deletable, even if they carry a receipt.
                let store = !root.hasPrefix("/System")
                    && fm.fileExists(atPath: path + "/Contents/_MASReceipt/receipt")
                items.append(AppItem(id: real, name: name, url: url, orderKey: key, fromAppStore: store))
            }
        }

        return items.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }
}

/// App icons, drawn once into a fixed-size bitmap.
/// `NSWorkspace.icon` returns a multi-resolution image that is slow to draw at grid size;
/// a ready bitmap draws fast. `prewarm` fills the cache in the background at launch,
/// so the first open of the grid does not wait for icons.
final class IconCache {
    static let shared = IconCache()

    private var cache: [String: NSImage] = [:]
    private let lock = NSLock()
    private let queue = DispatchQueue(label: "AppGrid.icons", qos: .utility)
    static let pointSize: CGFloat = 128

    func icon(for item: AppItem) -> NSImage {
        lock.lock()
        let cached = cache[item.id]
        lock.unlock()
        if let cached = cached { return cached }

        let image = Self.render(item)
        lock.lock()
        cache[item.id] = image
        lock.unlock()
        return image
    }

    func prewarm(_ items: [AppItem]) {
        queue.async {
            for item in items { _ = self.icon(for: item) }
        }
    }

    private static func render(_ item: AppItem) -> NSImage {
        let source = NSWorkspace.shared.icon(forFile: item.url.path)
        let px = Int(pointSize * 2)   // Retina
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else {
            source.size = NSSize(width: pointSize, height: pointSize)
            return source
        }
        rep.size = NSSize(width: pointSize, height: pointSize)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        source.draw(in: NSRect(x: 0, y: 0, width: pointSize, height: pointSize))
        NSGraphicsContext.restoreGraphicsState()

        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return image
    }
}
