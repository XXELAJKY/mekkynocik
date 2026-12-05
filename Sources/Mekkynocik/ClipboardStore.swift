import AppKit
import NotchCore

/// Watches the pasteboard and keeps a text history on this Mac only.
@MainActor
final class ClipboardStore: ObservableObject {
    @Published private(set) var history = ClipboardHistory()
    private let settings: Settings
    private let file: URL
    private var lastChange = NSPasteboard.general.changeCount
    private var timer: Timer?
    /// Called with PNG data when an image-only item (a screenshot to clipboard) appears.
    var onImage: ((Data) -> Void)?

    init(settings: Settings) {
        self.settings = settings
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Mekkynocik", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        file = folder.appendingPathComponent("clipboard.json")
        if let data = try? Data(contentsOf: file),
           let saved = try? JSONDecoder().decode(ClipboardHistory.self, from: data) {
            history = saved
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
    }

    private func poll() {
        let board = NSPasteboard.general
        guard board.changeCount != lastChange else { return }
        lastChange = board.changeCount
        guard settings.clipboardOn || settings.screenshotsOn else { return }
        let types = (board.types ?? []).map(\.rawValue)
        guard !ClipboardHistory.isPrivate(types: types) else { return }
        if ClipboardHistory.isImageOnly(types: types) {
            if settings.screenshotsOn, let png = pngData(board) { onImage?(png) }
            return
        }
        guard settings.clipboardOn, let text = board.string(forType: .string) else { return }
        history.add(text)
        save()
    }

    private func pngData(_ board: NSPasteboard) -> Data? {
        if let png = board.data(forType: .png) { return png }
        guard let tiff = board.data(forType: .tiff), let image = NSBitmapImageRep(data: tiff) else { return nil }
        return image.representation(using: .png, properties: [:])
    }

    func copyImage(at url: URL) {
        guard let image = NSImage(contentsOf: url) else { return }
        let board = NSPasteboard.general
        board.clearContents()
        board.writeObjects([image])
        lastChange = board.changeCount
    }

    func copy(_ item: ClipItem) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(item.text, forType: .string)
        lastChange = board.changeCount
    }

    func remove(_ item: ClipItem) {
        history.remove(id: item.id)
        save()
    }

    func clear() {
        history.clear()
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(history) else { return }
        try? data.write(to: file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}
