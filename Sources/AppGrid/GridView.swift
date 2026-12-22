import SwiftUI
import Combine
import AppKit

/// Turns trackpad swipes and mouse wheel ticks into paging.
///
/// Trackpad: the page follows the two fingers live, until they lift. Only then is it decided
/// whether to turn the page, so you can start towards page 2 and still go back to page 1.
/// Mouse wheel: one tick, one page.
/// Hold the mouse button on an icon to make the icons wiggle.
/// Done with an event monitor: the page drag gesture keeps SwiftUI's long press from firing.
final class PressMonitor: ObservableObject {
    private var monitor: Any?
    private var pending: DispatchWorkItem?
    private var downAt: NSPoint = .zero
    private var fired = false
    /// The click that ends a long press must not also count as a tap.
    private(set) var ignoreTapsUntil = Date.distantPast
    // 💡 How long to hold (seconds) and how far the pointer may drift (points).
    static let holdTime = 0.6
    static let slop: CGFloat = 6

    /// `onHold` gets the point in window coordinates (top-left origin) and says whether it acted.
    func start(onHold: @escaping (CGPoint) -> Bool) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] e in
            guard let self = self, e.window is GridWindow else { return e }
            switch e.type {
            case .leftMouseDown:
                self.pending?.cancel()
                self.fired = false
                self.downAt = e.locationInWindow
                let h = e.window?.contentView?.bounds.height ?? 0
                let p = CGPoint(x: e.locationInWindow.x, y: h - e.locationInWindow.y)
                let work = DispatchWorkItem { [weak self] in
                    if onHold(p) { self?.fired = true }
                }
                self.pending = work
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.holdTime, execute: work)
            case .leftMouseDragged:
                if hypot(e.locationInWindow.x - self.downAt.x, e.locationInWindow.y - self.downAt.y) > Self.slop {
                    self.pending?.cancel()
                }
            default:
                self.pending?.cancel()
                if self.fired {
                    self.ignoreTapsUntil = Date().addingTimeInterval(0.3)
                    self.fired = false
                }
            }
            return e
        }
    }

    func stop() {
        pending?.cancel()
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
    }
}

final class ScrollMonitor: ObservableObject {
    private var monitor: Any?
    private var total: CGFloat = 0
    private var velocity: CGFloat = 0          // points per second, smoothed
    private var lastTime: TimeInterval = 0
    private var axisHorizontal: Bool?
    // 💡 How far the page moves per finger travel. 1 = exactly with the fingers on the pad.
    static let gain: CGFloat = 1.6
    private var lastWheel = Date.distantPast

    /// - onTrack: total finger travel so far (negative = towards the next page).
    /// - onRelease: final travel and the finger speed at lift (points per second).
    /// - onWheel: +1 next page, -1 previous page.
    func start(onTrack: @escaping (CGFloat) -> Void,
               onRelease: @escaping (CGFloat, CGFloat) -> Void,
               onWheel: @escaping (Int) -> Void) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self = self else { return event }
            let dx = event.scrollingDeltaX
            let dy = event.scrollingDeltaY

            let isWheel = event.phase.isEmpty && event.momentumPhase.isEmpty
            if isWheel {
                let delta = abs(dx) > abs(dy) ? dx : dy
                if abs(delta) > 0, Date().timeIntervalSince(self.lastWheel) > 0.4 {
                    self.lastWheel = Date()
                    onWheel(delta < 0 ? 1 : -1)
                }
                return event
            }

            // Momentum events keep coming after the fingers lift; the page decides on lift.
            if !event.momentumPhase.isEmpty { return event }

            if event.phase == .began || event.phase == .mayBegin {
                self.total = 0
                self.velocity = 0
                self.lastTime = event.timestamp
                self.axisHorizontal = nil
            }
            if self.axisHorizontal == nil, dx != 0 || dy != 0 {
                self.axisHorizontal = abs(dx) >= abs(dy)
            }
            let delta = ((self.axisHorizontal ?? true) ? dx : dy) * Self.gain
            if event.phase == .changed || event.phase == .began {
                self.total += delta
                let dt = event.timestamp - self.lastTime
                if dt > 0.001 {
                    let v = delta / CGFloat(dt)
                    self.velocity = self.velocity * 0.4 + v * 0.6
                }
                self.lastTime = event.timestamp
                onTrack(self.total)
            }
            if event.phase == .ended || event.phase == .cancelled {
                // Fingers that stopped before lifting carry no speed.
                let still = event.timestamp - self.lastTime > 0.08
                onRelease(event.phase == .cancelled ? 0 : self.total,
                          (event.phase == .cancelled || still) ? 0 : self.velocity)
                self.total = 0
                self.velocity = 0
                self.axisHorizontal = nil
            }
            return event
        }
    }

    func stop() {
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}


/// The live horizontal offset of the pages (see `GridView.pager`).
final class PagerOffset: ObservableObject {
    @Published var x: CGFloat = 0
}

/// Applies `base + store.x` as an offset. Only this small view redraws while swiping.
struct PagerOffsetView<Content: View>: View {
    @ObservedObject var store: PagerOffset
    let base: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        content().offset(x: base + store.x)
    }
}

