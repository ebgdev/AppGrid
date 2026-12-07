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
    // 💡 Pinch opens too easily? Lower `shrinkRatio` (e.g. 0.65).
    //    Doesn't open at all? Raise it (e.g. 0.8) or lower `minPeakSpread`.
    static let minFingers = 4
    static let shrinkRatio: Float = 0.72      // fire when spread drops below 72% of its peak
    static let minPeakSpread: Float = 0.12    // ignore tiny hand movements (normalized units)
    static let trackpadAspect: Float = 1.6    // normalized x is stretched vs y on real hardware

    static var onPinchIn: (() -> Void)?
    /// When false, touches are ignored (the system gesture handles the pinch instead).
    static var enabled = true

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

    /// MTTouch is 96 bytes: state (Int32) at offset 20, normalized x/y (Float) at 32/36.
    private static func handle(_ data: UnsafeRawPointer, _ count: Int) {
        guard enabled else { return }
        let stride = 96
        var xs: [Float] = []
        var ys: [Float] = []

        for i in 0..<count {
            let base = data + i * stride
            let state = base.load(fromByteOffset: 20, as: Int32.self)
            guard state == 4 else { continue }   // 4 = finger touching the surface
            xs.append(base.load(fromByteOffset: 32, as: Float.self) * trackpadAspect)
            ys.append(base.load(fromByteOffset: 36, as: Float.self))
        }

        lock.lock()
        defer { lock.unlock() }

        if xs.count < 2 {                         // hand lifted: reset
            tracking = false
            fired = false
            peakSpread = 0
            return
        }
        guard xs.count >= minFingers else { return }

        let cx = xs.reduce(0, +) / Float(xs.count)
        let cy = ys.reduce(0, +) / Float(ys.count)
        var total: Float = 0
        for i in 0..<xs.count {
            let dx = xs[i] - cx
            let dy = ys[i] - cy
            total += (dx * dx + dy * dy).squareRoot()
        }
        let spread = total / Float(xs.count)

        if !tracking {
            tracking = true
            peakSpread = spread
        } else {
            peakSpread = max(peakSpread, spread)
        }

        if !fired, peakSpread > minPeakSpread, spread < peakSpread * shrinkRatio {
            fired = true
            DispatchQueue.main.async { onPinchIn?() }
        }
    }
}
