import SwiftUI
import AppKit
import ServiceManagement

/// A colour stored as "r,g,b" (sRGB, 0…1) so @AppStorage can keep it.
struct RGB: RawRepresentable, Equatable {
    var r: Double
    var g: Double
    var b: Double

    init(r: Double, g: Double, b: Double) {
        self.r = r; self.g = g; self.b = b
    }

    init?(rawValue: String) {
        let parts = rawValue.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 3 else { return nil }
        self.init(r: parts[0], g: parts[1], b: parts[2])
    }

    var rawValue: String { "\(r),\(g),\(b)" }

    var color: Color {
        get { Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }
        set {
            let ns = NSColor(newValue).usingColorSpace(.sRGB) ?? .black
            self = RGB(r: Double(ns.redComponent), g: Double(ns.greenComponent), b: Double(ns.blueComponent))
        }
    }
}

/// Every look-and-feel setting, its UserDefaults key and its default.
/// 💡 Change a default here to change it for everyone; users can still adjust it in Settings.
/// 💡 From Terminal: `defaults write dev.appgrid.AppGrid bgOpacity -float 0.4`
enum Prefs {
    static let bgColor = "bgColor"
    static let bgOpacity = "bgOpacity"
    static let blurBackground = "blurBackground"
    static let folderColor = "folderColor"
    static let folderOpacity = "folderOpacity"
    static let folderBackdropBlur = "folderBackdropBlur"
    static let folderBackdropDim = "folderBackdropDim"
    static let iconScale = "iconScale"
    static let columns = "columns"
    static let rows = "rows"
    static let showLabels = "showLabels"
    static let labelColor = "labelColor"
    static let hoverMagnify = "hoverMagnify"
    static let showInDock = "showInDock"
    /// The first-launch "Add to Dock" offer was shown.
    static let dockOffered = "dockOffered"
    /// Install new versions in the background (asked once at first launch).
    static let autoUpdate = "autoUpdate"
    static let autoUpdateAsked = "autoUpdateAsked"
    /// The three-step welcome was shown.
    static let onboardingDone = "onboardingDone"
    static let sponsorURL = URL(string: "https://github.com/sponsors/ebgdev")!
    static let checkUpdates = "checkUpdates"

    static let defaultBgColor = RGB(r: 0, g: 0, b: 0)
    static let defaultBgOpacity = 0.22
    static let defaultFolderColor = RGB(r: 0.11, g: 0.11, b: 0.13)
    static let defaultFolderOpacity = 0.92
    static let defaultFolderBackdropBlur = 18.0
    static let defaultFolderBackdropDim = 0.45
    static let defaultIconScale = 1.0
    static let defaultColumns = 7
    static let defaultRows = 5
    static let defaultLabelColor = RGB(r: 1, g: 1, b: 1)

    static func resetAll() {
        let keys = [bgColor, bgOpacity, blurBackground, folderColor, folderOpacity, folderBackdropBlur,
                    folderBackdropDim, iconScale, columns, rows, showLabels, labelColor, hoverMagnify]
        keys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
    }

    static var gridSize: (cols: Int, rows: Int) {
        let d = UserDefaults.standard
        let c = d.object(forKey: columns) as? Int ?? defaultColumns
        let r = d.object(forKey: rows) as? Int ?? defaultRows
        return (min(max(c, 4), 10), min(max(r, 3), 8))
    }
}

/// Opens AppGrid at login (System Settings → General → Login Items).
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Starts at login one way or another: the login item, or the LaunchAgent that
    /// install.sh adds.
    static var startsAtLogin: Bool {
        isEnabled || FileManager.default.fileExists(
            atPath: NSHomeDirectory() + "/Library/LaunchAgents/dev.appgrid.AppGrid.plist")
    }

    static func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("AppGrid: launch at login change failed: \(error.localizedDescription)")
        }
    }
}

struct SettingsView: View {
    var onPreview: () -> Void

