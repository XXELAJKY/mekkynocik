import AppKit
import NotchCore
import SwiftUI

struct MusicView: View {
    @ObservedObject var store: MediaStore
    @ObservedObject var settings: Settings

    var body: some View {
        if !settings.musicOn {
            Message(text: "Hudba je vypnutá v Nastaveniach.")
        } else if store.unavailable {
            Message(text: "Nedá sa zistiť, čo hrá. Skús appku spustiť znova.")
        } else if let item = store.current {
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    cover(item)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title).font(.headline).lineLimit(2)
                        Text(item.artist).foregroundStyle(.secondary).lineLimit(1)
                        Text(item.sourceName).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                if item.duration > 0 {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let position = item.position(at: context.date)
                        VStack(spacing: 4) {
                            ProgressView(value: position, total: item.duration)
                                .tint(item.isSpeech ? .teal : .blue)
                            HStack {
                                Text(time(position))
                                Spacer()
                                Text(time(item.duration))
                            }
                            .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
                HStack(spacing: 28) {
                    control("backward.fill", "Predošlá") { store.send(.previous) }
                    control(item.playing ? "pause.fill" : "play.fill", item.playing ? "Pauza" : "Prehrať") {
                        store.send(.playPause)
                    }
                    control("forward.fill", "Ďalšia") { store.send(.next) }
                }
                Spacer(minLength: 0)
            }
        } else {
            Message(text: "Nič nehrá.\nSpusti hudbu v Music, Podcasts alebo video v Safari či Chrome.")
        }
    }

    @ViewBuilder private func cover(_ item: NowPlaying) -> some View {
        if let data = item.artwork, let image = NSImage(data: data) {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 10))
        } else {
            Image(systemName: item.isSpeech ? "mic.fill" : "music.note")
                .font(.system(size: 34))
                .frame(width: 96, height: 96)
                .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func control(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 24)).frame(width: 52, height: 44)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .accessibilityLabel(label)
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
        // A red glow always shows that the microphone is on.
        if dictation.phase == .recording { return .red }
        guard settings.glowOn else { return nil }
        if agents.summary != .idle { return agents.summary.color }
        guard let item = media.current, item.playing else { return nil }
        return item.isSpeech ? .teal : .blue
    }

    var body: some View {
        Group {
            if state.style == .floating {
                decorated(Capsule(), fill: AnyShapeStyle(.regularMaterial))
                    .overlay {
                        if let title {
                            label(title).padding(.horizontal, 14)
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

    /// Icon on the left of the camera, title on the right.
    private func wings(_ item: NowPlaying) -> some View {
        let wing = max(0, ((state.titleWidth ?? state.barWidth) - state.barWidth) / 2)
        return HStack(spacing: 0) {
            Group {
                if let data = item.artwork, let image = NSImage(data: data) {
                    Image(nsImage: image).resizable().scaledToFit()
                        .frame(width: 20, height: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                } else {
                    symbol(item)
                }
            }
            .frame(width: wing)
            Color.clear.frame(width: state.barWidth)
            Text(item.title).lineLimit(1).truncationMode(.tail)
                .padding(.horizontal, 8)
                .frame(width: wing, alignment: .leading)
        }
        .font(.system(size: 12, weight: .medium))
    }

    private func decorated<S: Shape>(_ shape: S, fill: AnyShapeStyle) -> some View {
        ZStack {
            if let glow {
                shape.stroke(glow, lineWidth: 6).blur(radius: 6)
                shape.stroke(glow, lineWidth: 4)
            }
            shape.fill(fill)
        }
        .animation(.easeInOut(duration: 0.4), value: glow)
    }
}