/// Everything the page strip's look depends on.
struct StripKey: Equatable {
    let entries: [GridEntry]
    let page: Int
    let metrics: GridMetrics
    let mergeTarget: String?
    let draggingID: String?
    let magnify: Bool
    let newKeys: Set<String>
    let editing: Bool
    let selectedID: String?
}

/// The row of pages. Redrawn only when its key changes.
struct PagesStrip: View, Equatable {
    let key: StripKey
    let build: () -> AnyView
    static func == (a: PagesStrip, b: PagesStrip) -> Bool { a.key == b.key }
    var body: some View { build() }
}

struct BlurWhen: ViewModifier {
    let radius: CGFloat
    func body(content: Content) -> some View {
        if radius > 0 { content.blur(radius: radius) } else { content }
    }
}

/// Grid geometry shared by the main grid and the folder panel.
struct GridMetrics: Equatable {
    var cols = 7
    var rows = 5
    let gridW: CGFloat
    let gridH: CGFloat
    var iconScale: CGFloat = 1
    var showLabels = true
    /// Distance between pages: the full screen width.
    var pageStep: CGFloat = 0
    var cellW: CGFloat { gridW / CGFloat(cols) }
    var cellH: CGFloat { gridH / CGFloat(rows) }
    // 💡 0.72 = icon size as a share of its cell (before the Settings icon size).
    var iconSize: CGFloat { min(cellW, cellH) * min(0.72 * iconScale, 0.85) }
    var perPage: Int { cols * rows }

    /// Cell index (within one page) under a point in grid coordinates.
    func slot(at p: CGPoint) -> Int {
        let col = min(max(Int(p.x / cellW), 0), cols - 1)
        let row = min(max(Int(p.y / cellH), 0), rows - 1)
        return row * cols + col
    }

    /// True when `p` is on the icon or the name of its cell, not the empty margin around it.
    /// Only these spots open an app; a click anywhere else closes the grid.
    func isOnIcon(_ p: CGPoint) -> Bool {
        let c = iconCenter(ofSlot: slot(at: p))
        let half = iconSize / 2 + 4
        let below = showLabels ? 24.0 : 4.0
        return abs(p.x - c.x) <= half && p.y >= c.y - half && p.y <= c.y + iconSize / 2 + below
    }

    /// Centre of the icon (not the whole cell) of a slot. The label sits under the icon.
    func iconCenter(ofSlot s: Int) -> CGPoint {
        CGPoint(x: CGFloat(s % cols) * cellW + cellW / 2,
                y: CGFloat(s / cols) * cellH + cellH / 2 - (showLabels ? 12 : 0))
    }
}

struct GridView: View {
    @ObservedObject var model: GridModel
    var onClose: () -> Void

