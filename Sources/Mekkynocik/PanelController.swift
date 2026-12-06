import AppKit
import Combine
import SwiftUI

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    // Allow the window to cover the menu bar area.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

enum BarStyle { case notch, simulated, floating, hidden }

@MainActor
final class PanelState: ObservableObject {
    @Published var expanded = false
    @Published var style: BarStyle = .notch
    @Published var barHeight: CGFloat = 32
    @Published var barWidth: CGFloat = 200
    /// Width of the collapsed bar while it shows the title of what is playing.
    @Published var titleWidth: CGFloat?
    /// Measured height of the opened canvas, which depends on the tab.
    @Published var canvasHeight: CGFloat = 240
    /// Width of the opened canvas, which depends on the tab.
    @Published var canvasWidth: CGFloat = 330
}

@MainActor
final class PanelController {
    private let settings: Settings
    private let media: MediaStore
    private let state = PanelState()
    private let panel: NotchPanel
    private let strip: LightStrip
    private var timer: Timer?
    private var cancellables: Set<AnyCancellable> = []
    private var pinnedUntil = Date.distantPast
    private var leftAt: Date?
    private var enteredAt: Date?

    /// Area that opens the panel; the collapsed window is larger to leave room for the glow.
    private var barRect = NSRect.zero
    private static let glowMargin: CGFloat = 40
    /// Space between the notch and the opened canvas.
    static let notchGap: CGFloat = 10
    /// Where the panel was before it shrank, so that it does not close under a resting pointer.
    private var keepRect: NSRect?

