import AppKit
import SwiftUI

/// Apps and full-screen windows in front of which the panel and the glow stay quiet.
struct QuietCard: View {
    @ObservedObject var settings: Settings

    private var running: [ExcludedApp] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
            .compactMap { app -> ExcludedApp? in
                guard let id = app.bundleIdentifier, let name = app.localizedName,
                      !settings.excludedApps.contains(where: { $0.bundleID == id }) else { return nil }
                return ExcludedApp(bundleID: id, name: name)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        Card {
            CardRow {
                Text("Skryť pri celej obrazovke")
                Spacer()
                Toggle("Skryť pri celej obrazovke", isOn: $settings.hideInFullscreen)
                    .toggleStyle(.switch).controlSize(.mini).labelsHidden()
            }
            CardRow(divider: true) {
                Text("Horná lišta svieti aj vtedy")
                Spacer()
                Toggle("Horná lišta svieti aj vtedy", isOn: $settings.stripInFullscreen)
                    .toggleStyle(.switch).controlSize(.mini).labelsHidden()
            }
            CardRow(divider: true) {
                Text("Vylúčené appky")
                Spacer()
                Menu("Pridať") {
                    ForEach(running) { app in
                        Button(app.name) { settings.excludedApps.append(app) }
                    }
                }
                .fixedSize()
            }
            ForEach(settings.excludedApps) { app in
                CardRow(divider: true) {
                    Text(app.name).lineLimit(1)
                    Spacer()
                    IconButton(symbol: "trash", label: "Odstrániť z vylúčených") {
                        settings.excludedApps.removeAll { $0.bundleID == app.bundleID }
                    }
                }
            }
            CardRow(divider: true) {
                Text("Keď je taká appka vpredu, panel sa pri myši neotvorí a notch nesvieti. Hornú lištu môžeš nechať svietiť.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
