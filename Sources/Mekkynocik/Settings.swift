import AppKit
import Combine

enum Theme: String, CaseIterable, Identifiable {
    case light, dark, system
    var id: String { rawValue }
    var title: String {
        switch self {
        case .light: return "Svetlý"
        case .dark: return "Tmavý"
        case .system: return "Podľa systému"
        }
    }
    var appearance: NSAppearance? {
        switch self {
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        case .system: return nil
        }
    }
}

@MainActor
final class Settings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var theme: Theme { didSet { defaults.set(theme.rawValue, forKey: "theme") } }
    /// Panel opacity in percent, 10...100.
    @Published var opacity: Double { didSet { defaults.set(opacity, forKey: "opacity") } }
    /// On a Mac without a notch: draw a simulated notch (true) or a floating pill (false).
    @Published var simulatedNotch: Bool { didSet { defaults.set(simulatedNotch, forKey: "simulatedNotch") } }
    @Published var screenshotsOn: Bool { didSet { defaults.set(screenshotsOn, forKey: "screenshotsOn") } }
    @Published var clipboardOn: Bool { didSet { defaults.set(clipboardOn, forKey: "clipboardOn") } }

    @Published var musicOn: Bool { didSet { defaults.set(musicOn, forKey: "musicOn") } }
    @Published var glowOn: Bool { didSet { defaults.set(glowOn, forKey: "glowOn") } }

    @Published var agentsOn: Bool { didSet { defaults.set(agentsOn, forKey: "agentsOn") } }

    @Published var dictationOn: Bool { didSet { defaults.set(dictationOn, forKey: "dictationOn") } }

    /// Raw value of the tab shown on opening, or "" for the last used one.
    @Published var startTab: String { didSet { defaults.set(startTab, forKey: "startTab") } }

    @Published var titleOn: Bool { didSet { defaults.set(titleOn, forKey: "titleOn") } }

    init() {
        defaults.register(defaults: ["theme": Theme.light.rawValue, "opacity": 40.0, "simulatedNotch": true,
                                     "screenshotsOn": true, "clipboardOn": true,
                                     "musicOn": true, "glowOn": true, "agentsOn": true, "dictationOn": true, "titleOn": true])
        theme = Theme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .light
        opacity = min(100, max(10, defaults.double(forKey: "opacity")))
        simulatedNotch = defaults.bool(forKey: "simulatedNotch")
        screenshotsOn = defaults.bool(forKey: "screenshotsOn")
        clipboardOn = defaults.bool(forKey: "clipboardOn")
        musicOn = defaults.bool(forKey: "musicOn")
        glowOn = defaults.bool(forKey: "glowOn")
        agentsOn = defaults.bool(forKey: "agentsOn")
        dictationOn = defaults.bool(forKey: "dictationOn")
        titleOn = defaults.bool(forKey: "titleOn")
        startTab = defaults.string(forKey: "startTab") ?? ""
    }
}