    @State private var query = ""
    @State private var page = 0
    /// Last page shown while not searching; restored on the next open and after a search.
    @AppStorage("lastPage") private var savedPage = 0
    /// Live page offset while the fingers move. Kept outside SwiftUI state on purpose:
    /// changing it redraws only the offset, not the 100+ icons (that made swiping lag).
    @State private var pager = PagerOffset()
    @ObservedObject private var updates = UpdateChecker.shared
    @FocusState private var searchFocused: Bool
    @StateObject private var scroll = ScrollMonitor()
    @StateObject private var press = PressMonitor()
    /// Where the page area sits in the window, for the long-press hit test.
    @State private var gridFrame: CGRect = .zero
    /// While searching: the result that Return opens. Arrow keys move it.
    @State private var selected = 0
    @State private var arrowMonitor: Any?
    /// `items` is what `visible` returned for this redraw, so the search does not run again.
    private func selectedEntryID(in items: [GridEntry]) -> String? {
        guard isSearching, selected < items.count else { return nil }
        return items[selected].id
    }
    private var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }
    private var openFolderID: String? { model.openFolderID }

    @AppStorage(Prefs.bgColor) private var bgColor = Prefs.defaultBgColor
    @AppStorage(Prefs.bgOpacity) private var bgOpacity = Prefs.defaultBgOpacity
    @AppStorage(Prefs.folderBackdropBlur) private var folderBackdropBlur = Prefs.defaultFolderBackdropBlur
    @AppStorage(Prefs.folderBackdropDim) private var folderBackdropDim = Prefs.defaultFolderBackdropDim
    @AppStorage(Prefs.iconScale) private var iconScale = Prefs.defaultIconScale
    @AppStorage(Prefs.columns) private var columns = Prefs.defaultColumns
    @AppStorage(Prefs.rows) private var rows = Prefs.defaultRows
    @AppStorage(Prefs.showLabels) private var showLabels = true
    @AppStorage(Prefs.hoverMagnify) private var hoverMagnify = true
    /// When the grid last appeared. Clicks in the first moments are ignored: lifting the
    /// fingers after the pinch can register as a tap and open whatever is under the pointer.
    @State private var shownAt = Date()

    // One drag gesture on the pager: it reorders (began on an icon) or turns the page
    // (began on empty space). Holding an app over the middle of another icon makes a folder.
    private enum DragMode: Equatable { case none, paging, reorder(String) }
    @State private var dragMode: DragMode = .none
    @State private var dragLocation: CGPoint = .zero
    @State private var mergeTarget: String?
    @State private var lastEdgeFlip = Date.distantPast
    private let edgeTimer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    /// Runs the search each time it is read: read it once per redraw and pass the result on.
    private var visible: [GridEntry] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return model.entries }
        // Search looks inside folders too.
        return model.allApps.filter { $0.name.localizedCaseInsensitiveContains(q) }.map(GridEntry.app)
    }

    private func pageCount(_ m: GridMetrics) -> Int { pageCount(m, items: visible) }

    private func pageCount(_ m: GridMetrics, items: [GridEntry]) -> Int {
        max(1, Int(ceil(Double(items.count) / Double(m.perPage))))
    }

    private var draggingID: String? {
        if case .reorder(let id) = dragMode { return id }
        return nil
    }

    // 💡 Page turn feel: higher response = slower glide, lower damping = more bounce.
    private let pageSpring = Animation.spring(response: 0.3, dampingFraction: 0.88)
    private let moveSpring = Animation.spring(response: 0.25, dampingFraction: 0.85)

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let grid = Prefs.gridSize
            let m = GridMetrics(cols: grid.cols, rows: grid.rows,
                                gridW: geo.size.width * 0.78, gridH: h * 0.68,
                                iconScale: CGFloat(iconScale), showLabels: showLabels,
                                pageStep: geo.size.width)
            let items = visible

            ZStack {
                // Dimming layer; clicking empty space closes the grid.
                bgColor.color.opacity(bgOpacity)
                    .contentShape(Rectangle())
                    .onTapGesture { tapEmpty() }

                VStack(spacing: 0) {
                    searchField
                        .padding(.top, h * 0.05)
                    updateNote
                    Spacer(minLength: 0)
                    pager(m, items: items)
                    Spacer(minLength: 0)
                    pageDots(m, items: items)
                        .padding(.bottom, h * 0.07)
                }
                // With a folder open, the grid behind is blurred and dimmed so the
                // folder's own apps stand apart from it.
                // A blur filter costs a lot even at radius 0, so it is only added with a folder open.
                .modifier(BlurWhen(radius: openFolderID == nil ? 0 : folderBackdropBlur))
                .allowsHitTesting(openFolderID == nil)
                // 💡 1.08 = how much larger the icons start when the grid opens.
                .scaleEffect(model.presented ? 1 : 1.08)
                .opacity(model.presented ? 1 : 0)

                if let fid = openFolderID, model.folder(fid) != nil {
                    Color.black.opacity(folderBackdropDim)
                        .contentShape(Rectangle())
                        .onTapGesture { closeFolder() }
                        .transition(.opacity)
                    FolderPanel(model: model, folderID: fid, metrics: m,
                                onLaunch: launch, onClose: closeFolder)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                }

                if let app = model.pendingDelete {
                    DeleteDialog(app: app, model: model)
                        .transition(.opacity)
                }
            }
            // Subscribed only while an icon is dragged: a timer that is always on wakes the
            // Mac four times a second, even with the grid hidden.
            .background {
                if draggingID != nil {
                    Color.clear.onReceive(edgeTimer) { _ in flipPageAtEdgeIfNeeded(m) }
                }
            }
            .onAppear { resetForShow(m) }
            .onChange(of: model.showCount) { _ in resetForShow(m) }
            .onChange(of: query) { q in
                page = q.isEmpty ? min(max(savedPage, 0), pageCount(m) - 1) : 0
                selected = 0
            }
            .onAppear { startMonitors(m) }
            .onChange(of: m) { startMonitors($0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDisappear {
            scroll.stop()
            press.stop()
            if let a = arrowMonitor { NSEvent.removeMonitor(a) }
            arrowMonitor = nil
        }
        .onChange(of: page) { p in
            if query.isEmpty { savedPage = p }
        }
    }

    /// The event monitors keep the grid size they were started with, and the window is reused,
    /// so they are started again whenever the size changes (Settings, another screen).
    private func startMonitors(_ m: GridMetrics) {
        startArrowKeys(m)
        press.start { p in
            guard model.presented, openFolderID == nil, model.pendingDelete == nil,
                  dragMode == .none, !model.editing, gridFrame.contains(p) else { return false }
            let local = CGPoint(x: p.x - gridFrame.minX, y: p.y - gridFrame.minY)
            let index = min(page, pageCount(m) - 1) * m.perPage + m.slot(at: local)
            guard m.isOnIcon(local), index < visible.count else { return false }
            startEditing()
            return true
        }
        scroll.start(
            onTrack: { travel in
                guard openFolderID == nil else { return }
                if case .reorder = dragMode { return }
                pager.x = rubberBand(travel, m)
            },
            onRelease: { travel, speed in
                if case .reorder = dragMode { return }
                guard openFolderID == nil else { return }
                settlePage(travel: travel, speed: speed, m)
            },
            onWheel: { dir in
                guard openFolderID == nil, dragMode == .none else { return }
                withAnimation(pageSpring) {
                    page = min(max(page + dir, 0), pageCount(m) - 1)
                }
            })
    }

    private func resetForShow(_ m: GridMetrics) {
        query = ""
        dragMode = .none
        mergeTarget = nil
        pager.x = 0
        shownAt = Date()
        page = min(max(savedPage, 0), pageCount(m) - 1)
        searchFocused = true
    }

    /// Past the first or last page the grid only gives a little, like a rubber band.
    private func rubberBand(_ travel: CGFloat, _ m: GridMetrics) -> CGFloat {
        let current = min(page, pageCount(m) - 1)
        let atStart = current == 0 && travel > 0
        let atEnd = current == pageCount(m) - 1 && travel < 0
        return (atStart || atEnd) ? travel / 4 : travel
    }

    /// Fingers lifted: turn the page if they went far enough (about a fifth of the width) or
    /// flicked fast enough; otherwise slide back to where it was.
    private func settlePage(travel: CGFloat, speed: CGFloat, _ m: GridMetrics) {
        let current = min(page, pageCount(m) - 1)
        // 💡 0.18 = how far to swipe to turn the page; 0.2 s = how much a quick flick counts.
        let projected = travel + speed * 0.2
        var next = current
        if projected < -m.pageStep * 0.18 { next = min(current + 1, pageCount(m) - 1) }
        else if projected > m.pageStep * 0.18 { next = max(current - 1, 0) }
        // The page leaves at the speed the fingers had: a quick flick glides fast,
        // a slow drag settles slowly.
        let from = pager.x - CGFloat(next - current) * m.pageStep   // offset relative to the target
        let initial = abs(from) > 1 ? -speed / from : 0
        withAnimation(.interpolatingSpring(stiffness: 240, damping: 31, initialVelocity: initial)) {
            page = next
            pager.x = 0
        }
    }

    private func closeFolder() {
        withAnimation(.easeOut(duration: 0.12)) { model.openFolderID = nil }
    }

    // MARK: - Pieces

    /// A small, quiet line under the search field when a newer AppGrid is out.
    @ViewBuilder
    private var updateNote: some View {
        if let v = updates.available {
            Button {
                onClose()
                NSWorkspace.shared.open(updates.releasesURL)
            } label: {
                HStack(spacing: 6) {
                    Circle().fill(Color.accentColor).frame(width: 6, height: 6)
                    Text(L("AppGrid \(v) çıktı — indir", "AppGrid \(v) is available — download"))
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.75))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.white.opacity(0.65))
            TextField(L("Ara", "Search"), text: $query)
                .textFieldStyle(.plain)
                .foregroundColor(.white)
                .focused($searchFocused)
                .onSubmit {
                    // Only with a search: an empty field + Return must not launch anything.
                    guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    guard selected < visible.count, case .app(let app) = visible[selected] else { return }
                    launch(app)
                }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(width: 280)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.14)))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.2), lineWidth: 0.5))
    }

    private func pager(_ m: GridMetrics, items: [GridEntry]) -> some View {
        let count = pageCount(m, items: items)
        let current = min(page, count - 1)
        // Pages sit one screen width apart, so a neighbouring page waits just off screen and
        // slides in from the edge: no visible frame cutting the icons off at the sides.
        // The pages are rebuilt only when something on them changes (the key); moving them
        // with the fingers only changes `pager.x`, which `PagerOffsetView` applies.
        // 💡 Up to this many pages are all built once and kept, so turning a page never has to
        // draw a new one mid-swipe (that was the occasional hitch). More pages: only the
        // two on each side of the current one.
        let keepAll = count <= 8
        let window = keepAll ? count : 2
        let selectedID = selectedEntryID(in: items)
        // Only the current page wiggles, so the key follows the page while editing. Otherwise
        // it stays the same across page turns and nothing is redrawn mid-swipe.
        let key = StripKey(entries: items, page: keepAll && !model.editing ? 0 : current, metrics: m, mergeTarget: mergeTarget,
                           draggingID: draggingID, magnify: hoverMagnify && dragMode == .none,
                           newKeys: model.newKeys, editing: model.editing, selectedID: selectedID)
        let strip = PagesStrip(key: key) {
            AnyView(HStack(spacing: m.pageStep - m.gridW) {
                ForEach(0..<count, id: \.self) { p in
                    // Only the visible page and its neighbours are built; the rest are empty boxes.
                    if abs(p - current) <= window {
                        pageView(p, m, items: items, selectedID: selectedID,
                                 wiggles: model.editing && p == current)
                    } else {
                        Color.clear.frame(width: m.gridW, height: m.gridH)
                    }
                }
            })
        }
        return PagerOffsetView(store: pager, base: -CGFloat(current) * m.pageStep) { strip.equatable() }
        .frame(width: m.gridW, height: m.gridH, alignment: .leading)
        .overlay(alignment: .topLeading) { draggedIcon(m) }
        // The grid area takes drags (paging) everywhere; a click that misses every icon closes.
        .background(GeometryReader { g in
            Color.clear
                .onAppear { gridFrame = g.frame(in: .global) }
                .onChange(of: g.frame(in: .global)) { gridFrame = $0 }
        })
        .contentShape(Rectangle())
        .onTapGesture { tapEmpty() }
        .coordinateSpace(name: "grid")
        .highPriorityGesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .named("grid"))
                .onChanged { value in dragChanged(value, m) }
                .onEnded { value in dragEnded(value, m) }
        )
    }

    private func pageView(_ p: Int, _ m: GridMetrics, items: [GridEntry], selectedID: String?,
                          wiggles: Bool) -> some View {
        let start = p * m.perPage
        let end = min(start + m.perPage, items.count)
        let slice: [GridEntry] = start < end ? Array(items[start..<end]) : []
        let columns = Array(repeating: GridItem(.fixed(m.cellW), spacing: 0), count: m.cols)

        return LazyVGrid(columns: columns, spacing: 0) {
            ForEach(slice) { entry in
                EntryCell(entry: entry, iconSize: m.iconSize, cellH: m.cellH,
                          highlighted: mergeTarget == entry.id, selected: selectedID == entry.id, showLabel: m.showLabels,
                          magnify: hoverMagnify && dragMode == .none && !model.editing,
                          isNew: isNew(entry), editing: model.editing, wiggles: wiggles,
                          onLongPress: startEditing,
                          onDelete: { askDelete(entry) }) { open(entry) }
                    .opacity(draggingID == entry.id ? 0 : 1)
            }
        }
        .frame(width: m.gridW, height: m.gridH, alignment: .top)
        // Each page is drawn into one GPU texture, so sliding it is a single cheap move.
        .drawingGroup()
    }

    private func pageDots(_ m: GridMetrics, items: [GridEntry]) -> some View {
        let count = pageCount(m, items: items)
        return HStack(spacing: 14) {
            ForEach(0..<count, id: \.self) { i in
                Circle()
                    .fill(Color.white.opacity(i == min(page, count - 1) ? 0.95 : 0.35))
                    .frame(width: 7, height: 7)
                    .contentShape(Rectangle().inset(by: -4))
                    .onTapGesture { withAnimation(pageSpring) { page = i } }
            }
        }
        .opacity(count > 1 ? 1 : 0)
    }

    @ViewBuilder
    private func draggedIcon(_ m: GridMetrics) -> some View {
        if let id = draggingID, let entry = model.entries.first(where: { $0.id == id }) {
            EntryIcon(entry: entry, size: m.iconSize * 1.1)
                .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
                .position(dragLocation)
                .allowsHitTesting(false)
        }
    }

    // MARK: - Drag

    private func dragChanged(_ value: DragGesture.Value, _ m: GridMetrics) {
        if dragMode == .none {
            let start = min(page, pageCount(m) - 1) * m.perPage + m.slot(at: value.startLocation)
            // Only a drag that starts on an icon moves it; from the margins it turns the page.
            if query.isEmpty, start < model.entries.count, m.isOnIcon(value.startLocation) {
                dragMode = .reorder(model.entries[start].id)
            } else {
                dragMode = .paging
            }
        }
        switch dragMode {
        case .reorder(let id):
            dragLocation = value.location
            updateReorder(id: id, at: value.location, m)
        case .paging:
            pager.x = value.translation.width
        case .none:
            break
        }
    }

    private func dragEnded(_ value: DragGesture.Value, _ m: GridMetrics) {
        switch dragMode {
        case .reorder(let id):
            if let target = mergeTarget {
                withAnimation(moveSpring) { _ = model.merge(id, into: target) }
            }
            model.save()
        case .paging:
            let dx = value.predictedEndTranslation.width
            let current = min(page, pageCount(m) - 1)
            withAnimation(pageSpring) {
                if dx < -m.gridW * 0.2 { page = min(current + 1, pageCount(m) - 1) }
                else if dx > m.gridW * 0.2 { page = max(current - 1, 0) }
                pager.x = 0
            }
        case .none:
            break
        }
        mergeTarget = nil
        dragMode = .none
    }

    /// Middle of another icon: folder target. Left or right half of a cell: the dragged
    /// entry goes before or after it. This keeps the target still while you aim at it.
    private func updateReorder(id: String, at p: CGPoint, _ m: GridMetrics) {
        let entries = model.entries
        guard let from = entries.firstIndex(where: { $0.id == id }) else { return }
        let pageStart = min(page, pageCount(m) - 1) * m.perPage
        let slot = m.slot(at: p)
        let c = pageStart + slot

        if c >= entries.count {
            mergeTarget = nil
            withAnimation(moveSpring) { model.move(id: id, to: entries.count - 1) }
            return
        }
        if c == from { mergeTarget = nil; return }

        let center = m.iconCenter(ofSlot: slot)
        // 💡 How close to an icon's middle you must drop to make a folder (0.38 × icon size).
        let zone = m.iconSize * 0.38
        if abs(p.x - center.x) < zone, abs(p.y - center.y) < zone, model.canMerge(id, into: entries[c].id) {
            mergeTarget = entries[c].id
            return
        }
        mergeTarget = nil
        var target = p.x < center.x ? c : c + 1
        if from < target { target -= 1 }
        if target != from {
            withAnimation(moveSpring) { model.move(id: id, to: target) }
        }
    }

    /// While an icon is held near the left or right edge, turn the page.
    private func flipPageAtEdgeIfNeeded(_ m: GridMetrics) {
        // 💡 0.7 s between page turns while holding an icon at the edge.
        guard let id = draggingID, Date().timeIntervalSince(lastEdgeFlip) > 0.7 else { return }
        let edge = m.cellW * 0.3
        var dir = 0
        if dragLocation.x < edge { dir = -1 }
        else if dragLocation.x > m.gridW - edge { dir = 1 }
        let next = page + dir
        guard dir != 0, next >= 0, next < pageCount(m) else { return }
        lastEdgeFlip = Date()
        mergeTarget = nil
        withAnimation(pageSpring) { page = next }
        let target = min(next * m.perPage + m.slot(at: dragLocation), model.entries.count - 1)
        withAnimation(moveSpring) { model.move(id: id, to: target) }
    }

    // MARK: - Actions

    /// While searching, the arrow keys move the selection (left/right one app, up/down one
    /// row) and the page follows it. Without a search they do nothing special.
    private func startArrowKeys(_ m: GridMetrics) {
        if let a = arrowMonitor { NSEvent.removeMonitor(a) }
        arrowMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            // Plain arrows only: ⌘/⌥/⇧ + arrow keep their usual text editing meaning.
            let mods = e.modifierFlags.intersection([.command, .option, .control, .shift])
            guard mods.isEmpty, e.window is GridWindow, isSearching,
                  model.pendingDelete == nil, openFolderID == nil else { return e }
            let step: Int
            switch e.keyCode {
            case 123: step = -1           // left
            case 124: step = 1            // right
            case 125: step = m.cols       // down
            case 126: step = -m.cols      // up
            default: return e
            }
            let count = visible.count
            guard count > 0 else { return nil }
            let next = min(max(selected + step, 0), count - 1)
            selected = next
            let p = next / m.perPage
            if p != page { withAnimation(pageSpring) { page = p } }
            return nil
        }
    }

    /// A click that hits no icon: stops the wiggling, or else closes the grid.
    private func tapEmpty() {
        guard Date() > press.ignoreTapsUntil else { return }
        if model.editing {
            withAnimation(.easeOut(duration: 0.2)) { model.editing = false }
        } else {
            onClose()
        }
    }

    private func isNew(_ entry: GridEntry) -> Bool {
        switch entry {
        case .app(let a): return model.newKeys.contains(a.orderKey)
        case .folder(let f): return f.apps.contains { model.newKeys.contains($0.orderKey) }
        }
    }

    private func startEditing() {
        guard !model.editing, dragMode == .none else { return }
        withAnimation(.easeOut(duration: 0.2)) { model.editing = true }
    }

    private func askDelete(_ entry: GridEntry) {
        guard case .app(let app) = entry, app.fromAppStore else { return }
        withAnimation(.easeOut(duration: 0.15)) { model.pendingDelete = app }
    }

    private func open(_ entry: GridEntry) {
        // 💡 0.35 s after opening, clicks are ignored (see `shownAt`).
        guard Date().timeIntervalSince(shownAt) > 0.35, Date() > press.ignoreTapsUntil else { return }
        // While the icons wiggle, a click only stops the wiggling, like Launchpad.
        if model.editing {
            tapEmpty()
            return
        }
        switch entry {
        case .app(let app): launch(app)
        case .folder(let f):
            withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) { model.openFolderID = f.id }
        }
    }

    private func launch(_ item: AppItem) {
        model.markOpened(item.orderKey)
        onClose()
        NSWorkspace.shared.openApplication(
            at: item.url,
            configuration: NSWorkspace.OpenConfiguration(),
            completionHandler: nil
        )
    }
}

