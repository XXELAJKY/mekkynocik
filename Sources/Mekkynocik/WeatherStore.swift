import Combine
import Foundation
import NotchCore

/// Forecast from Open-Meteo (no account, no key). Only the coordinates are sent.
@MainActor
final class WeatherStore: ObservableObject {
    @Published private(set) var forecast: Forecast?
    @Published private(set) var failed = false
    @Published private(set) var loading = false
    @Published private(set) var locationDenied = false
    @Published private(set) var results: [GeoPlace] = []
    @Published private(set) var searching = false
    @Published private(set) var searchFailed = false

    private let settings: Settings
    private let location = LocationHelper()
    private var loadedAt: Date?
    private var cancellables: Set<AnyCancellable> = []

    init(settings: Settings) {
        self.settings = settings
        Publishers.CombineLatest3(settings.$weatherLat, settings.$weatherLon, settings.$weatherByLocation)
            .dropFirst().debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.refresh(force: true) }
            .store(in: &cancellables)
        settings.$weatherOn.removeDuplicates().dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] on in if on { self?.refresh(force: true) } }
            .store(in: &cancellables)
    }

    /// Called when the tab opens; loads again only when the data is older than 15 minutes.
    func refresh(force: Bool = false) {
        guard settings.weatherOn, !loading else { return }
        if !force, let loadedAt, Date().timeIntervalSince(loadedAt) < 900, forecast != nil { return }
        if settings.weatherByLocation {
            loading = true
            location.locate { [weak self] place in
                guard let self else { return }
                self.loading = false
                guard let place else {
                    self.locationDenied = true
                    self.load()
                    return
                }
                self.locationDenied = false
                if self.settings.weatherCity != place.name { self.settings.weatherCity = place.name }
                self.load(latitude: place.latitude, longitude: place.longitude)
            }
        } else {
            load()
        }
    }

    private func load(latitude: Double? = nil, longitude: Double? = nil) {
        let lat = latitude ?? settings.weatherLat, lon = longitude ?? settings.weatherLon
        let query = "https://api.open-meteo.com/v1/forecast?latitude=\(String(format: "%.4f", lat))&longitude=\(String(format: "%.4f", lon))"
            + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day"
            + "&hourly=temperature_2m,weather_code,is_day"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min"
            + "&timezone=auto&forecast_days=6"
        guard let url = URL(string: query) else { return }
        loading = true
        Task {
            let data = try? await URLSession.shared.data(from: url).0
            let parsed = data.flatMap { WeatherParser.parse($0) }
            loading = false
            if let parsed {
                forecast = parsed
                failed = false
                loadedAt = Date()
            } else {
                failed = true
            }
        }
    }

    func search(_ text: String) {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count >= 2,
              let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://geocoding-api.open-meteo.com/v1/search?name=\(encoded)&count=5&language=sk&format=json")
        else { return }
        searching = true
        searchFailed = false
        Task {
            let data = try? await URLSession.shared.data(from: url).0
            searching = false
            if let data {
                results = GeoParser.parse(data)
            } else {
                results = []
                searchFailed = true
            }
        }
    }

    func choose(_ place: GeoPlace) {
        settings.weatherByLocation = false
        settings.weatherCity = place.name
        settings.weatherLat = place.latitude
        settings.weatherLon = place.longitude
        results = []
    }
}
