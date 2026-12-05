import SwiftUI

/// The colour of the light right now, shared by the notch and the strip at the top of the screen.
@MainActor
func glowColor(settings: Settings, media: MediaStore, agents: AgentStore, dictation: DictationStore) -> Color? {
    // A red glow always shows that the microphone is on.
    if dictation.phase == .recording { return .red }
    // The light chosen by hand wins over the automatic colours.
    if settings.lightOn { return LightColor.color(settings.lightHue) }
    guard settings.glowOn else { return nil }
    if agents.summary != .idle { return agents.summary.color }
    guard let item = media.current, item.playing else { return nil }
    return item.isSpeech ? .teal : .blue
}
