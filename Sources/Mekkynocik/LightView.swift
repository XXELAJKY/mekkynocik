import SwiftUI

enum LightColor {
    static let warmWhite = -1.0

    static let presets: [(name: String, hue: Double)] = [
        ("Červená", 0.0), ("Oranžová", 0.08), ("Žltá", 0.14), ("Zelená", 0.35), ("Tyrkysová", 0.5),
        ("Modrá", 0.6), ("Fialová", 0.74), ("Ružová", 0.9), ("Teplá biela", warmWhite),
    ]

    static func color(_ hue: Double) -> Color {
        hue < 0 ? Color(red: 1, green: 0.86, blue: 0.62) : Color(hue: hue, saturation: 0.9, brightness: 1)
    }
}

/// Switch and colour choice of the manual light. No system colour panel, it would close ours.
struct LightCard: View {
    @ObservedObject var settings: Settings
    @ObservedObject var media: MediaStore
    @ObservedObject var agents: AgentStore
    @ObservedObject var dictation: DictationStore

    var body: some View {
        Card {
            CardRow {
                Text("Ručné osvetlenie")
                Spacer()
                Toggle("Ručné osvetlenie", isOn: $settings.lightOn)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
            }
            CardRow(divider: true) {
                ForEach(LightColor.presets, id: \.hue) { preset in
                    let selected = settings.lightHue == preset.hue
                    Button { pick(preset.hue) } label: {
                        Circle()
                            .fill(LightColor.color(preset.hue))
                            .frame(width: 18, height: 18)
                            .overlay(Circle().strokeBorder(.primary.opacity(0.2)))
                            .padding(3)
                            .overlay(Circle().strokeBorder(Color.accentColor, lineWidth: selected ? 2 : 0))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help(preset.name)
                    .accessibilityLabel(preset.name)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .frame(maxWidth: .infinity)
                }
            }
            CardRow(divider: true) {
                Text("Kde svieti")
                Spacer()
                Picker("Kde svieti", selection: $settings.lightArea) {
                    ForEach(LightArea.allCases) { Text($0.label).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            CardRow(divider: true) {
                Text("Pulz pri hraní")
                Spacer()
                Toggle("Pulz pri hraní", isOn: $settings.pulseOn)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
            }
            CardRow(divider: true) {
                let reason = pulseBlocker(settings: settings, media: media, agents: agents, dictation: dictation)
                Text(reason.map { "Teraz nepulzuje: \($0)" } ?? "Teraz pulzuje.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if settings.pulseOn {
                CardRow(divider: true) {
                    Text("Sila pulzu")
                    Slider(value: $settings.pulseStrength, in: 0.1...1)
                        .accessibilityLabel("Sila pulzu")
                }
            }
            CardRow(divider: true) {
                Text("Odtieň")
                VStack(spacing: 2) {
                    Capsule()
                        .fill(LinearGradient(colors: stride(from: 0.0, through: 1.0, by: 0.1).map(LightColor.color),
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(height: 5)
                        .padding(.horizontal, 6)
                    Slider(value: Binding(get: { max(0, settings.lightHue) }, set: { pick($0) }), in: 0...1)
                        .accessibilityLabel("Odtieň osvetlenia")
                }
            }
        }
    }

    /// Choosing a colour also switches the light on.
    private func pick(_ hue: Double) {
        settings.lightHue = hue
        settings.lightOn = true
    }
}