// MARK: - Folder panel

/// An open folder: its name (click to rename) and its apps. Drag inside to reorder,
/// drag outside the panel to take an app out.
struct FolderPanel: View {
    @ObservedObject var model: GridModel
    let folderID: String
    let metrics: GridMetrics
    var onLaunch: (AppItem) -> Void
    var onClose: () -> Void

    @State private var name = ""
    @State private var dragging: String?
    @State private var dragLocation: CGPoint = .zero
    @State private var outside = false
    @AppStorage(Prefs.folderColor) private var folderColor = Prefs.defaultFolderColor
    @AppStorage(Prefs.folderOpacity) private var folderOpacity = Prefs.defaultFolderOpacity

    var body: some View {
        let m = metrics
        let apps = model.folder(folderID)?.apps ?? []
        let rows = max(1, Int(ceil(Double(apps.count) / Double(m.cols))))
        let gridH = CGFloat(rows) * m.cellH
        let columns = Array(repeating: GridItem(.fixed(m.cellW), spacing: 0), count: m.cols)

        VStack(spacing: 6) {
            TextField("", text: $name)
                .textFieldStyle(.plain)
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .frame(width: 320)
                .onSubmit { model.renameFolder(folderID, to: name) }

            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(apps) { app in
                    EntryCell(entry: .app(app), iconSize: m.iconSize, cellH: m.cellH, highlighted: false,
                              showLabel: m.showLabels) {
                        onLaunch(app)
                    }
                    .opacity(dragging == app.id ? 0 : 1)
                }
            }
            .frame(width: m.gridW, height: gridH, alignment: .top)
            .overlay(alignment: .topLeading) {
                if let id = dragging, let app = apps.first(where: { $0.id == id }) {
                    EntryIcon(entry: .app(app), size: m.iconSize * 1.1)
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
                        .opacity(outside ? 0.6 : 1)
                        .position(dragLocation)
                        .allowsHitTesting(false)
                }
            }
            .coordinateSpace(name: "folder")
            .highPriorityGesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .named("folder"))
                    .onChanged { v in
                        if dragging == nil {
                            let i = m.slot(at: v.startLocation)
                            guard i < apps.count else { return }
                            dragging = apps[i].id
                        }
                        guard let id = dragging else { return }
                        dragLocation = v.location
                        let margin: CGFloat = 30
                        outside = v.location.x < -margin || v.location.x > m.gridW + margin
                            || v.location.y < -margin - 50 || v.location.y > gridH + margin
                        if !outside {
                            let target = min(m.slot(at: v.location), apps.count - 1)
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                model.moveInFolder(folderID, appID: id, to: target)
                            }
                        }
                    }
                    .onEnded { _ in
                        if let id = dragging {
                            if outside {
                                model.removeFromFolder(folderID, appID: id)
                                model.save()
                                onClose()
                            } else {
                                model.save()
                            }
                        }
                        dragging = nil
                        outside = false
                    }
            )
        }
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(folderColor.color.opacity(folderOpacity))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.4), radius: 30, y: 10)
        )
        .onAppear { name = model.folder(folderID)?.name ?? "" }
        .onDisappear { model.renameFolder(folderID, to: name) }
    }
}

