import Foundation

/// Detects the four/five-finger "pinch in" (thumb + fingers) on the trackpad.
///
/// macOS does not deliver this gesture to apps as a normal event, so this reads raw
/// touch frames from the private MultitouchSupport framework (the same approach used by
/// BetterTouchTool, Jitouch, etc.). Private API: it can change between macOS releases.
///
/// The system's own gesture must be switched off in
/// System Settings → Trackpad → More Gestures, otherwise both will fire.
enum PinchGestureMonitor {
    // Tunables
    // 💡 Pinch opens too easily? Lower `shrinkRatio` (e.g. 0.7).
    //    Needs too big a pinch? Raise it (e.g. 0.85) or lower `minPeakSpread`.
    static let minFingers = 4
    static let shrinkRatio: Float = 0.78      // fire when spread drops below 78% of its peak
    static let minPeakSpread: Float = 0.10    // ignore tiny hand movements (normalized units)
    static let trackpadAspect: Float = 1.6    // normalized x is stretched vs y on real hardware

    static var onPinchIn: (() -> Void)?
    /// Spreading the fingers apart again (closes the grid, like Launchpad).
    static var onPinchOut: (() -> Void)?
    // 💡 Spread must grow to 1 / shrinkRatio (≈ 128%) of its smallest value to count as "out".
    /// When false, touches are ignored (the system gesture handles the pinch instead).
    static var enabled = true
    /// Set by the app: only "in" is looked for while the grid is hidden, only "out" while it is shown.
    static var gridVisible = false

    // C function pointer types for the private API
    private typealias ContactCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
    private typealias CreateListFn = @convention(c) () -> Unmanaged<CFArray>?
    private typealias RegisterFn = @convention(c) (UnsafeMutableRawPointer, ContactCallback) -> Void
    private typealias StartFn = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void

    private static var devices: CFArray?

    // Gesture state (touched from the multitouch thread, so guarded by a lock)
    private static let lock = NSLock()
    private static var tracking = false
    private static var peakSpread: Float = 0
    private static var fired = false
    private static var troughSpread: Float = 0
    private static var firedOut = false
    /// Last frame's fingers by touch id, so a finger landing or lifting mid-pinch does not
    /// throw the measurement off (that used to make some pinches go unnoticed).
    private static var lastPoints: [Int32: (Float, Float)] = [:]
    private static var lastSpread: Float = 0

    // MARK: - Start

    @discardableResult
    static func start() -> Bool {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let lib = dlopen(path, RTLD_NOW),
              let createSym = dlsym(lib, "MTDeviceCreateList"),
              let registerSym = dlsym(lib, "MTRegisterContactFrameCallback"),
              let startSym = dlsym(lib, "MTDeviceStart")
        else { return false }

        let createList = unsafeBitCast(createSym, to: CreateListFn.self)
        let register = unsafeBitCast(registerSym, to: RegisterFn.self)
        let startDevice = unsafeBitCast(startSym, to: StartFn.self)

        guard let list = createList()?.takeRetainedValue() else { return false }
        devices = list // keep the devices alive

        let count = CFArrayGetCount(list)
        for i in 0..<count {
            guard let value = CFArrayGetValueAtIndex(list, i) else { continue }
            let device = UnsafeMutableRawPointer(mutating: value)
            register(device, contactCallback)
            startDevice(device, 0)
        }
        return count > 0
    }

    // MARK: - Callback

    private static let contactCallback: ContactCallback = { _, data, count, _, _ in
        guard let data = data, count > 0 else { return 0 }
        PinchGestureMonitor.handle(UnsafeRawPointer(data), Int(count))
        return 0
    }

    /// MTTouch is 96 bytes: touch id (Int32) at 16, state (Int32) at 20,
    /// normalized x/y (Float) at 32/36.
    private static func handle(_ data: UnsafeRawPointer, _ count: Int) {
        guard enabled else { return }
        lock.lock()
        defer { lock.unlock() }
        // One to three fingers (scrolling, pointing) with no pinch under way: nothing to
        // measure and nothing to reset, so skip the frame before allocating anything.
        if count < minFingers, !tracking, !fired, !firedOut { return }

        let stride = 96
        var points: [Int32: (Float, Float)] = [:]

        for i in 0..<count {
            let base = data + i * stride
            let state = base.load(fromByteOffset: 20, as: Int32.self)
            // 3 = finger landing, 4 = touching. Counting landing fingers too means the
            // pinch is seen from its very first frame.
            guard state == 3 || state == 4 else { continue }
            let id = base.load(fromByteOffset: 16, as: Int32.self)
            points[id] = (base.load(fromByteOffset: 32, as: Float.self) * trackpadAspect,
                          base.load(fromByteOffset: 36, as: Float.self))
        }

        if points.count < 2 {                     // hand lifted: reset
            tracking = false
            fired = false
            firedOut = false
            peakSpread = 0
            troughSpread = 0
            lastPoints = [:]
            lastSpread = 0
            return
        }

        let spread = Self.spread(Array(points.values))
        defer {
            lastPoints = points
            lastSpread = spread
        }

        let ids = Set(points.keys)
        let lastIDs = Set(lastPoints.keys)
        if tracking, ids != lastIDs {
            if ids.isSubset(of: lastIDs), lastSpread > 0 {
                // A finger lifted: rescale the peak to the fingers that are still down,
                // measured where they were a frame ago, and keep going.
                let before = Self.spread(ids.compactMap { lastPoints[$0] })
                peakSpread *= before / lastSpread
                troughSpread *= before / lastSpread
            } else {
                tracking = false                  // a finger landed: start measuring again
            }
        }

        guard points.count >= minFingers else { return }

        if !tracking {
            tracking = true
            peakSpread = spread
            troughSpread = spread
        } else {
            peakSpread = max(peakSpread, spread)
            troughSpread = min(troughSpread, spread)
        }

        // In: the fingers come together.
        // One gesture per touch: a pinch that opened the grid cannot also close it when the
        // fingers relax, and the other way round.
        if !gridVisible, !fired, peakSpread > minPeakSpread, spread < peakSpread * shrinkRatio {
            fired = true
            DispatchQueue.main.async { onPinchIn?() }
        }
        // Out: the fingers move apart.
        if gridVisible, !firedOut, !fired, spread > minPeakSpread, spread * shrinkRatio > troughSpread {
            firedOut = true
            DispatchQueue.main.async { onPinchOut?() }
        }
    }

    /// Average distance of the fingers from their centre.
    private static func spread(_ pts: [(Float, Float)]) -> Float {
        guard !pts.isEmpty else { return 0 }
        let n = Float(pts.count)
        let cx = pts.reduce(0) { $0 + $1.0 } / n
        let cy = pts.reduce(0) { $0 + $1.1 } / n
        return pts.reduce(0) { acc, p in
            let dx = p.0 - cx, dy = p.1 - cy
            return acc + (dx * dx + dy * dy).squareRoot()
        } / n
    }
}
