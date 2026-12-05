import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: PanelController?
    private var statusItem: NSStatusItem?
    private var media: MediaStore?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let settings = Settings()
        let clipboard = ClipboardStore(settings: settings)
        let screenshots = ScreenshotStore(settings: settings)
        clipboard.onImage = { [weak screenshots] data in screenshots?.addFromClipboard(data) }
        let media = MediaStore(settings: settings)
        self.media = media
        controller = PanelController(settings: settings, clipboard: clipboard, screenshots: screenshots, media: media,
                                     agents: AgentStore(settings: settings),
                                     dictation: DictationStore(settings: settings))

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled",
                                     accessibilityDescription: "Mekkynocik")
        let menu = NSMenu()
        let open = NSMenuItem(title: "Otvoriť panel", action: #selector(openPanel), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Ukončiť", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    func applicationWillTerminate(_ notification: Notification) {
        media?.stop()
    }

    @objc private func openPanel() {
        controller?.expand(pinned: true)
    }
}
