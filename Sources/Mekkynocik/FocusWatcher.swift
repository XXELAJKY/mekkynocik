import AppKit

/// Decides whether the panel and the glow stay quiet: the app in front is on the excluded list,
/// or it covers the whole screen (a virtual machine, a game, a video).
@MainActor
final class FocusWatcher {
    private let settings: Settings
    private var timer: Timer?
    private let ownID = Bundle.main.bundleIdentifier

    init(settings: Settings) {
        self.settings = settings
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.evaluate() }
            }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.evaluate() }
        }
        evaluate()
    }

    func evaluate() {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        // Our own panel never changes the answer.
        if app.bundleIdentifier == ownID { return }
        let excluded = app.bundleIdentifier.map { id in settings.excludedApps.contains { $0.bundleID == id } } ?? false
        let quiet = excluded || (settings.hideInFullscreen && Self.coversScreen(app))
        if settings.quiet != quiet { settings.quiet = quiet }
    }

    /// True when a normal window of the app is as large as a whole screen.
    private static func coversScreen(_ app: NSRunningApplication) -> Bool {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return false }
        let sizes = NSScreen.screens.map { $0.frame.size }
        for window in list {
            guard (window[kCGWindowOwnerPID as String] as? Int32) == app.processIdentifier,
                  (window[kCGWindowLayer as String] as? Int) == 0,
                  let dictionary = window[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: dictionary) else { continue }
            if sizes.contains(where: { rect.width >= $0.width - 1 && rect.height >= $0.height - 1 }) { return true }
        }
        return false
    }
}
