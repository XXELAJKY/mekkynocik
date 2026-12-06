import NotchCore
import SwiftUI

/// Forecast sheet: today with the city and name day on top, then the current weather,
/// the next hours and the next days side by side so that the sheet stays low.
struct WeatherView: View {
    @ObservedObject var store: WeatherStore
    @ObservedObject var settings: Settings
    let openCalendar: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            header
            if let forecast = store.forecast {
                HStack(alignment: .top, spacing: 8) {
                    current(forecast.now).frame(width: 180)
                    hours(forecast.hours)
                    days(forecast.days).frame(width: 210)
                }
                if store.failed { stale }
            } else if store.failed {
                Message(text: "Predpoveď sa nepodarilo načítať. Skontroluj pripojenie na internet.")
            } else {
                Message(text: "Načítavam predpoveď…")
            }
        }
        .onAppear { store.refresh() }
    }

    private var stale: some View {
        Text("Aktualizácia zlyhala, ukazujem staršie údaje.")
            .font(.system(size: 11)).foregroundStyle(.secondary)
    }

    private var header: some View {
        let now = Date()
        return HStack {
            Text("Dnes · \(settings.weatherCity)").font(.system(size: 12, weight: .semibold))
            Spacer()
            if settings.calendarOn {
                Button(action: openCalendar) {
                    Text(SlovakDate.long(now))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
                .help("Otvoriť kalendár")
            } else {
                Text(SlovakDate.long(now)).font(.system(size: 12, weight: .medium))
            }
            Spacer()
            Text(NameDays.text(for: now).map { "Meniny: \($0)" } ?? "Dnes nemá nikto meniny")
                .font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 18)
    }

    private func current(_ now: WeatherNow) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: WeatherCode.symbol(now.code, isDay: now.isDay))
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 30))
                    Text("\(Int(now.temperature.rounded()))°").font(.system(size: 34, weight: .light))
                }
                Text(WeatherCode.text(now.code)).font(.system(size: 12, weight: .medium))
                Text("Pocitovo \(Int(now.feelsLike.rounded()))° · vlhkosť \(now.humidity) %")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Text("Vietor \(Int(now.wind.rounded())) km/h").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
        }
    }

    private func hours(_ hours: [WeatherHour]) -> some View {
        Card {
            HStack(spacing: 0) {
                ForEach(Array(hours.enumerated()), id: \.offset) { index, hour in
                    VStack(spacing: 6) {
                        Text(index == 0 ? "Teraz" : "\(hour.hour):00")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                        Image(systemName: WeatherCode.symbol(hour.code, isDay: hour.isDay))
                            .symbolRenderingMode(.multicolor)
                            .font(.system(size: 17))
                            .frame(height: 20)
                        Text("\(Int(hour.temperature.rounded()))°").font(.system(size: 13, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
        }
    }

    private func days(_ days: [WeatherDay]) -> some View {
        Card {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                CardRow(divider: index > 0) {
                    Text(day.weekdayName).frame(width: 74, alignment: .leading)
                    Image(systemName: WeatherCode.symbol(day.code))
                        .symbolRenderingMode(.multicolor)
                        .frame(width: 22)
                    Spacer(minLength: 0)
                    Text("\(Int(day.low.rounded()))°").foregroundStyle(.secondary).monospacedDigit()
                    Text("\(Int(day.high.rounded()))°").monospacedDigit()
                }
                .font(.system(size: 12))
            }
        }
    }
}