// MARK: - Cells

struct EntryIcon: View {
    let entry: GridEntry
    let size: CGFloat

    var body: some View {
        switch entry {
        case .app(let app):
            Image(nsImage: IconCache.shared.icon(for: app))
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        case .folder(let f):
            FolderIcon(folder: f, size: size)
        }
    }
}

/// A folder shows its first nine apps in a 3 × 3 grid.
struct FolderIcon: View {
    let folder: Folder
    let size: CGFloat

    var body: some View {
        let inner = size * 0.24
        let gap = size * 0.05
        let apps = Array(folder.apps.prefix(9))
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                .fill(Color.white.opacity(0.22))
            VStack(spacing: gap) {
                ForEach(0..<3, id: \.self) { r in
                    HStack(spacing: gap) {
                        ForEach(0..<3, id: \.self) { c in
                            let i = r * 3 + c
                            if i < apps.count {
                                Image(nsImage: IconCache.shared.icon(for: apps[i]))
                                    .resizable()
                                    .interpolation(.medium)
                                    .frame(width: inner, height: inner)
                            } else {
                                Color.clear.frame(width: inner, height: inner)
                            }
                        }
                    }
                }
            }
        }
        .frame(width: size, height: size)
    }
}

struct EntryCell: View {
    let entry: GridEntry
    let iconSize: CGFloat
    let cellH: CGFloat
    let highlighted: Bool
    /// The search result Return opens: a soft box around the icon and its name.
    var selected = false
    var showLabel = true
    /// Grow the icon a little while the pointer is over it, like the Dock.
    var magnify = true
    /// Installed and not opened yet: a small blue dot before the name.
    var isNew = false
    /// Wiggle mode (long press). App Store apps show a delete badge.
    var editing = false
    /// The icon really moves: only on the page in front, the others stay still.
    var wiggles = false
    var onLongPress: () -> Void = {}
    var onDelete: () -> Void = {}
    let action: () -> Void
    @AppStorage(Prefs.labelColor) private var labelColor = Prefs.defaultLabelColor
    @State private var hovered = false

