import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var controller: PanelController?
    private var statusItem: NSStatusItem?
    private var media: MediaStore?
    private var settings: Settings?
    private let lightMenu = NSMenu()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let settings = Settings()
        self.settings = settings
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
        let light = NSMenuItem(title: "Osvetlenie", action: nil, keyEquivalent: "")
        lightMenu.delegate = self
        light.submenu = lightMenu
        menu.addItem(light)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Ukončiť", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    func applicationWillTerminate(_ notification: Notification) {
        media?.stop()
    }

    /// Rebuilt on every opening, so the check marks match the settings.
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === lightMenu, let settings else { return }
        menu.removeAllItems()
        let toggle = NSMenuItem(title: "Zapnuté", action: #selector(toggleLight), keyEquivalent: "")
        toggle.target = self
        toggle.state = settings.lightOn ? .on : .off
        menu.addItem(toggle)
        menu.addItem(.separator())
        for preset in LightColor.presets {
            let item = NSMenuItem(title: preset.name, action: #selector(pickLight(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset.hue
            item.state = settings.lightOn && settings.lightHue == preset.hue ? .on : .off
            menu.addItem(item)
        }
    }

    @objc private func toggleLight() {
        settings?.lightOn.toggle()
    }

    @objc private func pickLight(_ sender: NSMenuItem) {
        guard let hue = sender.representedObject as? Double else { return }
        settings?.lightHue = hue
        settings?.lightOn = true
    }

    @objc private func openPanel() {
        controller?.expand(pinned: true)
    }
}
