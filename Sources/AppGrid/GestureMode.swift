import AppKit

/// Which app answers the trackpad pinch (thumb + three fingers, or five fingers).
enum GestureMode: String, CaseIterable {
    case appGridOnly   // Apple's gesture off, AppGrid on
    case both          // both on
    case appleOnly     // Apple's gesture on, AppGrid off

    private static let defaultsKey = "gestureMode"

    static var current: GestureMode {
        get { UserDefaults.standard.string(forKey: defaultsKey).flatMap(GestureMode.init) ?? .appGridOnly }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey) }
    }

    var title: String {
        switch self {
        case .appGridOnly: return L("Sadece AppGrid (Apple'ınki kapalı)", "AppGrid only (Apple's off)")
        case .both:        return L("İkisi birden", "Both")
        case .appleOnly:   return L("Sadece Apple (AppGrid kapalı)", "Apple only (AppGrid off)")
        }
    }

    var appGridEnabled: Bool { self != .appleOnly }
    var systemEnabled: Bool { self != .appGridOnly }

    /// Turns the system's own pinch gesture on or off. This is the same setting as
    /// System Settings → Trackpad → More Gestures → Apps. The thumb + three fingers
    /// pinch is read as either a four- or a five-finger pinch, so both keys are set.
    func applySystemSetting() {
        let value = systemEnabled ? 2 : 0
        let domains = ["com.apple.AppleMultitouchTrackpad", "com.apple.driver.AppleBluetoothMultitouch.trackpad"]
        for domain in domains {
            for key in ["TrackpadFourFingerPinchGesture", "TrackpadFiveFingerPinchGesture"] {
                CFPreferencesSetValue(key as CFString, value as CFNumber, domain as CFString,
                                      kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
            }
            CFPreferencesSynchronize(domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        }
        CFPreferencesSetValue("showLaunchpadGestureEnabled" as CFString, systemEnabled as CFBoolean,
                              "com.apple.dock" as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        CFPreferencesSynchronize("com.apple.dock" as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)

        // Make the running system pick up the change without logging out.
        run("/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings", ["-u"])
        run("/usr/bin/killall", ["Dock"])
    }

    private func run(_ path: String, _ args: [String]) {
        guard FileManager.default.isExecutableFile(atPath: path) else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        try? p.run()
        p.waitUntilExit()
    }
}

/// Turkish when the system language is Turkish, English otherwise.
func L(_ tr: String, _ en: String) -> String {
    (Locale.preferredLanguages.first ?? "en").hasPrefix("tr") ? tr : en
}