    private var deletable: Bool {
        if case .app(let a) = entry { return a.fromAppStore }
        return false
    }

    var body: some View {
        VStack(spacing: 8) {
            EntryIcon(entry: entry, size: iconSize)
                // 💡 1.12 = how much a hovered icon grows. Only a scale (GPU), so it costs nothing.
                .scaleEffect(highlighted ? 1.15 : (hovered && magnify ? 1.12 : 1))
                .animation(.spring(response: 0.22, dampingFraction: 0.7), value: hovered)
                .background(
                    RoundedRectangle(cornerRadius: iconSize * 0.25, style: .continuous)
                        .fill(Color.white.opacity(highlighted ? 0.25 : 0))
                        .frame(width: iconSize * 1.3, height: iconSize * 1.3)
                )
                .animation(.easeOut(duration: 0.12), value: highlighted)
                .overlay(alignment: .topLeading) {
                    if editing && deletable {
                        DeleteBadge(size: max(18, iconSize * 0.24))
                            .offset(x: -iconSize * 0.04, y: -iconSize * 0.04)
                            .onTapGesture(perform: onDelete)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                // Only the icon and its badge wiggle. The name stays still: drawing turned text
                // again for every frame was most of the work.
                .modifier(Wiggle(on: editing, moving: wiggles, seed: Double(abs(entry.id.hashValue) % 628) / 100))
            if showLabel {
                HStack(spacing: 5) {
                    if isNew {
                        // 💡 The "new app" dot, as in Launchpad.
                        Circle()
                            .fill(Color(red: 0.25, green: 0.6, blue: 1.0))
                            .frame(width: 7, height: 7)
                    }
                    Text(entry.name)
                        .font(.system(size: 13))
                        .foregroundColor(labelColor.color)
                        .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                        .lineLimit(1)
                }
                .padding(.horizontal, 4)
            }
        }
        .frame(minWidth: iconSize * 1.25)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: iconSize * 0.22, style: .continuous)
                .fill(Color.white.opacity(selected ? 0.18 : 0))
        )
        // Only the icon and its name are clickable, not the empty margin of the cell.
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .onTapGesture(perform: action)
        .frame(maxWidth: .infinity)
        .frame(height: cellH, alignment: .center)
    }
}