    init(settings: Settings, clipboard: ClipboardStore, screenshots: ScreenshotStore, media: MediaStore,
         agents: AgentStore, dictation: DictationStore, weather: WeatherStore, calendar: CalendarStore) {
        self.settings = settings
        self.media = media
        panel = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        // One step above the light strip, so the strip never covers the panel.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        strip = LightStrip(settings: settings, media: media, agents: agents, dictation: dictation)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false

        let root = RootView(state: state, settings: settings, clipboard: clipboard, screenshots: screenshots, media: media, agents: agents,
                            dictation: dictation, weather: weather, calendarStore: calendar)
        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []
        panel.contentView = hosting

        settings.$theme.sink { [weak self] theme in self?.panel.appearance = theme.appearance }
            .store(in: &cancellables)
        settings.$lightArea.dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &cancellables)
        settings.$barHidden.dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &cancellables)
        settings.$simulatedNotch.dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &cancellables)

        media.$current.map { $0?.playing == true }.removeDuplicates()
            .combineLatest(settings.$notchInfo.removeDuplicates())
            .dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.layout() }
            .store(in: &cancellables)

        state.$canvasWidth.removeDuplicates()
            .dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in
                if self?.state.expanded == true { self?.layout() }
            }
            .store(in: &cancellables)

        state.$canvasHeight.removeDuplicates()
            .dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in
                if self?.state.expanded == true { self?.layout() }
            }
            .store(in: &cancellables)

        layout()
        panel.orderFrontRegardless()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.trackMouse() }
        }
    }

    func expand(pinned: Bool = false) {
        if pinned { pinnedUntil = Date().addingTimeInterval(4) }
        leftAt = nil
        guard !state.expanded else { return }
        state.expanded = true
        layout()
        panel.orderFrontRegardless()
    }

    private func collapse() {
        state.expanded = false
        keepRect = nil
        panel.resignKey()
        layout()
    }

    private var screen: NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.screens.first
    }

    private func layout() {
        guard let screen else { return }
        let frame = screen.frame
        let menuBar = max(24, frame.maxY - screen.visibleFrame.maxY)
        var barWidth: CGFloat = 200
        var barHeight: CGFloat = menuBar
        var top = frame.maxY

        if screen.safeAreaInsets.top > 0 {
            state.style = .notch
            barHeight = screen.safeAreaInsets.top
            if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
                barWidth = frame.width - left.width - right.width
            }
        } else if settings.barHidden {
            state.style = .hidden
            barHeight = 32
            top = frame.maxY - menuBar - 8
        } else if settings.simulatedNotch {
            state.style = .simulated
        } else {
            state.style = .floating
            barHeight = 32
            top = frame.maxY - menuBar - 8
        }
        strip.layout(screen: screen, menuBar: menuBar)
        state.barHeight = barHeight
        state.barWidth = barWidth

        // With a notch, the window keeps a transparent strip beside it and the canvas starts below.
        let strip = state.style == .floating || state.style == .hidden ? 0 : barHeight + Self.notchGap
        barRect = NSRect(x: frame.midX - barWidth / 2, y: top - barHeight, width: barWidth, height: barHeight)
        // Without a bar, the pointer opens the panel from the middle of the menu bar.
        if state.style == .hidden {
            barRect = NSRect(x: frame.midX - barWidth / 2, y: frame.maxY - menuBar, width: barWidth, height: menuBar)
        }
        let margin = Self.glowMargin
        // Beside a real notch there is a wing on each side; otherwise the bar just gets wider.
        // The area that opens the panel (barRect) stays the same, so menus are not affected.
        let playing = media.current?.playing == true
        switch settings.notchInfo {
        case .title where playing:
            state.titleWidth = state.style == .notch ? barWidth + 2 * 150 : max(barWidth, 340)
        case .icon where playing:
            // Beside a real notch the icon needs a small wing; elsewhere it fits inside the bar.
            state.titleWidth = state.style == .notch ? barWidth + 2 * 36 : barWidth
        default:
            state.titleWidth = nil
        }
        let shownWidth = state.titleWidth ?? barWidth
        let target: NSRect
        if state.expanded {
            let size = NSSize(width: min(state.canvasWidth, frame.width - 40), height: state.canvasHeight.rounded(.up) + strip)
            target = NSRect(x: frame.midX - size.width / 2, y: top - size.height, width: size.width, height: size.height)
        } else {
            // The floating pill also needs room for the glow above it.
            let above = state.style == .floating ? margin : 0
            target = NSRect(x: frame.midX - shownWidth / 2 - margin, y: barRect.minY - margin,
                            width: shownWidth + 2 * margin, height: barHeight + margin + above)
        }
        // The window was already open: remember its old area while it changes size.
        if state.expanded && !panel.ignoresMouseEvents {
            keepRect = keepRect?.union(panel.frame) ?? panel.frame
        }
        // Collapsed, the window is only decoration and must not block clicks.
        panel.ignoresMouseEvents = !state.expanded
        panel.setFrame(target, display: true)
    }

    /// Opens after the pointer rests on the bar, closes shortly after it leaves the panel.
    private func trackMouse() {
        let area = state.expanded ? panel.frame : barRect
        let mouse = NSEvent.mouseLocation
        var inside = area.insetBy(dx: -2, dy: -2).contains(mouse)
        if state.expanded {
            if inside {
                keepRect = nil
            } else {
                inside = keepRect?.contains(mouse) == true
            }
        }
        let now = Date()
        if !state.expanded {
            // An excluded app or a full-screen app is in front: do not open under the pointer.
            if settings.quiet {
                enteredAt = nil
                return
            }
            if inside {
                if let since = enteredAt, now.timeIntervalSince(since) > 0.15 { expand() }
                if enteredAt == nil { enteredAt = now }
            } else {
                enteredAt = nil
            }
            return
        }
        // Stay open while a mouse button is held (dragging a screenshot out).
        if inside || NSEvent.pressedMouseButtons != 0 || now < pinnedUntil {
            leftAt = nil
        } else if let since = leftAt {
            if now.timeIntervalSince(since) > 0.5 {
                enteredAt = nil
                collapse()
            }
        } else {
            leftAt = now
        }
    }
}
