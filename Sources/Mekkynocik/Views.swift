import AppKit
import NotchCore
import SwiftUI

enum Tab: String, CaseIterable, Identifiable {
    case screenshots = "Screenshoty"
    case music = "Hudba"
    case agents = "AI agenti"
    case dictation = "Diktovanie"
    case clipboard = "Schránka"
    case weather = "Počasie"
    case calendar = "Kalendár"
    case settings = "Nastavenia"
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .screenshots: return "photo"
        case .music: return "music.note"
        case .agents: return "sparkles"
        case .dictation: return "mic"
        case .clipboard: return "doc.on.clipboard"
        case .weather: return "cloud.sun"
        case .calendar: return "calendar"
        case .settings: return "gearshape"
        }
    }

    /// Switched-off features have no tab.
    /// Width of the opened panel; the weather and the calendar need room.
    var width: CGFloat {
        switch self {
        case .weather: return 700
        case .calendar: return 920
        default: return 330
        }
    }

    @MainActor static func visible(_ settings: Settings) -> [Tab] {
        allCases.filter {
            switch $0 {
            case .screenshots: return settings.screenshotsOn
            case .music: return settings.musicOn
            case .agents: return settings.agentsOn
            case .dictation: return settings.dictationOn
            case .clipboard: return settings.clipboardOn
            case .weather: return settings.weatherOn
            case .calendar: return settings.calendarOn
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
    let weather: WeatherStore
    let calendarStore: CalendarStore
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
        .onChange(of: tab) { _, new in state.canvasWidth = new.width }
    }

    private func selectStartTab() {
        let visible = Tab.visible(settings)
        if let start = Tab(rawValue: settings.startTab), visible.contains(start) {
            tab = start
        } else if !visible.contains(tab) {
            tab = visible[0]
        }
        state.canvasWidth = tab.width
    }

    private var tabBar: some View {
        HStack(spacing: 2) {
            ForEach(Tab.visible(settings)) { item in
                let selected = item == tab
                Button { tab = item } label: {
                    Image(systemName: item.symbol)
                        .font(.system(size: 13))
                        .frame(maxWidth: .infinity, minHeight: 26)
                        .foregroundStyle(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary))
                        .background(selected ? Color.card : .clear,
                                    in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(item.rawValue)
                .accessibilityLabel(item.rawValue)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private var expanded: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let canvas = VStack(spacing: 8) {
            tabBar

            switch tab {
            case .screenshots: ScreenshotsView(store: screenshots, settings: settings, clipboard: clipboard)
            case .music: MusicView(store: media, settings: settings)
            case .agents: AgentsView(store: agents, settings: settings)
            case .dictation: DictationView(store: dictation, settings: settings)
            case .clipboard: ClipboardView(store: clipboard, settings: settings, screenshots: screenshots)
            case .weather: WeatherView(store: weather, settings: settings) { tab = .calendar }
            case .calendar: CalendarView(store: calendarStore, settings: settings)
            case .settings: SettingsView(settings: settings, clipboard: clipboard, screenshots: screenshots,
                                         weather: weather, media: media, agents: agents,
                                         dictation: dictation, hasNotch: state.style == .notch)
            }

            Button("Ukončiť appku") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 18)
        }
        .font(.system(size: 13))
        .controlSize(.small)
        .padding(8)
        .frame(width: tab.width)
        // The canvas takes the height of its content; the window follows it.
        .fixedSize(horizontal: false, vertical: true)
        .background {
            ZStack {
                VisualEffect(strength: 0.35 + 0.65 * settings.opacity / 100)
                Color(nsColor: .windowBackgroundColor).opacity(settings.opacity / 100)
            }
            .clipShape(shape)
        }
        .overlay(shape.strokeBorder(.primary.opacity(0.12)))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { state.canvasHeight = $0 }

        return VStack(spacing: PanelController.notchGap) {
            if state.style != .floating && state.style != .hidden {
                BarView(state: state, settings: settings, media: media, agents: agents, dictation: dictation)
            }
            canvas
        }
    }
}

struct ScreenshotsView: View {
    @ObservedObject var store: ScreenshotStore
    @ObservedObject var settings: Settings
    let clipboard: ClipboardStore
    @State private var copied: URL?

    var body: some View {
        VStack(spacing: 6) {
            ClearHeader(title: Tab.screenshots.rawValue,
                        visible: settings.screenshotsOn && !store.shots.isEmpty,
                        question: { "Uložené do Koša: \(store.savedCount), zo schránky natrvalo: \(store.clipboardCount)" },
                        action: { store.deleteAll() })
            content
        }
    }

    @ViewBuilder private var content: some View {
        if !settings.screenshotsOn {
            Message(text: "Screenshoty sú vypnuté v Nastaveniach.")
        } else if store.folderError && store.shots.isEmpty {
            Message(text: "Priečinok so screenshotmi sa nedá čítať.\nPovoľ prístup v Nastaveniach systému → Súkromie a bezpečnosť → Súbory a priečinky.")
        } else if store.shots.isEmpty {
            Card {
                VStack(spacing: 8) {
                    Text("Zatiaľ žiadne screenshoty.")
                    Text("Sledujem priečinok: \(store.folderName)")
                    Text("Obrázkov v priečinku: \(store.imageCount), z toho screenshotov: 0")
                    Text("Zobrazia sa snímky uložené do tohto priečinka aj snímky do schránky.")
                    Button("Otvoriť priečinok") { store.openFolder() }
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.secondary)
                .padding(10)
            }
        } else {
            FittingScroll {
                VStack(spacing: 6) {
                    ForEach(Array(stride(from: 0, to: store.shots.count, by: 2)), id: \.self) { index in
                        HStack(spacing: 6) {
                            cell(store.shots[index])
                            if index + 1 < store.shots.count {
                                cell(store.shots[index + 1])
                            } else {
                                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                            }
                        }
                    }
                }
            }
        }
    }

    private func cell(_ shot: Shot) -> some View {
        Card {
            VStack(spacing: 2) {
                Image(nsImage: shot.thumbnail)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(height: 76)
                HStack(spacing: 0) {
                    Text(shot.date, format: .dateTime.day().month().hour().minute())
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    IconButton(symbol: copied == shot.url ? "checkmark" : "doc.on.doc", label: "Kopírovať", size: 11) {
                        clipboard.copyImage(at: shot.url)
                        copied = shot.url
                    }
                    IconButton(symbol: "trash", label: shot.fromClipboard ? "Vymazať natrvalo" : "Presunúť do Koša", size: 11) {
                        store.delete(shot)
                    }
                }
            }
            .padding(4)
        }
        .onDrag { NSItemProvider(contentsOf: shot.url) ?? NSItemProvider() }
        .onTapGesture(count: 2) { NSWorkspace.shared.open(shot.url) }
        .help("Potiahni do inej appky, dvojklik otvorí")
    }
}

struct ClipboardView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var settings: Settings
    @ObservedObject var screenshots: ScreenshotStore
    @State private var query = ""
    @State private var copied: UUID?

    var body: some View {
        let pictures = screenshots.shots.filter(\.fromClipboard)
        VStack(spacing: 6) {
            ClearHeader(title: Tab.clipboard.rawValue,
                        visible: !store.history.items.isEmpty || !pictures.isEmpty,
                        question: { "Vymazať texty aj obrázky zo schránky?" },
                        action: { store.clear(); screenshots.clearClipboardShots() })
            if !settings.clipboardOn {
                Text("Nové položky sa neukladajú, história je vypnutá.").font(.caption).foregroundStyle(.secondary)
            }
            TextField("Hľadať v schránke", text: $query)
                .textFieldStyle(.roundedBorder)
            if query.isEmpty && !pictures.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(pictures) { shot in
                            Button { store.copyImage(at: shot.url) } label: {
                                Image(nsImage: shot.thumbnail).resizable().scaledToFit().frame(height: 48)
                            }
                            .buttonStyle(.plain)
                            .onDrag { NSItemProvider(contentsOf: shot.url) ?? NSItemProvider() }
                            .help("Kliknutím skopíruješ, potiahnutím vložíš")
                            .accessibilityLabel("Obrázok zo schránky")
                        }
                    }
                }
                .frame(height: 48)
            }
            let items = store.history.search(query)
            if items.isEmpty {
                Message(text: query.isEmpty ? "Zatiaľ nič skopírované." : "Nič sa nenašlo.")
            } else {
                FittingScroll(maxHeight: 280) {
                    Card {
                        ForEach(items) { item in
                            CardRow(divider: item.id != items.first?.id) {
                                Text(String(item.text.prefix(200)).replacingOccurrences(of: "\n", with: " "))
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .help(String(item.text.prefix(200)))
                                IconButton(symbol: copied == item.id ? "checkmark" : "doc.on.doc", label: "Kopírovať") {
                                    store.copy(item)
                                    copied = item.id
                                }
                                IconButton(symbol: "trash", label: "Vymazať položku") { store.remove(item) }
                            }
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
    let weather: WeatherStore
    let media: MediaStore
    let agents: AgentStore
    let dictation: DictationStore
    let hasNotch: Bool
    @State private var confirmWipe = false

    var body: some View {
        VStack(spacing: 6) {
            SectionHeader(title: Tab.settings.rawValue)
            FittingScroll(maxHeight: 420) {
                VStack(spacing: 8) {
                    appearance
                    LightCard(settings: settings, media: media, agents: agents, dictation: dictation)
                    features
                    QuietCard(settings: settings)
                    if settings.weatherOn { WeatherCard(settings: settings, store: weather) }
                    if settings.calendarOn { CalendarCard(settings: settings) }
                    LoginCard()
                    actions
                }
            }
        }
    }

    private var appearance: some View {
        Card {
            CardRow {
                Text("Vzhľad")
                Spacer()
                Picker("Vzhľad", selection: $settings.theme) {
                    ForEach(Theme.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            CardRow(divider: true) {
                Text("Nepriehľadnosť")
                Slider(value: $settings.opacity, in: 10...100)
                    .accessibilityLabel("Nepriehľadnosť panela")
                Text("\(Int(settings.opacity.rounded())) %").monospacedDigit().foregroundStyle(.secondary)
            }
            if !hasNotch {
                CardRow(divider: true) {
                    Text("Bez notchu")
                    Spacer()
                    Picker("Mac bez notchu", selection: barChoice) {
                        Text("Umelý notch").tag(0)
                        Text("Plávajúci panel").tag(1)
                        Text("Žiadny, otvára sa z horného okraja").tag(2)
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
            CardRow(divider: true) {
                Text("Po otvorení")
                Spacer()
                Picker("Po otvorení ukázať", selection: $settings.startTab) {
                    Text("Naposledy použitú").tag("")
                    ForEach(Tab.visible(settings).filter { $0 != .settings }) { Text($0.rawValue).tag($0.rawValue) }
                }
                .labelsHidden()
                .fixedSize()
            }
        }
    }

    /// 0 simulated notch, 1 floating pill, 2 no bar at all.
    private var barChoice: Binding<Int> {
        Binding(get: { settings.barHidden ? 2 : (settings.simulatedNotch ? 0 : 1) },
                set: { value in
                    settings.barHidden = value == 2
                    if value != 2 { settings.simulatedNotch = value == 0 }
                })
    }

    private var features: some View {
        Card {
            toggle("Screenshoty", $settings.screenshotsOn, divider: false)
            toggle("História schránky", $settings.clipboardOn)
            toggle("Hudba", $settings.musicOn)
            toggle("AI agenti", $settings.agentsOn)
            toggle("Diktovanie", $settings.dictationOn)
            toggle("Počasie", $settings.weatherOn)
            toggle("Kalendár", $settings.calendarOn)
            toggle("Automatické efekty", $settings.glowOn)
            if settings.musicOn {
                CardRow(divider: true) {
                    Text("V notchi pri hraní")
                    Spacer()
                    Picker("V notchi pri hraní", selection: $settings.notchInfo) {
                        ForEach(NotchInfo.allCases) { Text($0.label).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
    }

    private func toggle(_ title: String, _ value: Binding<Bool>, divider: Bool = true) -> some View {
        CardRow(divider: divider) {
            Text(title)
            Spacer()
            Toggle(title, isOn: value)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
        }
    }

    // Confirmation is inline so that no separate dialog closes the panel.
    private var actions: some View {
        HStack {
            if confirmWipe {
                Text("Naozaj vymazať?")
                Spacer()
                Button("Áno, vymazať", role: .destructive) { clipboard.clear(); screenshots.clearClipboardShots(); confirmWipe = false }
                Button("Zrušiť") { confirmWipe = false }
            } else {
                Button("Vymazať históriu schránky") { confirmWipe = true }
                Spacer()
            }
        }
    }
}
