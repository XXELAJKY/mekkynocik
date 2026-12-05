import AppKit
import ImageIO
import NotchCore

struct Shot: Identifiable, Equatable {
    let url: URL
    let date: Date
    let thumbnail: NSImage
    var id: URL { url }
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

    func refresh() {
        guard settings.screenshotsOn else {
            if !shots.isEmpty { shots = [] }
            return
        }
        let keys: [URLResourceKey] = [.creationDateKey]
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys,
                                                                      options: [.skipsHiddenFiles]) else {
            if !folderError { folderError = true }
            return
        }
        if folderError { folderError = false }
        let images = files.filter { ["png", "jpg", "jpeg", "heic", "tiff"].contains($0.pathExtension.lowercased()) }.count
        if images != imageCount { imageCount = images }
        let newest = files
            .filter { ScreenshotFilter.isScreenshot(fileName: $0.lastPathComponent, marked: isMarked($0)) }
            .map { ($0, (try? $0.resourceValues(forKeys: Set(keys)).creationDate) ?? .distantPast) }
            .sorted { $0.1 > $1.1 }
            .prefix(9)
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
