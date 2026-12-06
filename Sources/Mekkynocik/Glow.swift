import AppKit
import SwiftUI

/// The colour of the light right now, shared by the notch and the strip at the top of the screen.
@MainActor
func glowColor(settings: Settings, media: MediaStore, agents: AgentStore, dictation: DictationStore,
               forStrip: Bool = false) -> Color? {
    // Quiet (excluded app or full screen): only the top strip may stay, if it was asked for.
    if settings.quiet && !(forStrip && settings.stripInFullscreen) { return nil }
    // A red glow always shows that the microphone is on.
    if dictation.phase == .recording { return .red }
    // The light chosen by hand wins over the automatic colours.
    if settings.lightOn { return LightColor.color(settings.lightHue) }
    guard settings.glowOn else { return nil }
    if agents.summary != .idle { return agents.summary.color }
    guard let item = media.current, item.playing else { return nil }
    return item.isSpeech ? .teal : .blue
}

/// Why the glow does not pulse right now, or nil when it does.
@MainActor
func pulseBlocker(settings: Settings, media: MediaStore, agents: AgentStore, dictation: DictationStore) -> String? {
    if !settings.pulseOn || settings.pulseStrength <= 0 { return "Pulz je vypnutý." }
    if dictation.phase == .recording { return "Diktovanie (červená žiara nepulzuje)." }
    // The light chosen by hand wins over agents and automatic effects, and it pulses too.
    if !settings.lightOn {
        if !settings.glowOn { return "Vypnuté sú Automatické efekty." }
        if agents.summary != .idle { return "AI agent je aktívny, svieti jeho farba bez pulzu." }
    }
    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return "V systéme je zapnuté Znížiť pohyb." }
    guard let item = media.current else { return "Appka nevidí žiadne prehrávanie." }
    if !item.playing { return "Prehrávanie je pozastavené." }
    return nil
}