// MARK: - Wiggle and delete

/// The Launchpad wiggle: a gentle, steady rotation back and forth.
/// Driven by the display clock (TimelineView), so it never gets stuck half way and
/// keeps going however the page around it is redrawn.
struct Wiggle: ViewModifier {
    let on: Bool
    /// False on pages that are not in front: the clock is paused, but the view stays the
    /// same, so turning the page while wiggling does not rebuild the icons.
    let moving: Bool
    /// Different for each icon so they do not move in step.
    let seed: Double
    // 💡 How far an icon turns each way (degrees) and how many wiggles per second.
    static let angle = 1.4
    static let speed = 2.2
    // 💡 Redraws per second at most. The turn is so small that more is not visible, only costly.
    static let maxRate = 60.0

    func body(content: Content) -> some View {
        if on {
            TimelineView(.animation(minimumInterval: 1 / Self.maxRate, paused: !moving)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                content.rotationEffect(.degrees(moving ? sin(t * 2 * .pi * Self.speed + seed) * Self.angle : 0))
            }
        } else {
            content
        }
    }
}

/// The round × at the top-left of an App Store app while the icons wiggle.
struct DeleteBadge: View {
    let size: CGFloat
    var body: some View {
        ZStack {
            Circle().fill(Color(white: 0.92))
            Circle().stroke(Color.black.opacity(0.15), lineWidth: 0.5)
            Image(systemName: "xmark")
                .font(.system(size: size * 0.45, weight: .bold))
                .foregroundColor(Color(white: 0.25))
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
        .contentShape(Circle())
    }
}

/// "Delete “App”?" shown over the grid. Delete moves the app to the Trash (it can be
/// put back from there); App Store apps usually need your password.
struct DeleteDialog: View {
    let app: AppItem
    @ObservedObject var model: GridModel
    @State private var working = false
    @State private var failure: String?

