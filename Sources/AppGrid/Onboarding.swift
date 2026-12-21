import AppKit
import SwiftUI

/// The first-launch welcome, three short steps:
/// 1. keep AppGrid updated silently + open at login, 2. add it to the Dock,
/// 3. a star on GitHub or a sponsorship. Shown once; everything can be changed later
/// in Settings or from the menu bar icon.
struct OnboardingView: View {
    /// Skip the Dock step when AppGrid is already in the Dock.
    let showDockStep: Bool
    var onFinish: () -> Void

    @State private var step = 0
    @State private var forward = true
    @State private var autoUpdate = true
    @State private var openAtLogin = true

    static let repoURL = URL(string: "https://github.com/ebgdev/AppGrid")!

    init(showDockStep: Bool, initialStep: Int = 0, onFinish: @escaping () -> Void) {
        self.showDockStep = showDockStep
        self.onFinish = onFinish
        _step = State(initialValue: initialStep)
    }

    private var steps: [Int] { showDockStep ? [0, 1, 2] : [0, 2] }
    private var position: Int { steps.firstIndex(of: step) ?? 0 }

    var body: some View {
        VStack(spacing: 0) {
            Text("\(position + 1) / \(steps.count)")
                .font(.system(size: 11, weight: .medium))
                .kerning(0.6)
                .foregroundColor(.secondary.opacity(0.8))
                .padding(.top, 26)

            ZStack {
                switch step {
                case 0: welcome.transition(slide)
                case 1: dock.transition(slide)
                default: support.transition(slide)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.horizontal, 28)
            .padding(.top, 16)
            .clipped()

            HStack(spacing: 6) {
                ForEach(steps.indices, id: \.self) { i in
                    Circle()
                        .fill(Color.primary.opacity(i == position ? 0.55 : 0.15))
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.bottom, 18)
        }
        .frame(width: 340, height: 470)
    }

    // 💡 How the steps slide: in from the right, out to the left.
    private var slide: AnyTransition {
        .asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity))
    }

    private func next() {
        let i = position + 1
        guard i < steps.count else { onFinish(); return }
        forward = true
        withAnimation(.spring(response: 0.38, dampingFraction: 0.9)) { step = steps[i] }
    }

    // MARK: Step 1

    private var welcome: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 72, height: 72)
                .padding(.bottom, 14)
            Text(L("AppGrid'e hoş geldin", "Welcome to AppGrid"))
                .font(.system(size: 19, weight: .semibold))
            Text(L("Tüm uygulamaların, bir sıkıştırma uzağında.", "All your apps, one pinch away."))
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .padding(.top, 5)
                .padding(.bottom, 22)
            VStack(spacing: 0) {
                Divider()
                option(L("AppGrid'i güncel tut", "Keep AppGrid updated"),
                       L("Sessizce, arka planda", "Silently, in the background"), $autoUpdate)
                Divider()
                option(L("Girişte aç", "Open at login"),
                       L("Ne zaman sıkıştırsan hazır", "Ready whenever you pinch"), $openAtLogin)
                Divider()
            }
            Spacer(minLength: 16)
            primary(L("Devam", "Continue")) {
                UserDefaults.standard.set(autoUpdate, forKey: Prefs.autoUpdate)
                // The real login item (System Settings → General → Login Items), even if the
                // older LaunchAgent from install.sh also starts AppGrid.
                if openAtLogin != LaunchAtLogin.isEnabled { LaunchAtLogin.set(openAtLogin) }
                if autoUpdate, let v = UpdateChecker.shared.available { UpdateChecker.shared.install(v) }
                next()
            }
            // Same height as "Not now" on the other steps, so the button does not jump.
            secondary(" ") {}
                .hidden()
                .padding(.bottom, 22)
        }
    }

    private func option(_ title: String, _ detail: String, _ on: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                Text(detail).font(.system(size: 11)).foregroundColor(.secondary)
            }
            Spacer()
            Toggle("", isOn: on).toggleStyle(.switch).controlSize(.small).labelsHidden()
        }
        .padding(.vertical, 10)
    }

    // MARK: Step 2

    private var dock: some View {
        VStack(spacing: 0) {
            // A tiny Dock with AppGrid in it.
            HStack(spacing: 10) {
                ForEach(0..<2, id: \.self) { _ in dockSlot }
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 38, height: 38)
                ForEach(0..<2, id: \.self) { _ in dockSlot }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.1), lineWidth: 1))
            .padding(.top, 44)
            .padding(.bottom, 30)
            Text(L("Dock'a ekle", "Add to the Dock"))
                .font(.system(size: 19, weight: .semibold))
            Text(L("Tıkla, uygulamaların açılsın. Tıpkı Launchpad gibi.",
                   "Click it to see your apps, just like Launchpad."))
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 5)
            Spacer(minLength: 16)
            primary(L("Dock'a Ekle", "Add to Dock")) {
                UserDefaults.standard.set(true, forKey: Prefs.showInDock)
                next()
            }
            secondary(L("Şimdi değil", "Not now")) { next() }
                .padding(.bottom, 22)
        }
    }

    private var dockSlot: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .stroke(Color.primary.opacity(0.14), lineWidth: 1)
            .frame(width: 30, height: 30)
    }

    // MARK: Step 3

    private var support: some View {
        VStack(spacing: 0) {
            Text(L("Tek bir kişinin emeği", "Made by one person"))
                .font(.system(size: 19, weight: .semibold))
                .padding(.top, 40)
            Text(L("AppGrid ücretsiz ve açık kaynak.\nGününü biraz kolaylaştırıyorsa:",
                   "AppGrid is free and open source.\nIf it makes your day a little easier:"))
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
                .padding(.bottom, 24)
            HStack(spacing: 12) {
                SupportTile(symbol: "star.fill", tint: .yellow,
                            title: L("GitHub'da yıldızla", "Star on GitHub"),
                            detail: L("Başkalarının bulmasına yardım eder", "Helps others find it"),
                            url: Self.repoURL)
                SupportTile(symbol: "heart.fill", tint: .pink,
                            title: L("Sponsor ol", "Sponsor"),
                            detail: L("Devam etmesini sağlar", "Keeps it going"),
                            url: Prefs.sponsorURL)
            }
            Spacer(minLength: 16)
            primary(L("Bitti", "Done"), action: onFinish)
            secondary(L("Şimdi değil", "Not now"), action: onFinish)
                .padding(.bottom, 22)
        }
    }

    // MARK: Buttons

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.accentColor))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.defaultAction)
    }

    private func secondary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundColor(.secondary)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// One of the two cards on the last step. Lifts a little under the pointer.
private struct SupportTile: View {
    let symbol: String
    let tint: Color
    let title: String
    let detail: String
    let url: URL
    @State private var hovered = false

    var body: some View {
        Button { NSWorkspace.shared.open(url) } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 22))
                    .foregroundColor(tint)
                    .padding(.bottom, 2)
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 118)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(hovered ? 0.07 : 0.03)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.primary.opacity(hovered ? 0.2 : 0.1), lineWidth: 1))
            .scaleEffect(hovered ? 1.03 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: hovered)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}
