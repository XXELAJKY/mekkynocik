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
        guard settings.clipboardOn else { return }
        let types = (board.types ?? []).map(\.rawValue)
        guard !ClipboardHistory.isPrivate(types: types), let text = board.string(forType: .string) else { return }
        history.add(text)
        save()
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
