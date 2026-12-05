import AppKit
import NotchCore
import SwiftUI

enum Tab: String, CaseIterable, Identifiable {
    case screenshots = "Screenshoty"
    case music = "Hudba"
    case agents = "AI agenti"
    case dictation = "Diktovanie"
    case clipboard = "Schránka"
    case settings = "Nastavenia"
    var id: String { rawValue }

    /// Switched-off features have no tab.
    @MainActor static func visible(_ settings: Settings) -> [Tab] {
        allCases.filter {
            switch $0 {
            case .screenshots: return settings.screenshotsOn
            case .music: return settings.musicOn
            case .agents: return settings.agentsOn
            case .dictation: return settings.dictationOn
            case .clipboard: return settings.clipboardOn
            case .settings: return true
            }
        }
    }
}

struct VisualEffect: NSViewRepresentable {
    /// 0...1, how strongly the blurred background layer is drawn.
    let strength: Double

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .fullScreenUI
        view.blendingMode = .behindWindow
        view.state = .active
        view.alphaValue = strength
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.alphaValue = strength
    }
}

struct RootView: View {
    @ObservedObject var state: PanelState
    @ObservedObject var settings: Settings
    let clipboard: ClipboardStore
    let screenshots: ScreenshotStore
    let media: MediaStore
    let agents: AgentStore
    let dictation: DictationStore
    @State private var tab = Tab.screenshots

