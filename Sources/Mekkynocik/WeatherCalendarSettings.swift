import AppKit
import NotchCore
import SwiftUI

/// City of the forecast: chosen by search, or taken from the Mac's location.
struct WeatherCard: View {
    @ObservedObject var settings: Settings
    @ObservedObject var store: WeatherStore
    @State private var query = ""

    var body: some View {
        Card {
            CardRow {
                Text("Mesto")
                Spacer()
                Text(settings.weatherCity).foregroundStyle(.secondary)
            }
            CardRow(divider: true) {
                Text("Podľa polohy")
                Spacer()
                Toggle("Podľa polohy", isOn: $settings.weatherByLocation)
                    .toggleStyle(.switch).controlSize(.mini).labelsHidden()
            }
            if settings.weatherByLocation && store.locationDenied {
                CardRow(divider: true) {
                    Text("Poloha nie je povolená, používa sa vybrané mesto.")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            CardRow(divider: true) {
                TextField("Nájsť mesto", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { store.search(query) }
                Button("Hľadať") { store.search(query) }
            }
            if store.searching {
                CardRow(divider: true) { Text("Hľadám…").foregroundStyle(.secondary) }
            } else if store.searchFailed {
                CardRow(divider: true) { Text("Hľadanie zlyhalo.").foregroundStyle(.secondary) }
            }
            ForEach(store.results) { place in
                CardRow(divider: true) {
                    Button { store.choose(place); query = "" } label: {
                        HStack {
                            Text(place.name)
                            Text(place.subtitle).foregroundStyle(.secondary).lineLimit(1)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Calendars by iCal (ICS) address, for example the published calendar of Outlook or Google.
struct CalendarCard: View {
    @ObservedObject var settings: Settings
    @State private var name = ""
    @State private var address = ""

    var body: some View {
        Card {
            CardRow {
                Text("Kalendáre (ICS)")
                Spacer()
            }
            ForEach(settings.calendars) { source in
                CardRow(divider: true) {
                    Text(source.name.isEmpty ? "Kalendár" : source.name).lineLimit(1)
                    Spacer()
                    IconButton(symbol: "trash", label: "Odstrániť kalendár") {
                        settings.calendars.removeAll { $0.id == source.id }
                    }
                }
            }
            CardRow(divider: true) {
                TextField("Názov", text: $name).textFieldStyle(.roundedBorder)
            }
            CardRow(divider: true) {
                TextField("Adresa ICS (https:// alebo webcal://)", text: $address).textFieldStyle(.roundedBorder)
                Button("Vložiť") {
                    if let text = NSPasteboard.general.string(forType: .string) {
                        address = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                }
            }
            CardRow(divider: true) {
                Text("Adresa je súkromná, ostáva len v nastaveniach tohto Macu.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("Pridať") {
                    let url = address.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !url.isEmpty else { return }
                    settings.calendars.append(CalendarSource(name: name.trimmingCharacters(in: .whitespaces), url: url))
                    name = ""
                    address = ""
                }
                .disabled(address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