    @AppStorage(Prefs.bgColor) private var bgColor = Prefs.defaultBgColor
    @AppStorage(Prefs.bgOpacity) private var bgOpacity = Prefs.defaultBgOpacity
    @AppStorage(Prefs.blurBackground) private var blurBackground = true
    @AppStorage(Prefs.folderColor) private var folderColor = Prefs.defaultFolderColor
    @AppStorage(Prefs.folderOpacity) private var folderOpacity = Prefs.defaultFolderOpacity
    @AppStorage(Prefs.folderBackdropBlur) private var folderBackdropBlur = Prefs.defaultFolderBackdropBlur
    @AppStorage(Prefs.folderBackdropDim) private var folderBackdropDim = Prefs.defaultFolderBackdropDim
    @AppStorage(Prefs.iconScale) private var iconScale = Prefs.defaultIconScale
    @AppStorage(Prefs.columns) private var columns = Prefs.defaultColumns
    @AppStorage(Prefs.rows) private var rows = Prefs.defaultRows
    @AppStorage(Prefs.showLabels) private var showLabels = true
    @AppStorage(Prefs.labelColor) private var labelColor = Prefs.defaultLabelColor
    @AppStorage(Prefs.hoverMagnify) private var hoverMagnify = true
    @AppStorage(Prefs.showInDock) private var showInDock = false
    @AppStorage(Prefs.checkUpdates) private var checkUpdates = true
    @AppStorage(Prefs.autoUpdate) private var autoUpdate = false
    @State private var launchAtLogin = LaunchAtLogin.isEnabled

    var body: some View {
        Form {
            Section(L("Arka plan", "Background")) {
                ColorPicker(L("Renk", "Color"), selection: $bgColor.color, supportsOpacity: false)
                slider(L("Koyuluk", "Opacity"), $bgOpacity, 0...0.95, percent: true)
                Toggle(L("Masaüstünü bulanıklaştır", "Blur the desktop"), isOn: $blurBackground)
            }
            Section(L("Klasör", "Folder")) {
                ColorPicker(L("Panel rengi", "Panel color"), selection: $folderColor.color, supportsOpacity: false)
                slider(L("Panel opaklığı", "Panel opacity"), $folderOpacity, 0.3...1, percent: true)
                slider(L("Arkadaki simgeleri bulanıklaştır", "Blur icons behind"), $folderBackdropBlur, 0...40, percent: false)
                slider(L("Arkadaki simgeleri karart", "Dim icons behind"), $folderBackdropDim, 0...0.9, percent: true)
            }
            Section(L("Izgara", "Grid")) {
                slider(L("Simge boyutu", "Icon size"), $iconScale, 0.7...1.3, percent: true)
                Stepper(L("Sütun: \(columns)", "Columns: \(columns)"), value: $columns, in: 4...10)
                Stepper(L("Satır: \(rows)", "Rows: \(rows)"), value: $rows, in: 3...8)
                Toggle(L("Uygulama adlarını göster", "Show app names"), isOn: $showLabels)
                ColorPicker(L("Yazı rengi", "Text color"), selection: $labelColor.color, supportsOpacity: false)
                    .disabled(!showLabels)
                Toggle(L("Üzerine gelince simgeyi büyüt", "Grow icon on hover"), isOn: $hoverMagnify)
            }
            Section(L("Genel", "General")) {
                Toggle(L("Dock'ta göster (tıklayınca ızgarayı açar)", "Show in Dock (click to open the grid)"), isOn: $showInDock)
                Toggle(L("Güncellemeleri denetle", "Check for updates"), isOn: $checkUpdates)
                Toggle(L("Güncellemeleri arka planda yükle", "Install updates automatically"), isOn: $autoUpdate)
                    .disabled(!checkUpdates)
                Toggle(L("Girişte başlat", "Open at login"), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { on in
                        LaunchAtLogin.set(on)
                        launchAtLogin = LaunchAtLogin.isEnabled
                    }
            }
            HStack(spacing: 6) {
                Text(L("AppGrid'i beğendin mi?", "Enjoying AppGrid?"))
                    .foregroundColor(.secondary)
                Link(L("Destek ol ♥", "Sponsor it ♥"), destination: Prefs.sponsorURL)
            }
            .font(.system(size: 12))
            .frame(maxWidth: .infinity)
            HStack {
                Button(L("Varsayılanlara dön", "Restore defaults")) { Prefs.resetAll() }
                Spacer()
                Button(L("Önizle", "Preview")) { onPreview() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, percent: Bool) -> some View {
        HStack {
            Text(title)
            Slider(value: value, in: range)
            Text(percent ? "\(Int((value.wrappedValue * 100).rounded()))%" : "\(Int(value.wrappedValue.rounded()))")
                .monospacedDigit()
                .frame(width: 44, alignment: .trailing)
                .foregroundColor(.secondary)
        }
    }
}