    var body: some View {
        Group {
            if state.expanded {
                expanded
            } else {
                BarView(state: state, settings: settings, media: media, agents: agents, dictation: dictation,
                        showsTitle: true)
                    .padding(.top, state.style == .floating ? 20 : 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { selectStartTab() }
        .onChange(of: state.expanded) { _, open in
            if open { selectStartTab() }
        }
    }

    private func selectStartTab() {
        let visible = Tab.visible(settings)
        if let start = Tab(rawValue: settings.startTab), visible.contains(start) {
            tab = start
        } else if !visible.contains(tab) {
            tab = visible[0]
        }
    }

    private var expanded: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let canvas = VStack(spacing: 10) {
            Picker("Záložka", selection: $tab) {
                ForEach(Tab.visible(settings)) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.top, 14)
            .padding(.horizontal, 14)

            Group {
                switch tab {
                case .screenshots: ScreenshotsView(store: screenshots, settings: settings, clipboard: clipboard)
                case .music: MusicView(store: media, settings: settings)
                case .agents: AgentsView(store: agents, settings: settings)
                case .dictation: DictationView(store: dictation, settings: settings)
                case .clipboard: ClipboardView(store: clipboard, settings: settings, screenshots: screenshots)
                case .settings: SettingsView(settings: settings, clipboard: clipboard, screenshots: screenshots, hasNotch: state.style == .notch)
                }
            }
            .padding([.horizontal, .bottom], 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background {
            ZStack {
                VisualEffect(strength: 0.35 + 0.65 * settings.opacity / 100)
                Color(nsColor: .windowBackgroundColor).opacity(settings.opacity / 100)
            }
            .clipShape(shape)
        }
        .overlay(shape.strokeBorder(.primary.opacity(0.12)))

        return VStack(spacing: PanelController.notchGap) {
            if state.style != .floating {
                BarView(state: state, settings: settings, media: media, agents: agents, dictation: dictation)
            }
            canvas
        }
    }
}

struct Message: View {
    let text: String
    var body: some View {
        Text(text)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// "Delete all" with an inline confirmation, so that no dialog closes the panel.
struct ClearBar: View {
    let question: () -> String
    let action: () -> Void
    @State private var asking: String?

    var body: some View {
        HStack {
            Spacer()
            if let asking {
                Text(asking).font(.callout)
                Button("Áno, vymazať", role: .destructive) { action(); self.asking = nil }
                Button("Zrušiť") { self.asking = nil }
            } else {
                Button("Vymazať všetko") { asking = question() }
            }
        }
    }
}

struct ScreenshotsView: View {
    @ObservedObject var store: ScreenshotStore
    @ObservedObject var settings: Settings
    let clipboard: ClipboardStore

    var body: some View {
        VStack(spacing: 8) {
            if settings.screenshotsOn && !store.shots.isEmpty {
                ClearBar(question: { "Uložené do Koša: \(store.savedCount), zo schránky natrvalo: \(store.clipboardCount)" },
                         action: { store.deleteAll() })
            }
            content
        }
    }

    @ViewBuilder private var content: some View {
        if !settings.screenshotsOn {
            Message(text: "Screenshoty sú vypnuté v Nastaveniach.")
        } else if store.folderError && store.shots.isEmpty {
            Message(text: "Priečinok so screenshotmi sa nedá čítať.\nPovoľ prístup v Nastaveniach systému → Súkromie a bezpečnosť → Súbory a priečinky.")
        } else if store.shots.isEmpty {
            VStack(spacing: 10) {
                Text("Zatiaľ žiadne screenshoty.")
                Text("Sledujem priečinok: \(store.folderName)")
                Text("Obrázkov v priečinku: \(store.imageCount), z toho screenshotov: 0")
                Text("Zobrazia sa snímky uložené do tohto priečinka aj snímky do schránky.")
                    .multilineTextAlignment(.center)
                Button("Otvoriť priečinok") { store.openFolder() }
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(store.shots) { shot in
                        VStack(spacing: 4) {
                            Image(nsImage: shot.thumbnail)
                                .resizable()
                                .scaledToFit()
                                .frame(height: 96)
                            Text(shot.date, format: .dateTime.day().month().hour().minute())
                                .font(.caption)
                            HStack {
                                Button("Kopírovať") { clipboard.copyImage(at: shot.url) }
                                Button { store.delete(shot) } label: { Image(systemName: "trash") }
                                    .accessibilityLabel("Vymazať screenshot")
                                    .help(shot.fromClipboard ? "Vymazať natrvalo" : "Presunúť do Koša")
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(8)
                        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                        .onDrag { NSItemProvider(contentsOf: shot.url) ?? NSItemProvider() }
                        .onTapGesture(count: 2) { NSWorkspace.shared.open(shot.url) }
                        .help("Potiahni do inej appky, dvojklik otvorí")
                    }
                }
            }
        }
    }
}

struct ClipboardView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var settings: Settings
    @ObservedObject var screenshots: ScreenshotStore
    @State private var query = ""
    @State private var copied: UUID?

    var body: some View {
        VStack(spacing: 8) {
            if !settings.clipboardOn {
                Text("Nové položky sa neukladajú, história je vypnutá.").font(.caption).foregroundStyle(.secondary)
            }
            if !store.history.items.isEmpty || screenshots.shots.contains(where: \.fromClipboard) {
                ClearBar(question: { "Vymazať texty aj obrázky zo schránky?" },
                         action: { store.clear(); screenshots.clearClipboardShots() })
            }
            TextField("Hľadať v schránke", text: $query)
                .textFieldStyle(.roundedBorder)
            let pictures = screenshots.shots.filter(\.fromClipboard)
            if query.isEmpty && !pictures.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(pictures) { shot in
                            Button { store.copyImage(at: shot.url) } label: {
                                Image(nsImage: shot.thumbnail).resizable().scaledToFit().frame(height: 60)
                            }
                            .buttonStyle(.plain)
                            .onDrag { NSItemProvider(contentsOf: shot.url) ?? NSItemProvider() }
                            .help("Kliknutím skopíruješ, potiahnutím vložíš")
                            .accessibilityLabel("Obrázok zo schránky")
                        }
                    }
                }
            }
            let items = store.history.search(query)
            if items.isEmpty {
                Message(text: query.isEmpty ? "Zatiaľ nič skopírované." : "Nič sa nenašlo.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(items) { item in
                            HStack {
                                Text(String(item.text.prefix(200)))
                                    .lineLimit(2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Button(copied == item.id ? "Skopírované" : "Kopírovať") {
                                    store.copy(item)
                                    copied = item.id
                                }
                                Button {
                                    store.remove(item)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .accessibilityLabel("Vymazať položku")
                            }
                            .padding(8)
                            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var settings: Settings
    let clipboard: ClipboardStore
    let screenshots: ScreenshotStore
    let hasNotch: Bool
    @State private var confirmWipe = false

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Vzhľad panela", selection: $settings.theme) {
                ForEach(Theme.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            HStack {
                Text("Nepriehľadnosť panela")
                Slider(value: $settings.opacity, in: 10...100, step: 5)
                Text("\(Int(settings.opacity)) %").monospacedDigit()
            }
            if !hasNotch {
                Picker("Mac bez notchu", selection: $settings.simulatedNotch) {
                    Text("Umelý notch").tag(true)
                    Text("Plávajúci panel").tag(false)
                }
                .pickerStyle(.segmented)
            }
            Picker("Po otvorení ukázať", selection: $settings.startTab) {
                Text("Naposledy použitú").tag("")
                ForEach(Tab.visible(settings).filter { $0 != .settings }) { Text($0.rawValue).tag($0.rawValue) }
            }
            Text("Funkcie (vypnutá zmizne z panela a nebeží)").font(.headline)
            Toggle("Screenshoty", isOn: $settings.screenshotsOn)
            Toggle("História schránky", isOn: $settings.clipboardOn)
            Toggle("Hudba", isOn: $settings.musicOn)
            Toggle("AI agenti", isOn: $settings.agentsOn)
            Toggle("Diktovanie", isOn: $settings.dictationOn)
            Toggle("Svetelné efekty", isOn: $settings.glowOn)
            if settings.musicOn {
                Toggle("Názov v notchi", isOn: $settings.titleOn)
            }
            // Confirmation is inline so that no separate dialog closes the panel.
            HStack {
                if confirmWipe {
                    Text("Naozaj vymazať?")
                    Button("Áno, vymazať", role: .destructive) { clipboard.clear(); screenshots.clearClipboardShots(); confirmWipe = false }
                    Button("Zrušiť") { confirmWipe = false }
                } else {
                    Button("Vymazať históriu schránky") { confirmWipe = true }
                }
                Spacer()
                Button("Ukončiť appku") { NSApplication.shared.terminate(nil) }
            }
        }
        .toggleStyle(.switch)
        }
    }
}
