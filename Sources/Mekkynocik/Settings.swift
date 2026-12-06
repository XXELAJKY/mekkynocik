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

/// What the closed notch shows while something is playing.
enum NotchInfo: String, CaseIterable, Identifiable {
    case title, icon, off
    var id: String { rawValue }
    var label: String {
        switch self {
        case .title: return "Ikonka a názov"
        case .icon: return "Len ikonka"
        case .off: return "Nič"
        }
    }
}

/// Where the light shows. The notch always glows; the others add the top of the screen.
enum LightArea: String, CaseIterable, Identifiable {
    case notch, edge, bar
    var id: String { rawValue }
    var label: String {
        switch self {
        case .notch: return "Len notch"
        case .edge: return "Horný okraj"
        case .bar: return "Celá lišta"
        }
    }
}

/// A calendar given by its iCal (ICS) address. The address is private, it stays only in this Mac's settings.
struct CalendarSource: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var url: String
}

/// An app that keeps the panel and the glow quiet while it is in front.
struct ExcludedApp: Codable, Identifiable, Equatable {
    var bundleID: String
    var name: String
    var id: String { bundleID }
}

@MainActor
final class Settings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var theme: Theme { didSet { defaults.set(theme.rawValue, forKey: "theme") } }
    /// Panel opacity in percent, 10...100.
    @Published var opacity: Double { didSet { defaults.set(opacity, forKey: "opacity") } }
    /// On a Mac without a notch: draw a simulated notch (true) or a floating pill (false).
    @Published var simulatedNotch: Bool { didSet { defaults.set(simulatedNotch, forKey: "simulatedNotch") } }
    /// On a Mac without a notch: draw no bar at all; the panel opens from the middle of the menu bar.
    @Published var barHidden: Bool { didSet { defaults.set(barHidden, forKey: "barHidden") } }
    @Published var screenshotsOn: Bool { didSet { defaults.set(screenshotsOn, forKey: "screenshotsOn") } }
    @Published var clipboardOn: Bool { didSet { defaults.set(clipboardOn, forKey: "clipboardOn") } }

    @Published var musicOn: Bool { didSet { defaults.set(musicOn, forKey: "musicOn") } }
    @Published var glowOn: Bool { didSet { defaults.set(glowOn, forKey: "glowOn") } }

    @Published var agentsOn: Bool { didSet { defaults.set(agentsOn, forKey: "agentsOn") } }

    @Published var dictationOn: Bool { didSet { defaults.set(dictationOn, forKey: "dictationOn") } }

    /// Raw value of the tab shown on opening, or "" for the last used one.
    @Published var startTab: String { didSet { defaults.set(startTab, forKey: "startTab") } }

    /// Light switched on by hand, independent of the automatic effects.
    @Published var lightOn: Bool { didSet { defaults.set(lightOn, forKey: "lightOn") } }
    /// Hue 0...1 of the manual light; a negative value means warm white.
    @Published var lightHue: Double { didSet { defaults.set(lightHue, forKey: "lightHue") } }

    /// Gentle irregular pulse of the glow around the notch while something plays.
    @Published var pulseOn: Bool { didSet { defaults.set(pulseOn, forKey: "pulseOn") } }
    /// 0...1
    @Published var pulseStrength: Double { didSet { defaults.set(pulseStrength, forKey: "pulseStrength") } }

    @Published var lightArea: LightArea { didSet { defaults.set(lightArea.rawValue, forKey: "lightArea") } }

    @Published var weatherOn: Bool { didSet { defaults.set(weatherOn, forKey: "weatherOn") } }
    @Published var calendarOn: Bool { didSet { defaults.set(calendarOn, forKey: "calendarOn") } }
    /// Take the place of the forecast from the Mac's location instead of the chosen city.
    @Published var weatherByLocation: Bool { didSet { defaults.set(weatherByLocation, forKey: "weatherByLocation") } }
    @Published var weatherCity: String { didSet { defaults.set(weatherCity, forKey: "weatherCity") } }
    @Published var weatherLat: Double { didSet { defaults.set(weatherLat, forKey: "weatherLat") } }
    @Published var weatherLon: Double { didSet { defaults.set(weatherLon, forKey: "weatherLon") } }
    @Published var calendars: [CalendarSource] {
        didSet { defaults.set(try? JSONEncoder().encode(calendars), forKey: "calendarSources") }
    }

    @Published var excludedApps: [ExcludedApp] {
        didSet { defaults.set(try? JSONEncoder().encode(excludedApps), forKey: "excludedApps") }
    }
    /// Stay quiet while an app covers the whole screen.
    @Published var hideInFullscreen: Bool { didSet { defaults.set(hideInFullscreen, forKey: "hideInFullscreen") } }
    /// While quiet, still show the light along the top of the screen.
    @Published var stripInFullscreen: Bool { didSet { defaults.set(stripInFullscreen, forKey: "stripInFullscreen") } }
    /// Set by the focus watcher, never saved.
    @Published var quiet = false

    @Published var notchInfo: NotchInfo { didSet { defaults.set(notchInfo.rawValue, forKey: "notchInfo") } }

    init() {
        defaults.register(defaults: ["theme": Theme.light.rawValue, "opacity": 40.0, "simulatedNotch": true, "barHidden": false, "hideInFullscreen": false, "stripInFullscreen": false,
                                     "screenshotsOn": true, "clipboardOn": true,
                                     "musicOn": true, "glowOn": true, "agentsOn": true, "dictationOn": true, "titleOn": true,
                                     "lightOn": false, "lightHue": 0.6,
                                     "pulseOn": true, "pulseStrength": 0.5,
                                     "weatherOn": true, "calendarOn": true, "weatherByLocation": false,
                                     "weatherCity": "Bratislava", "weatherLat": 48.1486, "weatherLon": 17.1077])
        theme = Theme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .light
        opacity = min(100, max(10, defaults.double(forKey: "opacity")))
        simulatedNotch = defaults.bool(forKey: "simulatedNotch")
        barHidden = defaults.bool(forKey: "barHidden")
        hideInFullscreen = defaults.bool(forKey: "hideInFullscreen")
        stripInFullscreen = defaults.bool(forKey: "stripInFullscreen")
        excludedApps = (defaults.data(forKey: "excludedApps")
            .flatMap { try? JSONDecoder().decode([ExcludedApp].self, from: $0) }) ?? []
        screenshotsOn = defaults.bool(forKey: "screenshotsOn")
        clipboardOn = defaults.bool(forKey: "clipboardOn")
        musicOn = defaults.bool(forKey: "musicOn")
        glowOn = defaults.bool(forKey: "glowOn")
        agentsOn = defaults.bool(forKey: "agentsOn")
        dictationOn = defaults.bool(forKey: "dictationOn")
        lightOn = defaults.bool(forKey: "lightOn")
        lightHue = min(1, defaults.double(forKey: "lightHue"))
        pulseOn = defaults.bool(forKey: "pulseOn")
        pulseStrength = min(1, max(0, defaults.double(forKey: "pulseStrength")))
        lightArea = LightArea(rawValue: defaults.string(forKey: "lightArea") ?? "") ?? .edge
        // Older versions had only an on/off switch; keep "off" if it was chosen.
        notchInfo = NotchInfo(rawValue: defaults.string(forKey: "notchInfo") ?? "")
            ?? (defaults.bool(forKey: "titleOn") ? .title : .off)
        startTab = defaults.string(forKey: "startTab") ?? ""
        weatherOn = defaults.bool(forKey: "weatherOn")
        calendarOn = defaults.bool(forKey: "calendarOn")
        weatherByLocation = defaults.bool(forKey: "weatherByLocation")
        weatherCity = defaults.string(forKey: "weatherCity") ?? "Bratislava"
        weatherLat = defaults.double(forKey: "weatherLat")
        weatherLon = defaults.double(forKey: "weatherLon")
        calendars = (defaults.data(forKey: "calendarSources")
            .flatMap { try? JSONDecoder().decode([CalendarSource].self, from: $0) }) ?? []
    }
}
