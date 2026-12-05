import AppKit
import ImageIO
import NotchCore

struct Shot: Identifiable, Equatable {
    let url: URL
    let date: Date
    let thumbnail: NSImage
    var id: URL { url }
    var fromClipboard: Bool { url.lastPathComponent.hasPrefix("clip-") }
}

/// Shows the newest screenshots from the folder where macOS saves them.
@MainActor
final class ScreenshotStore: ObservableObject {
    @Published private(set) var shots: [Shot] = []
    @Published private(set) var folderError = false
    @Published private(set) var imageCount = 0
    private let settings: Settings
    private var timer: Timer?

    init(settings: Settings) {
        self.settings = settings
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        refresh()
    }

    private var folder: URL {
        if let path = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") {
            return URL(fileURLWithPath: (path as NSString).expandingTildeInPath, isDirectory: true)
        }
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
    }

    var folderName: String { (folder.path as NSString).abbreviatingWithTildeInPath }

    func openFolder() { NSWorkspace.shared.open(folder) }

    /// Screenshots taken to clipboard are kept here, private to this user.
    private let clipFolder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Mekkynocik/shots", isDirectory: true)
    private static let clipLimit = 20

    func addFromClipboard(_ png: Data) {
        let manager = FileManager.default
        try? manager.createDirectory(at: clipFolder, withIntermediateDirectories: true,
                                     attributes: [.posixPermissions: 0o700])
        let url = clipFolder.appendingPathComponent("clip-\(Int(Date().timeIntervalSince1970 * 1000)).png")
        guard (try? png.write(to: url, options: .atomic)) != nil else { return }
        try? manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        // Names start with the time, so name order is age order.
        for old in clipFiles().sorted(by: { $0.lastPathComponent > $1.lastPathComponent }).dropFirst(Self.clipLimit) {
            try? manager.removeItem(at: old)
        }
        refresh()
    }

    /// All saved screenshot files in the watched folder, not only the newest ones shown.
    private func savedFiles() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil,
                                                                  options: [.skipsHiddenFiles])) ?? []
        return files.filter { ScreenshotFilter.isScreenshot(fileName: $0.lastPathComponent, marked: isMarked($0)) }
    }

    var savedCount: Int { savedFiles().count }
    var clipboardCount: Int { clipFiles().count }

    /// Saved files go to the Trash so they can be restored; clipboard copies are removed.
    func delete(_ shot: Shot) {
        if shot.fromClipboard {
            try? FileManager.default.removeItem(at: shot.url)
        } else {
            try? FileManager.default.trashItem(at: shot.url, resultingItemURL: nil)
        }
        refresh()
    }

    func deleteAll() {
        for url in savedFiles() { try? FileManager.default.trashItem(at: url, resultingItemURL: nil) }
        clearClipboardShots()
    }

    func clearClipboardShots() {
        for url in clipFiles() { try? FileManager.default.removeItem(at: url) }
        refresh()
    }

    private func clipFiles() -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: clipFolder, includingPropertiesForKeys: [.creationDateKey],
                                                      options: [.skipsHiddenFiles])) ?? []
    }

    func refresh() {
        guard settings.screenshotsOn else {
            if !shots.isEmpty { shots = [] }
            return
        }
        let keys: [URLResourceKey] = [.creationDateKey]
        let listed = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys,
                                                                  options: [.skipsHiddenFiles])
        if folderError != (listed == nil) { folderError = listed == nil }
        let files = listed ?? []
        let images = files.filter { ["png", "jpg", "jpeg", "heic", "tiff"].contains($0.pathExtension.lowercased()) }.count
        if images != imageCount { imageCount = images }
        let saved = files.filter { ScreenshotFilter.isScreenshot(fileName: $0.lastPathComponent, marked: isMarked($0)) }
        let newest = (saved + clipFiles())
            .map { ($0, (try? $0.resourceValues(forKeys: Set(keys)).creationDate) ?? .distantPast) }
            .sorted { $0.1 > $1.1 }
            .prefix(12)
        guard newest.map(\.0) != shots.map(\.url) else { return }
        shots = newest.compactMap { url, date in
            if let old = shots.first(where: { $0.url == url }) { return old }
            return thumbnail(url).map { Shot(url: url, date: date, thumbnail: $0) }
        }
    }

    private func isMarked(_ url: URL) -> Bool {
        getxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0) > 0
    }

    private func thumbnail(_ url: URL) -> NSImage? {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 400]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: image, size: .zero)
    }
}
