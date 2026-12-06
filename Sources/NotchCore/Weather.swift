import Foundation

public struct WeatherNow: Equatable {
    public var temperature: Double
    public var feelsLike: Double
    public var humidity: Int
    public var wind: Double
    public var code: Int
    public var isDay: Bool
    /// Local time of the place, "2026-12-06T12:45".
    public var time: String

    /// "12:45"
    public var clock: String { time.count >= 16 ? String(time.dropFirst(11).prefix(5)) : "" }
}

public struct WeatherHour: Equatable {
    /// "12"
    public var hour: String
    public var temperature: Double
    public var code: Int
    public var isDay: Bool
}

public struct WeatherDay: Equatable {
    /// "2026-12-07"
    public var date: String
    public var low: Double
    public var high: Double
    public var code: Int

    /// "Pondelok"
    public var weekdayName: String {
        let parts = date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return date }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        guard let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) else {
            return date
        }
        let name = SlovakDate.weekday(calendar.component(.weekday, from: day))
        return "\(name.prefix(1).uppercased())\(name.dropFirst())"
    }
}

public struct Forecast: Equatable {
    public var now: WeatherNow
    /// The next hours, starting with the current one.
    public var hours: [WeatherHour]
    /// The days after today.
    public var days: [WeatherDay]
}

public enum WeatherParser {
    public static let hoursShown = 7
    public static let daysShown = 5

    /// Reads an answer of the Open-Meteo forecast service.
    public static func parse(_ data: Data) -> Forecast? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let current = root["current"] as? [String: Any],
              let time = current["time"] as? String,
              let temperature = number(current["temperature_2m"]) else { return nil }
        let now = WeatherNow(
            temperature: temperature,
            feelsLike: number(current["apparent_temperature"]) ?? temperature,
            humidity: Int((number(current["relative_humidity_2m"]) ?? 0).rounded()),
            wind: number(current["wind_speed_10m"]) ?? 0,
            code: Int(number(current["weather_code"]) ?? 0),
            isDay: (number(current["is_day"]) ?? 1) != 0,
            time: time)

        var hours: [WeatherHour] = []
        if let hourly = root["hourly"] as? [String: Any],
           let times = hourly["time"] as? [String],
           let temps = hourly["temperature_2m"] as? [Any] {
            let codes = hourly["weather_code"] as? [Any] ?? []
            let days = hourly["is_day"] as? [Any] ?? []
            // Times are written like "2026-12-06T12:00", so they can be compared as text.
            let startOfHour = String(time.prefix(13)) + ":00"
            if let first = times.firstIndex(where: { $0 >= startOfHour }) {
                for index in first..<min(times.count, first + hoursShown) where index < temps.count {
                    guard let value = number(temps[index]) else { continue }
                    hours.append(WeatherHour(
                        hour: String(times[index].dropFirst(11).prefix(2)),
                        temperature: value,
                        code: index < codes.count ? Int(number(codes[index]) ?? 0) : 0,
                        isDay: index < days.count ? (number(days[index]) ?? 1) != 0 : true))
                }
            }
        }

        var days: [WeatherDay] = []
        if let daily = root["daily"] as? [String: Any],
           let dates = daily["time"] as? [String],
           let highs = daily["temperature_2m_max"] as? [Any],
           let lows = daily["temperature_2m_min"] as? [Any] {
            let codes = daily["weather_code"] as? [Any] ?? []
            // The first entry is today.
            for index in 1..<max(1, dates.count) where index < highs.count && index < lows.count && days.count < daysShown {
                guard let high = number(highs[index]), let low = number(lows[index]) else { continue }
                days.append(WeatherDay(date: dates[index], low: low, high: high,
                                       code: index < codes.count ? Int(number(codes[index]) ?? 0) : 0))
            }
        }
        return Forecast(now: now, hours: hours, days: days)
    }

    private static func number(_ value: Any?) -> Double? {
        (value as? NSNumber)?.doubleValue
    }
}

/// Meaning of the WMO weather codes used by Open-Meteo.
public enum WeatherCode {
    public static func text(_ code: Int) -> String {
        switch code {
        case 0: return "Jasno"
        case 1: return "Prevažne jasno"
        case 2: return "Polooblačno"
        case 3: return "Zamračené"
        case 45, 48: return "Hmla"
        case 51, 53, 55: return "Mrholenie"
        case 56, 57: return "Mrznúce mrholenie"
        case 61, 63: return "Dážď"
        case 65: return "Silný dážď"
        case 66, 67: return "Mrznúci dážď"
        case 71, 73, 75, 77: return "Sneženie"
        case 80, 81: return "Prehánky"
        case 82: return "Silné prehánky"
        case 85, 86: return "Snehové prehánky"
        case 95: return "Búrka"
        case 96, 99: return "Búrka s krúpami"
        default: return "Neznáme"
        }
    }

    /// Name of an SF Symbol.
    public static func symbol(_ code: Int, isDay: Bool = true) -> String {
        switch code {
        case 0, 1: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55: return "cloud.drizzle.fill"
        case 56, 57, 66, 67: return "cloud.sleet.fill"
        case 61, 63, 80, 81: return "cloud.rain.fill"
        case 65, 82: return "cloud.heavyrain.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 95: return "cloud.bolt.fill"
        case 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }
}

public struct GeoPlace: Equatable, Identifiable {
    public var name: String
    public var region: String
    public var country: String
    public var latitude: Double
    public var longitude: Double
    public var id: String { "\(latitude),\(longitude)" }

    public var subtitle: String {
        [region, country].filter { !$0.isEmpty && $0 != name }.joined(separator: ", ")
    }
}

public enum GeoParser {
    /// Reads an answer of the Open-Meteo geocoding service.
    public static func parse(_ data: Data) -> [GeoPlace] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = root["results"] as? [[String: Any]] else { return [] }
        return results.compactMap { item in
            guard let name = item["name"] as? String,
                  let lat = (item["latitude"] as? NSNumber)?.doubleValue,
                  let lon = (item["longitude"] as? NSNumber)?.doubleValue else { return nil }
            return GeoPlace(name: name, region: item["admin1"] as? String ?? "",
                            country: item["country"] as? String ?? "", latitude: lat, longitude: lon)
        }
    }
}
