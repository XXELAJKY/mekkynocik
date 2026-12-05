import Foundation

public enum ScreenshotFilter {
    static let extensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff"]
    static let prefixes = ["screenshot", "screen shot", "snimka obrazovky"]

    /// `marked` is true when macOS tagged the file as a screen capture.
    public static func isScreenshot(fileName: String, marked: Bool) -> Bool {
        let url = URL(fileURLWithPath: fileName)
        guard !fileName.hasPrefix("."), extensions.contains(url.pathExtension.lowercased()) else { return false }
        if marked { return true }
        let plain = fileName.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return prefixes.contains { plain.hasPrefix($0) }
    }
}
