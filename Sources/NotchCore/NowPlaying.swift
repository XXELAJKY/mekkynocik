import Foundation

/// One line of `mediaremote-adapter.pl … stream --no-diff`.
public struct NowPlaying: Equatable {
    public var title: String
    public var artist: String
    public var bundle: String
    public var playing: Bool
    public var duration: Double
    public var elapsed: Double
    public var timestamp: Date?
    public var rate: Double
    public var artwork: Data?

    /// Returns `.some(nil)` when nothing is playing and `nil` for lines that are not updates.
    public static func parse(line: Data) -> NowPlaying?? {
        guard let root = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              root["type"] as? String == "data",
              let payload = root["payload"] as? [String: Any] else { return nil }
        guard let title = payload["title"] as? String else { return .some(nil) }
        let parent = payload["parentApplicationBundleIdentifier"] as? String
        return NowPlaying(
            title: title,
            artist: payload["artist"] as? String ?? "",
            bundle: parent ?? payload["bundleIdentifier"] as? String ?? "",
            playing: payload["playing"] as? Bool ?? false,
            duration: payload["duration"] as? Double ?? 0,
            elapsed: payload["elapsedTime"] as? Double ?? 0,
            timestamp: (payload["timestamp"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) },
            rate: payload["playbackRate"] as? Double ?? 1,
            artwork: (payload["artworkData"] as? String).flatMap { Data(base64Encoded: $0, options: .ignoreUnknownCharacters) }
        )
    }

    public var isSpeech: Bool { bundle == "com.apple.podcasts" }

    public var sourceName: String {
        switch bundle {
        case "com.apple.Music": return "Music"
        case "com.apple.podcasts": return "Podcasts"
        case "com.apple.Safari": return "Safari"
        case "com.google.Chrome": return "Chrome"
        default: return bundle.split(separator: ".").last.map(String.init) ?? ""
        }
    }

    /// A site installed as its own app from Safari or Chrome, for example YouTube.
    public var isWebApp: Bool {
        bundle.hasPrefix("com.apple.Safari.WebApp") || bundle.hasPrefix("com.google.Chrome.app.")
    }

    /// Estimated position in seconds at the given moment.
    public func position(at now: Date) -> Double {
        var value = elapsed
        if playing, let timestamp { value += now.timeIntervalSince(timestamp) * (rate > 0 ? rate : 1) }
        return max(0, duration > 0 ? min(value, duration) : value)
    }
}
