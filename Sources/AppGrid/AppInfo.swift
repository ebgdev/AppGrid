import AppKit

/// Version, release name and developer, in one place.
///
/// 💡 Tip: when you cut a release, change `version` here AND
///    `CFBundleShortVersionString` in Info.plist (build.sh checks that they match).
enum AppInfo {
    static let name = "AppGrid"
    static let version = "1.2.0"
    static let codename = "Lagoon"          // every release gets a calm blue name 🌊
    static let developer = "ebgdev"
    static let email = "ebgdev@proton.me"

    /// "1.2.0 “Lagoon”"
    static var fullVersion: String { "\(version) “\(codename)”" }

    /// Standard macOS About panel with the version name and a mail link.
    static func showAboutPanel() {
        let credits = NSMutableAttributedString(
            string: L("Geliştirici: ", "Developer: ") + "\(developer)\n",
            attributes: [.font: NSFont.systemFont(ofSize: 11)])
        credits.append(NSAttributedString(
            string: email,
            attributes: [.link: URL(string: "mailto:\(email)")!, .font: NSFont.systemFont(ofSize: 11)]))
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        credits.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: credits.length))

        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: name,
            .applicationVersion: fullVersion,
            .version: "",
            .credits: credits,
        ])
    }
}
