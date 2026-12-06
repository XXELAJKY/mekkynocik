import AppKit
import SwiftUI

struct StripView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var media: MediaStore
    @ObservedObject var agents: AgentStore
    @ObservedObject var dictation: DictationStore

    var body: some View {
        let glow = glowColor(settings: settings, media: media, agents: agents, dictation: dictation, forStrip: true)
        Group {
            if let glow {
                if settings.lightArea == .bar {
                    // Faint, so that the menus stay readable.
                    glow.opacity(0.25)
                } else {
                    VStack(spacing: 0) {
                        glow.frame(height: 3)
                        LinearGradient(colors: [glow.opacity(0.55), glow.opacity(0)], startPoint: .top, endPoint: .bottom)
                    }
                }
            } else {
                Color.clear
            }
        }
        .animation(.easeInOut(duration: 0.4), value: glow)
        .allowsHitTesting(false)
    }
}

/// A click-through window along the top edge of the screen.
@MainActor
final class LightStrip {
    private let settings: Settings
    private let window: NSPanel

    init(settings: Settings, media: MediaStore, agents: AgentStore, dictation: DictationStore) {
        self.settings = settings
        window = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.ignoresMouseEvents = true
        let hosting = NSHostingView(rootView: StripView(settings: settings, media: media, agents: agents,
                                                       dictation: dictation))
        hosting.sizingOptions = []
        window.contentView = hosting
    }

    func layout(screen: NSScreen, menuBar: CGFloat) {
        guard settings.lightArea != .notch else {
            window.orderOut(nil)
            return
        }
        let height = settings.lightArea == .bar ? max(menuBar, screen.safeAreaInsets.top) : 12
        let frame = NSRect(x: screen.frame.minX, y: screen.frame.maxY - height, width: screen.frame.width, height: height)
        if window.frame != frame { window.setFrame(frame, display: true) }
        if !window.isVisible { window.orderFrontRegardless() }
    }
}
