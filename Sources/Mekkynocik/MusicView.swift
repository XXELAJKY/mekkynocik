import AppKit
import NotchCore
import SwiftUI

struct MusicView: View {
    @ObservedObject var store: MediaStore
    @ObservedObject var settings: Settings

    var body: some View {
        VStack(spacing: 6) {
            SectionHeader(title: Tab.music.rawValue)
            content
        }
    }

    @ViewBuilder private var content: some View {
        if !settings.musicOn {
            Message(text: "Hudba je vypnutá v Nastaveniach.")
        } else if store.unavailable {
            Message(text: "Nedá sa zistiť, čo hrá. Skús appku spustiť znova.")
        } else if let item = store.current {
            Card {
                VStack(spacing: 8) {
                    Button { open(item) } label: {
                        HStack(spacing: 8) {
                            cover(item)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title).font(.system(size: 13, weight: .semibold)).lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text(item.artist.isEmpty ? sourceName(item) : "\(item.artist) · \(sourceName(item))")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Otvoriť \(sourceName(item))")
                    .accessibilityHint("Otvorí appku, ktorá prehráva")
                    if item.duration > 0 {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            let position = item.position(at: context.date)
                            VStack(spacing: 2) {
                                ProgressView(value: position, total: item.duration)
                                    .tint(item.isSpeech ? .teal : .blue)
                                HStack {
                                    Text(time(position))
                                    Spacer()
                                    Text(time(item.duration))
                                }
                                .font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                    }
                    HStack(spacing: 22) {
                        IconButton(symbol: "backward.fill", label: "Predošlá", size: 16) { store.send(.previous) }
                        IconButton(symbol: item.playing ? "pause.fill" : "play.fill",
                                   label: item.playing ? "Pauza" : "Prehrať", size: 20) { store.send(.playPause) }
                        IconButton(symbol: "forward.fill", label: "Ďalšia", size: 16) { store.send(.next) }
                    }
                }
                .padding(9)
            }
        } else {
            Message(text: "Nič nehrá.\nSpusti hudbu v Music, Podcasts alebo video v Safari či Chrome.")
        }
    }

    private func appURL(_ item: NowPlaying) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: item.bundle)
    }

    /// Installed web apps have unreadable identifiers, so use the name of the app.
    private func sourceName(_ item: NowPlaying) -> String {
        guard item.isWebApp, let url = appURL(item) else { return item.sourceName }
        return url.deletingPathExtension().lastPathComponent
    }

    private func open(_ item: NowPlaying) {
        guard let url = appURL(item) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    @ViewBuilder private func cover(_ item: NowPlaying) -> some View {
        if let data = item.artwork, let image = NSImage(data: data) {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 7))
        } else {
            Image(systemName: item.isSpeech ? "mic.fill" : "music.note")
                .font(.system(size: 19))
                .frame(width: 44, height: 44)
                .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
        }
    }

    private func time(_ seconds: Double) -> String {
        let total = Int(seconds)
        return total >= 3600
            ? String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
            : String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// The notch (or pill) with a coloured glow. Agent states take priority over music.
struct BarView: View {
    @ObservedObject var state: PanelState
    @ObservedObject var settings: Settings
    @ObservedObject var media: MediaStore
    @ObservedObject var agents: AgentStore
    @ObservedObject var dictation: DictationStore
    /// True for the collapsed bar, which may show the title.
    var showsTitle = false

    private var title: NowPlaying? {
        guard showsTitle, state.titleWidth != nil, let item = media.current, item.playing else { return nil }
        return item
    }

    private var glow: Color? {
        glowColor(settings: settings, media: media, agents: agents, dictation: dictation)
    }

    var body: some View {
        Group {
            if state.style == .floating {
                decorated(Capsule(), fill: AnyShapeStyle(.regularMaterial))
                    .overlay {
                        if let title {
                            if settings.notchInfo == .icon {
                                icon(title)
                            } else {
                                label(title).padding(.horizontal, 14)
                            }
                        } else {
                            Text("Panel").font(.system(size: 12, weight: .semibold))
                        }
                    }
            } else {
                decorated(UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12),
                          fill: AnyShapeStyle(.black))
                    .overlay {
                        if let title {
                            if state.style == .notch {
                                wings(title).foregroundStyle(.white)
                            } else if settings.notchInfo == .icon {
                                icon(title).foregroundStyle(.white)
                            } else {
                                label(title).padding(.horizontal, 14).foregroundStyle(.white)
                            }
                        }
                    }
            }
        }
        .frame(width: title == nil ? state.barWidth : state.titleWidth, height: state.barHeight)
    }

    private func symbol(_ item: NowPlaying) -> Image {
        Image(systemName: item.isSpeech ? "mic.fill" : "music.note")
    }

    private func label(_ item: NowPlaying) -> some View {
        HStack(spacing: 6) {
            symbol(item)
            Text(item.title).lineLimit(1).truncationMode(.tail)
        }
        .font(.system(size: 12, weight: .medium))
    }

    @ViewBuilder private func icon(_ item: NowPlaying) -> some View {
        if let data = item.artwork, let image = NSImage(data: data) {
            Image(nsImage: image).resizable().scaledToFit()
                .frame(width: 20, height: 20)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            symbol(item)
        }
    }

    /// Icon on the left of the camera, title on the right.
    private func wings(_ item: NowPlaying) -> some View {
        let wing = max(0, ((state.titleWidth ?? state.barWidth) - state.barWidth) / 2)
        return HStack(spacing: 0) {
            icon(item)
                .frame(width: wing)
            Color.clear.frame(width: state.barWidth)
            Group {
                if settings.notchInfo == .title {
                    Text(item.title).lineLimit(1).truncationMode(.tail)
                        .padding(.horizontal, 8)
                } else {
                    Color.clear
                }
            }
            .frame(width: wing, alignment: .leading)
        }
        .font(.system(size: 12, weight: .medium))
    }

    /// Only the music glow pulses; agents, the microphone and the light chosen by hand stay steady.
    private var pulsing: Bool {
        guard settings.pulseOn, settings.pulseStrength > 0, settings.glowOn, !settings.lightOn,
              dictation.phase != .recording, agents.summary == .idle,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
              let item = media.current else { return false }
        return item.playing
    }

    @ViewBuilder private func layers<S: Shape>(_ shape: S, _ glow: Color, level: Double) -> some View {
        // Small changes only: the window leaves a limited margin for the glow.
        shape.stroke(glow, lineWidth: 5 + 7 * level).blur(radius: 5 + 7 * level).opacity(0.35 + 0.65 * level)
        shape.stroke(glow, lineWidth: 4)
    }

    private func decorated<S: Shape>(_ shape: S, fill: AnyShapeStyle) -> some View {
        ZStack {
            if let glow {
                if pulsing {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                        // The raw curve stays near the middle; stretch it so that the swing is clearly visible.
                        let raw = PulseCurve.level(at: context.date.timeIntervalSinceReferenceDate)
                        let level = min(1, max(0, (raw - 0.25) / 0.5)) * settings.pulseStrength
                        layers(shape, glow, level: level)
                    }
                } else {
                    layers(shape, glow, level: 0)
                }
            }
            shape.fill(fill)
        }
        .animation(.easeInOut(duration: 0.4), value: glow)
    }
}