    var body: some View {
        ZStack {
            Color.black.opacity(0.3)
                .contentShape(Rectangle())
                .onTapGesture(perform: cancel)
            VStack(spacing: 10) {
                Image(nsImage: IconCache.shared.icon(for: app))
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 64, height: 64)
                Text(L("“\(app.name)” silinsin mi?", "Delete “\(app.name)”?"))
                    .font(.system(size: 15, weight: .semibold))
                    .multilineTextAlignment(.center)
                Text(failure.map { L("Silinemedi: ", "Could not delete: ") + $0 }
                     ?? L("Uygulama Çöp Sepeti'ne taşınır. Mac'in parolanı sorabilir.",
                          "The app is moved to the Trash. Your Mac may ask for your password."))
                    .font(.system(size: 12))
                    .foregroundColor(failure == nil ? .secondary : .red)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button(action: cancel) {
                        Text(L("Vazgeç", "Cancel")).frame(maxWidth: .infinity)
                    }
                    if failure != nil {
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([app.url])
                        } label: {
                            Text(L("Finder'da Göster", "Show in Finder")).frame(maxWidth: .infinity)
                        }
                    } else {
                        Button(action: delete) {
                            Text(L("Sil", "Delete")).frame(maxWidth: .infinity)
                        }
                        .tint(.red)
                        .disabled(working)
                    }
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                .padding(.top, 6)
            }
            .padding(20)
            .frame(width: 300)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.4), radius: 20, y: 8)
            .environment(\.colorScheme, .dark)
        }
    }

    private func cancel() {
        withAnimation(.easeOut(duration: 0.15)) { model.pendingDelete = nil }
    }

    private func delete() {
        working = true
        model.trash(app) { message in
            working = false
            if let message = message {
                failure = message
            } else {
                cancel()
            }
        }
    }
}
