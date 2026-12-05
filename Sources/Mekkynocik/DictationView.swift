import ApplicationServices
import SwiftUI

struct DictationView: View {
    @ObservedObject var store: DictationStore
    @ObservedObject var settings: Settings

    var body: some View {
        VStack(spacing: 6) {
            SectionHeader(title: Tab.dictation.rawValue)
            if !settings.dictationOn {
                Message(text: "Diktovanie je vypnuté v Nastaveniach.")
            } else {
                Card {
                    VStack(spacing: 8) {
                        content
                        if !store.message.isEmpty {
                            Text(store.message).font(.caption).foregroundStyle(.red)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch store.phase {
        case .noModel:
            Text("Diktovanie po slovensky potrebuje model reči (približne 630 MB).\nStiahne sa raz z Hugging Face. Hlas sa spracúva len v tomto Macu.")
            Button("Stiahnuť model") { store.download() }
        case .downloading(let percent):
            ProgressView(value: Double(percent), total: 100)
            Text("Sťahujem model: \(percent) %")
        case .loading:
            ProgressView()
            Text("Pripravujem model. Prvýkrát to môže trvať niekoľko minút.")
        case .ready, .recording, .transcribing:
            Text("Podrž pravý ⌘, hovor a pusti.").font(.system(size: 13, weight: .semibold))
            if !AXIsProcessTrusted() {
                Text("Treba aj povolenie Prístupnosť (záložka AI agenti).").foregroundStyle(.orange)
            }
            Text(status).foregroundStyle(.secondary)
            FittingScroll(maxHeight: 120) {
                Text(store.lastText.isEmpty ? "Tu sa ukáže posledný prepis." : store.lastText)
                    .textSelection(.enabled)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(store.phase == .recording ? "Zastaviť" : "Skúšobná nahrávka") {
                store.toggleTestRecording()
            }
            .disabled(store.phase == .transcribing)
        }
    }

    private var status: String {
        switch store.phase {
        case .recording: return "Počúvam…"
        case .transcribing: return "Prepisujem…"
        default: return "Pripravené"
        }
    }
}
