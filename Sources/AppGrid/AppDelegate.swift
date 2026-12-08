import AppKit
import SwiftUI

/// Borderless windows refuse key status by default; we need it for the search field.
final class GridWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: GridWindow?
    private var statusItem: NSStatusItem?
    private let model = GridModel()
    private var visible = false {
        didSet { PinchGestureMonitor.gridVisible = visible }
    }
    private var blurView: NSVisualEffectView?
    private var settingsWindow: NSWindow?
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()

        // Load everything once at launch so opening the grid is instant:
        // the app list, the icons (in the background) and the window itself.
        model.reload()
        IconCache.shared.prewarm(model.allApps)
        buildWindow()
        installEscapeKey()
        applyBlurSetting()
        NotificationCenter.default.addObserver(self, selector: #selector(defaultsChanged),
                                               name: UserDefaults.didChangeNotification, object: nil)

        // Swiping to another desktop (three or four fingers, or Ctrl + arrow) or switching
        // to another app closes the grid at once.
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(closeForSwitch),
                                                          name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(closeForSwitch),
                                               name: NSApplication.didResignActiveNotification, object: nil)

        PinchGestureMonitor.enabled = GestureMode.current.appGridEnabled
        // Like Launchpad: fingers together opens, fingers apart closes.
        PinchGestureMonitor.onPinchIn = { [weak self] in self?.show() }
        PinchGestureMonitor.onPinchOut = { [weak self] in self?.hide() }
        if !PinchGestureMonitor.start() {
            NSLog("AppGrid: could not start multitouch monitoring; use the menu bar item instead.")
        }
    }

    // MARK: - Show / hide

    /// The window and its SwiftUI view are made once and reused; showing only orders it front.
    private func buildWindow() {
        let frame = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let w = GridWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        w.level = .popUpMenu
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = false
        w.isReleasedWhenClosed = false
        // The grid lives on one desktop at a time: it opens on the desktop you are on and
        // never shows up on the others (it used to, so a swipe between desktops showed two).
        w.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]

        let container = NSView(frame: NSRect(origin: .zero, size: frame.size))
        container.autoresizingMask = [.width, .height]

        // Desktop blur, behind the SwiftUI grid. Can be switched off in Settings.
        let blur = NSVisualEffectView(frame: container.bounds)
        blur.material = .fullScreenUI
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.autoresizingMask = [.width, .height]
        container.addSubview(blur)
        blurView = blur

        let host = NSHostingView(rootView: GridView(model: model, onClose: { [weak self] in self?.hide() }))
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        w.contentView = container
        w.alphaValue = 0
        window = w
    }

    func toggle() {
        visible ? hide() : show()
    }

    /// Esc: closes an open folder, otherwise closes the grid at once (no fade).
    /// A key monitor answers before SwiftUI's focus handling, so it never waits on the search field.
    private func installEscapeKey() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // 💡 53 is the Esc key code. Want another close key? Add its code here.
            guard let self = self, self.visible, event.keyCode == 53 else { return event }   // 53 = Esc
            if self.model.openFolderID != nil {
                self.model.openFolderID = nil
            } else {
                self.hide(animated: false)
            }
            return nil
        }
    }

    @objc private func closeForSwitch() {
        hide(animated: false)
    }

    @objc private func defaultsChanged() {
        DispatchQueue.main.async { self.applyBlurSetting() }
    }

    private func applyBlurSetting() {
        let on = UserDefaults.standard.object(forKey: Prefs.blurBackground) as? Bool ?? true
        blurView?.isHidden = !on
    }

    /// The screen the mouse pointer is on, so the grid opens where you are looking.
    private var currentScreen: NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    }

    func show() {
        guard !visible, let w = window, let screen = currentScreen else { return }
        visible = true
        if w.frame != screen.frame { w.setFrame(screen.frame, display: false) }
        model.willShow()

        NSApp.presentationOptions = [.hideDock, .hideMenuBar]
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)

        // The desktop blurs and darkens while the icons settle from slightly larger,
        // the way Launchpad opens.
        model.presented = false
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = Self.openDuration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            w.animator().alphaValue = 1
        }
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: Self.openDuration)) { self.model.presented = true }
        }
    }

    // 💡 How long opening and closing take, in seconds. Launchpad is about 0.35 / 0.25.
    static let openDuration = 0.35
    static let closeDuration = 0.25

    func hide(animated: Bool = true) {
        guard visible, let w = window else { return }
        visible = false

        if !animated {
            w.alphaValue = 0
            w.orderOut(nil)
            model.presented = false
            NSApp.presentationOptions = []
            return
        }

        withAnimation(.easeIn(duration: Self.closeDuration)) { model.presented = false }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = Self.closeDuration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            w.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self = self, !self.visible else { return }
            w.orderOut(nil)
            NSApp.presentationOptions = []
        })
    }

    // MARK: - Menu bar item (fallback trigger)

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.grid.3x3.fill", accessibilityDescription: "AppGrid")

        let menu = NSMenu()
        menu.addItem(withTitle: L("Uygulamaları Göster", "Show Apps"), action: #selector(showFromMenu), keyEquivalent: "")
        menu.addItem(withTitle: L("Sıralamayı Sıfırla", "Reset App Order"), action: #selector(resetOrder), keyEquivalent: "")
        menu.addItem(.separator())

        let gestureMenu = NSMenu()
        for mode in GestureMode.allCases {
            let mi = NSMenuItem(title: mode.title, action: #selector(pickGestureMode(_:)), keyEquivalent: "")
            mi.representedObject = mode.rawValue
            mi.target = self
            gestureMenu.addItem(mi)
        }
        gestureModeMenu = gestureMenu
        let gestureItem = NSMenuItem(title: L("Sıkıştırma Hareketi", "Pinch Gesture"), action: nil, keyEquivalent: "")
        gestureItem.submenu = gestureMenu
        menu.addItem(gestureItem)
        updateGestureChecks()

        menu.addItem(withTitle: L("Ayarlar…", "Settings…"), action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(withTitle: L("AppGrid Hakkında", "About AppGrid"), action: #selector(showAbout), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: L("AppGrid'den Çık", "Quit AppGrid"), action: #selector(quit), keyEquivalent: "q")
        menu.items.forEach { if $0.submenu == nil { $0.target = self } }

        item.menu = menu
        statusItem = item
    }

    @objc private func showFromMenu() {
        // Let the menu finish closing first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.show() }
    }

    @objc private func resetOrder() { model.resetOrder() }

    @objc private func showAbout() { AppInfo.showAboutPanel() }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let view = SettingsView(onPreview: { [weak self] in self?.show() })
            let w = NSWindow(contentViewController: NSHostingController(rootView: view))
            w.title = L("AppGrid Ayarları", "AppGrid Settings")
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private var gestureModeMenu: NSMenu?

    @objc private func pickGestureMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = GestureMode(rawValue: raw) else { return }
        GestureMode.current = mode
        PinchGestureMonitor.enabled = mode.appGridEnabled
        updateGestureChecks()
        DispatchQueue.global(qos: .userInitiated).async { mode.applySystemSetting() }
    }

    private func updateGestureChecks() {
        let current = GestureMode.current.rawValue
        gestureModeMenu?.items.forEach { $0.state = ($0.representedObject as? String) == current ? .on : .off }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
